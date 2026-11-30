import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/local_data_owner.dart';
import '../../../core/providers/core_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/local_finance_writer.dart';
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

const _orphanFailedWhere =
    "owner_user_id = ? AND sync_status IN ('SYNC_FAILED', 'CONFLICT') "
    "AND COALESCE(last_error, '') <> 'NETWORK_OR_SERVER_ERROR' "
    'AND NOT EXISTS (SELECT 1 FROM local_transactions t '
    'WHERE t.local_id = pending_mutations.local_transaction_id)';

/// Refused changes of this user without a row in the list (queued by app
/// 0.1.0, by Kredit, or from before the cache was cleared): they can only be
/// discarded here.
final orphanFailedCountProvider = StreamProvider<int>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return Stream.value(0);
  return _ownedStream(
    ref,
    (db) => db
        .customSelect(
          'SELECT COUNT(*) AS c FROM pending_mutations WHERE $_orphanFailedWhere',
          variables: [Variable.withString(userId)],
          readsFrom: {db.pendingMutations, db.localTransactions},
        )
        .watchSingle()
        .map((row) => row.read<int>('c')),
  );
});

Future<void> discardOrphanFailed(AppDatabase db, String userId) =>
    db.customUpdate(
      'DELETE FROM pending_mutations WHERE $_orphanFailedWhere',
      variables: [Variable.withString(userId)],
      updates: {db.pendingMutations},
      updateKind: UpdateKind.delete,
    );
