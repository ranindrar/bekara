import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/local_data_owner.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/sync/sync_engine.dart' show isRefusedMutation;
import '../../auth/presentation/auth_controller.dart';
import '../data/local_finance_writer.dart';
import '../domain/category_vocabulary.dart';
import '../domain/transaction_folding.dart';

/// Optimistic writes of the signed-in user.
final localFinanceWriterProvider = Provider<LocalFinanceWriter>(
  (ref) => LocalFinanceWriter(
    ref.watch(appDatabaseProvider),
    currentUserId: () => ref.read(currentUserIdProvider),
  ),
);

/// Waits until the local tables belong to the signed-in user, then streams
/// [query]. Re-subscribes when the account changes.
Stream<T> _ownedStream<T>(Ref ref, Stream<T> Function(AppDatabase db) query) {
  ref.watch(currentUserIdProvider);
  final db = ref.watch(appDatabaseProvider);
  return Stream.fromFuture(
    ref.watch(localDataOwnerProvider.future),
  ).asyncExpand((_) => query(db));
}

/// Every local transaction row (server rows and this phone's changes).
final localTransactionRowsProvider = StreamProvider<List<LocalTransaction>>(
  (ref) => _ownedStream(ref, (db) => db.select(db.localTransactions).watch()),
);

/// Rows as lists show them: corrections and cancellations folded.
final localTransactionsProvider = StreamProvider<List<DisplayTransaction>>(
  (ref) => _ownedStream(
    ref,
    (db) => db.select(db.localTransactions).watch().map(foldForDisplay),
  ),
);

/// Balance change per wallet of changes not counted by the server yet.
final pendingBalanceDeltaProvider = Provider<Map<String, BigInt>>(
  (ref) => pendingBalanceDelta(
    ref.watch(localTransactionRowsProvider).valueOrNull ?? const [],
  ),
);

/// `list_wallets()` of the last pull, in server order.
final localWalletsProvider = StreamProvider<List<Map<String, dynamic>>>(
  (ref) => _ownedStream(
    ref,
    (db) =>
        (db.select(
          db.localWallets,
        )..orderBy([(row) => OrderingTerm.asc(row.sortIndex)])).watch().map(
          (rows) => [
            for (final row in rows)
              Map<String, dynamic>.from(jsonDecode(row.payloadJson) as Map),
          ],
        ),
  ),
);

/// `list_categories(null)` of the last pull.
final localCategoriesProvider = StreamProvider<List<Map<String, dynamic>>>(
  (ref) => _ownedStream(
    ref,
    (db) => db
        .select(db.localCategories)
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              Map<String, dynamic>.from(jsonDecode(row.payloadJson) as Map),
          ],
        ),
  ),
);

/// Categories for the Kategori filter and report colour slots: the active
/// ones of the last pull plus hidden ones old transactions still carry.
final filterCategoriesProvider = Provider<List<Map<String, dynamic>>>(
  (ref) => categoriesWithHidden(
    ref.watch(localCategoriesProvider).valueOrNull ?? const [],
    ref.watch(localTransactionRowsProvider).valueOrNull ?? const [],
  ),
);

/// `dashboard_summary()` of the last pull; null before the first sync.
final localDashboardProvider = StreamProvider<Map<String, dynamic>?>(
  (ref) => _ownedStream(
    ref,
    (db) =>
        (db.select(
          db.localDashboard,
        )..where((row) => row.key.equals('current'))).watchSingleOrNull().map(
          (row) => row == null
              ? null
              : Map<String, dynamic>.from(jsonDecode(row.payloadJson) as Map),
        ),
  ),
);

/// Wallets with the balance the server will have once this phone's pending
/// changes arrive.
List<Map<String, dynamic>> walletsWithPending(
  List<Map<String, dynamic>> wallets,
  Map<String, BigInt> delta,
) => [
  for (final wallet in wallets)
    if (delta[wallet['id']] case final change?)
      {
        ...wallet,
        'balance': (rupiahOf('${wallet['balance'] ?? 0}') + change).toString(),
        if (wallet['availableBalance'] != null)
          'availableBalance':
              (rupiahOf('${wallet['availableBalance']}') + change).toString(),
      }
    else
      wallet,
];

/// Beranda total: the server total plus pending changes of the wallets it
/// counts (active cash wallets; credit wallets are not in `list_wallets`).
BigInt balanceWithPending(
  Map<String, dynamic> dashboard,
  List<Map<String, dynamic>> wallets,
  Map<String, BigInt> delta,
) {
  var total = rupiahOf('${dashboard['totalBalance'] ?? 0}');
  for (final wallet in wallets) {
    if (wallet['active'] == false) continue;
    total += delta[wallet['id']] ?? BigInt.zero;
  }
  return total;
}

/// Queued changes of other accounts on this phone (never sent for this one).
final foreignUnsentCountProvider = StreamProvider<int>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return Stream.value(0);
  return _ownedStream(ref, (db) => watchForeignUnsentCount(db, userId));
});

/// Changes of [userId] the server refused for good that no row of the list
/// lets the user discard: queued by app 0.1.0 or by Kredit (no local row),
/// from before the cache was cleared, or a refused correction/cancellation
/// whose original is not on this phone. Logout waits for every refused
/// change, so each one must be reachable here or on its row.
List<PendingMutation> unreachableFailedMutations(
  List<PendingMutation> mutations,
  List<LocalTransaction> rows,
  String userId,
) {
  final shown = <String>{
    for (final item in foldForDisplay(rows)) ...[
      if (item.row.syncState == 'FAILED') item.row.localId,
      ?item.failedChange?.localId,
    ],
  };
  return [
    for (final mutation in mutations)
      if (mutation.ownerUserId == userId &&
          isRefusedMutation(mutation.syncStatus, mutation.lastError) &&
          !shown.contains(mutation.localTransactionId))
        mutation,
  ];
}

Future<List<PendingMutation>> _unreachableFailed(
  AppDatabase db,
  String userId,
) async => unreachableFailedMutations(
  await db.select(db.pendingMutations).get(),
  await db.select(db.localTransactions).get(),
  userId,
);

/// Number of [unreachableFailedMutations]; shown with a discard banner.
final orphanFailedCountProvider = StreamProvider<int>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return Stream.value(0);
  return _ownedStream(
    ref,
    (db) => db
        .customSelect(
          'SELECT 1',
          readsFrom: {db.pendingMutations, db.localTransactions},
        )
        .watch()
        .asyncMap((_) async => (await _unreachableFailed(db, userId)).length),
  );
});

/// Drops every [unreachableFailedMutations] entry and its local marker row.
Future<void> discardOrphanFailed(AppDatabase db, String userId) =>
    db.transaction(() async {
      for (final mutation in await _unreachableFailed(db, userId)) {
        await (db.delete(db.pendingMutations)..where(
              (row) => row.clientReferenceId.equals(mutation.clientReferenceId),
            ))
            .go();
        final localId = mutation.localTransactionId;
        if (localId == null) continue;
        await (db.delete(db.localTransactions)..where(
              (row) => row.localId.equals(localId) & row.serverId.isNull(),
            ))
            .go();
      }
    });
