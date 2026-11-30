import 'dart:convert';

import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/sync/sync_pull_applier.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const household = 'h1';
const me = 'u1';

Map<String, dynamic> txRow(
  String id, {
  String? clientReferenceId,
  String kind = 'EXPENSE',
  String status = 'POSTED',
  String amount = '120.00',
  String? walletName = 'Kas',
  String? correctionOfId,
  String? reversalOfId,
  int version = 1,
}) => {
  'id': id,
  'clientReferenceId': clientReferenceId,
  'kind': kind,
  'status': status,
  'scope': 'HOUSEHOLD',
  'privacy': 'HOUSEHOLD_VISIBLE',
  'ownerId': me,
  'isOwner': true,
  'transactionDate': '2026-12-01',
  'amount': amount,
  'direction': 'DEBIT',
  'description': 'Belanja',
  'walletId': 'w1',
  'walletName': walletName,
  'counterpartWalletId': null,
  'counterpartWalletName': null,
  'counterpartName': null,
  'categoryId': 'c1',
  'categoryName': 'Makanan',
  'reversalOfId': reversalOfId,
  'correctionOfId': correctionOfId,
  'updatedAt': '2026-12-01T03:04:05.123456+00:00',
  'version': version,
};

Map<String, dynamic> upsert(Map<String, dynamic> row, {int sequence = 0}) => {
  'sequence': sequence,
  'operation': 'UPSERT',
  'id': row['id'],
  'row': row,
};

Map<String, dynamic> response(
  List<Map<String, dynamic>> transactions, {
  bool snapshot = false,
  int nextCursor = 10,
  List<Map<String, dynamic>>? wallets,
  List<Map<String, dynamic>>? categories,
  Map<String, dynamic>? dashboard,
}) => {
  'transactions': transactions,
  'wallets':
      wallets ??
      [
        {'id': 'w1', 'name': 'Kas', 'balance': '1000.00'},
      ],
  'categories':
      categories ??
      [
        {'id': 'c1', 'name': 'Makanan'},
      ],
  'dashboard': dashboard ?? {'totalBalance': '1000.00'},
  'nextCursor': nextCursor,
  'hasMore': false,
  'snapshot': snapshot,
};

LocalTransactionsCompanion localRow(
  String localId, {
  String? serverId,
  String? clientReferenceId,
  String syncState = 'PENDING',
  String amount = '50.00',
  String? correctionOfId,
}) => LocalTransactionsCompanion.insert(
  localId: localId,
  serverId: Value(serverId),
  clientReferenceId: Value(clientReferenceId),
  ownerUserId: me,
  kind: 'EXPENSE',
  status: 'POSTED',
  scope: 'HOUSEHOLD',
  privacy: 'HOUSEHOLD_VISIBLE',
  isOwner: true,
  transactionDate: DateTime(2026, 12, 1),
  amount: amount,
  correctionOfId: Value(correctionOfId),
  syncState: syncState,
  updatedAt: DateTime.utc(2026, 12, 1),
);

void main() {
  late AppDatabase db;
  late SyncPullApplier applier;
  final now = DateTime.utc(2026, 12, 1, 8);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    applier = SyncPullApplier(db, clock: () => now);
  });
  tearDown(() => db.close());

  Future<List<LocalTransaction>> rows() => (db.select(
    db.localTransactions,
  )..orderBy([(row) => OrderingTerm.asc(row.localId)])).get();

  Future<int> apply(Map<String, dynamic> body) =>
      applier.apply(body, householdId: household, ownerUserId: me);

  test('snapshot replaces local synced rows', () async {
    await db
        .into(db.localTransactions)
        .insert(localRow('gone', serverId: 'gone', syncState: 'SYNCED'));
    await db
        .into(db.localTransactions)
        .insert(localRow('ref-pending', clientReferenceId: 'ref-pending'));
    await db
        .into(db.localTransactions)
        .insert(
          localRow(
            'ref-failed',
            clientReferenceId: 'ref-failed',
            syncState: 'FAILED',
          ),
        );

    await apply(response([upsert(txRow('s1'))], snapshot: true));

    expect((await rows()).map((row) => row.localId), [
      'ref-failed',
      'ref-pending',
      's1',
    ]);
  });

  test('upsert by server id', () async {
    await apply(response([upsert(txRow('s1'), sequence: 3)]));
    final first = (await rows()).single;
    expect(first.localId, 's1');
    expect(first.serverId, 's1');
    expect(first.syncState, 'SYNCED');
    expect(first.amount, '120.00');
    expect(first.transactionDate, DateTime(2026, 12, 1));
    expect(
      first.updatedAt.isAtSameMomentAs(DateTime.utc(2026, 12, 1, 3, 4, 5)),
      isTrue,
    );
    expect(first.categoryName, 'Makanan');

    await apply(
      response([
        upsert(
          txRow('s1', status: 'REVERSED', amount: '120.00', version: 2),
          sequence: 4,
        ),
      ]),
    );
    final second = (await rows()).single;
    expect(second.status, 'REVERSED');
    expect(second.serverVersion, 2);
  });

  test('pending row adopted by clientReferenceId', () async {
    await db
        .into(db.localTransactions)
        .insert(localRow('ref-1', clientReferenceId: 'ref-1'));

    await apply(response([upsert(txRow('s1', clientReferenceId: 'ref-1'))]));

    final row = (await rows()).single;
    expect(row.localId, 'ref-1');
    expect(row.serverId, 's1');
    expect(row.syncState, 'SYNCED');
    expect(row.amount, '120.00');
    expect(row.errorMessage, isNull);
  });

  test(
    "partner's correction never adopts this user's pending correction",
    () async {
      await db
          .into(db.localTransactions)
          .insert(localRow('s0', serverId: 's0', syncState: 'SYNCED'));
      await db
          .into(db.localTransactions)
          .insert(
            localRow(
              'ref-correction',
              clientReferenceId: 'ref-correction',
              correctionOfId: 's0',
              amount: '45.00',
            ),
          );

      // The partner corrected s0 first (their replacement has a reference of
      // its own, never ours).
      await apply(
        response([
          upsert(txRow('s0', status: 'REVERSED')),
          upsert(txRow('s-rev', kind: 'REVERSAL', reversalOfId: 's0')),
          upsert(txRow('s-new', amount: '30.00', correctionOfId: 's0')),
        ]),
      );

      final all = await rows();
      final marker = all.firstWhere((row) => row.localId == 'ref-correction');
      expect(marker.serverId, isNull);
      expect(marker.syncState, 'PENDING');
      expect(marker.amount, '45.00');
      final partner = all.firstWhere((row) => row.serverId == 's-new');
      expect(partner.localId, 's-new');
      expect(partner.syncState, 'SYNCED');
      expect(partner.correctionOfId, 's0');
    },
  );

  test('tombstone deletes row', () async {
    await apply(response([upsert(txRow('s1')), upsert(txRow('s2'))]));
    await apply(
      response([
        {'sequence': 11, 'operation': 'TOMBSTONE', 'id': 's1', 'row': null},
      ]),
    );
    expect((await rows()).map((row) => row.serverId), ['s2']);
  });

  test('re-emitted row overwrites stale wallet name', () async {
    await apply(response([upsert(txRow('s1', walletName: 'BCA'))]));
    await apply(response([upsert(txRow('s1', walletName: 'BCA Utama'))]));
    expect((await rows()).single.walletName, 'BCA Utama');

    await apply(response([upsert(txRow('s1', walletName: null))]));
    expect((await rows()).single.walletName, isNull);
  });

  test('wallets/categories/dashboard replaced wholesale', () async {
    await apply(
      response(
        [],
        wallets: [
          {'id': 'w1', 'name': 'Kas'},
          {'id': 'w2', 'name': 'BCA'},
        ],
        categories: [
          {'id': 'c1', 'name': 'Makanan'},
          {'id': 'c2', 'name': 'Gaji'},
        ],
      ),
    );
    await apply(
      response(
        [],
        wallets: [
          {'id': 'w2', 'name': 'BCA'},
          {'id': 'w3', 'name': 'Dana'},
        ],
        categories: [
          {'id': 'c2', 'name': 'Gaji'},
        ],
        dashboard: {'totalBalance': '2000.00'},
      ),
    );

    final wallets = await (db.select(
      db.localWallets,
    )..orderBy([(row) => OrderingTerm.asc(row.sortIndex)])).get();
    expect(wallets.map((row) => row.id), ['w2', 'w3']);
    expect(jsonDecode(wallets.last.payloadJson), {'id': 'w3', 'name': 'Dana'});
    final categories = await db.select(db.localCategories).get();
    expect(categories.map((row) => row.id), ['c2']);
    final dashboard = await db.select(db.localDashboard).getSingle();
    expect(dashboard.key, 'current');
    expect(jsonDecode(dashboard.payloadJson), {'totalBalance': '2000.00'});
    expect(dashboard.syncedAt.isAtSameMomentAs(now), isTrue);
  });

  test('paged snapshot deletes stale rows only after the final page', () async {
    for (final id in ['gone', 'keep-1', 'keep-2']) {
      await db
          .into(db.localTransactions)
          .insert(localRow(id, serverId: id, syncState: 'SYNCED'));
    }
    await db
        .into(db.syncCursors)
        .insert(
          SyncCursorsCompanion.insert(
            householdId: household,
            cursor: Value(BigInt.from(3)),
          ),
        );
    final seen = <String>{};

    final first = response([upsert(txRow('keep-1'))], snapshot: true)
      ..['hasMore'] = true
      ..['nextCursor'] = 9;
    await applier.apply(
      first,
      householdId: household,
      ownerUserId: me,
      snapshotSeen: seen,
    );
    // Not finished: nothing deleted, the old cursor is kept (a snapshot cut
    // short starts over next time).
    expect((await rows()).map((row) => row.localId), [
      'gone',
      'keep-1',
      'keep-2',
    ]);
    expect((await db.select(db.syncCursors).getSingle()).cursor.toInt(), 3);

    final last = response([upsert(txRow('keep-2'))], snapshot: true)
      ..['nextCursor'] = 9;
    await applier.apply(
      last,
      householdId: household,
      ownerUserId: me,
      snapshotSeen: seen,
    );
    expect((await rows()).map((row) => row.localId), ['keep-1', 'keep-2']);
    expect((await db.select(db.syncCursors).getSingle()).cursor.toInt(), 9);
  });

  test('cursor saved', () async {
    final next = await apply(response([], nextCursor: 42));
    expect(next, 42);
    final cursor = await db.select(db.syncCursors).getSingle();
    expect(cursor.householdId, household);
    expect(cursor.cursor, BigInt.from(42));
    expect(cursor.lastSuccessAt!.isAtSameMomentAs(now), isTrue);
  });
}
