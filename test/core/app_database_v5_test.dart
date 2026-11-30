import 'package:bekara/core/database/app_database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

LocalTransactionsCompanion _tx(String id) => LocalTransactionsCompanion.insert(
  localId: id,
  serverId: Value(id),
  ownerUserId: 'u1',
  kind: 'EXPENSE',
  status: 'POSTED',
  scope: 'HOUSEHOLD',
  privacy: 'HOUSEHOLD_VISIBLE',
  isOwner: true,
  transactionDate: DateTime(2026, 12, 1),
  amount: '185000.00',
  syncState: 'SYNCED',
  updatedAt: DateTime.utc(2026, 12, 1, 3),
);

PendingMutationsCompanion _pending(String ref, String owner) =>
    PendingMutationsCompanion.insert(
      clientReferenceId: ref,
      operation: 'post_transaction',
      payloadJson: '{"params":{}}',
      ownerUserId: Value(owner),
    );

void main() {
  test('fresh v5 creates all tables', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    expect(db.schemaVersion, 5);

    await db
        .into(db.localTransactions)
        .insert(
          _tx('t1').copyWith(
            walletId: const Value('w1'),
            walletName: const Value('BCA'),
            counterpartWalletId: const Value('w2'),
            counterpartWalletName: const Value('Mandiri'),
            counterpartName: const Value('Sari'),
          ),
        );
    await db
        .into(db.localWallets)
        .insert(
          LocalWalletsCompanion.insert(
            id: 'w1',
            payloadJson: '{}',
            sortIndex: 0,
          ),
        );
    await db
        .into(db.localCategories)
        .insert(LocalCategoriesCompanion.insert(id: 'c1', payloadJson: '{}'));
    await db
        .into(db.localDashboard)
        .insert(
          LocalDashboardCompanion.insert(
            key: 'current',
            payloadJson: '{}',
            syncedAt: DateTime.utc(2026, 12, 1),
          ),
        );
    await db
        .into(db.pendingMutations)
        .insert(
          PendingMutationsCompanion.insert(
            clientReferenceId: 'r1',
            operation: 'post_transaction',
            payloadJson: '{"params":{}}',
            ownerUserId: const Value('u1'),
            localTransactionId: const Value('t1'),
          ),
        );

    final tx = await db.select(db.localTransactions).getSingle();
    expect(tx.counterpartName, 'Sari');
    expect(tx.amount, '185000.00');
    expect(tx.transactionDate, DateTime(2026, 12, 1));
    expect((await db.select(db.localWallets).getSingle()).sortIndex, 0);
    expect((await db.select(db.localCategories).getSingle()).id, 'c1');
    expect((await db.select(db.localDashboard).getSingle()).key, 'current');
    final pending = await db.select(db.pendingMutations).getSingle();
    expect(pending.ownerUserId, 'u1');
    expect(pending.localTransactionId, 't1');
  });

  test('server id is unique', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.localTransactions).insert(_tx('t1'));
    expect(
      () => db
          .into(db.localTransactions)
          .insert(_tx('t2').copyWith(serverId: const Value('t1'))),
      throwsA(isA<SqliteException>()),
    );
  });

  test('upgrade from v4 keeps pending mutations', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute('''
            CREATE TABLE pending_mutations (
              client_reference_id TEXT NOT NULL,
              operation TEXT NOT NULL,
              aggregate_id TEXT NULL,
              payload_json TEXT NOT NULL,
              sync_status TEXT NOT NULL DEFAULT 'PENDING_SYNC',
              attempt_count INTEGER NOT NULL DEFAULT 0,
              last_error TEXT NULL,
              created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)),
              updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)),
              PRIMARY KEY (client_reference_id))''');
          raw.execute('''
            CREATE TABLE local_wallets (
              id TEXT NOT NULL, owner_id TEXT NOT NULL, household_id TEXT NOT NULL,
              name TEXT NOT NULL, wallet_type TEXT NOT NULL,
              balance_minor INTEGER NOT NULL DEFAULT 0,
              is_shared INTEGER NOT NULL DEFAULT 0, active INTEGER NOT NULL DEFAULT 1,
              server_version INTEGER NOT NULL DEFAULT 1, updated_at INTEGER NOT NULL,
              PRIMARY KEY (id))''');
          raw.execute(
            "INSERT INTO pending_mutations (client_reference_id, operation, payload_json) "
            "VALUES ('legacy-ref', 'post_transaction', '{\"params\":{}}')",
          );
          raw.execute(
            "INSERT INTO local_wallets (id, owner_id, household_id, name, wallet_type, updated_at) "
            "VALUES ('w-old', 'u1', 'h1', 'Lama', 'CASH', 0)",
          );
          raw.execute(
            'CREATE TABLE sync_cursors (household_id TEXT NOT NULL, '
            'cursor INTEGER NOT NULL DEFAULT 0, last_success_at INTEGER NULL, '
            'PRIMARY KEY (household_id))',
          );
          raw.execute(
            "INSERT INTO sync_cursors (household_id, cursor) VALUES ('h1', 500)",
          );
          raw.execute('PRAGMA user_version = 4');
        },
      ),
    );
    addTearDown(db.close);

    final pending = await db.select(db.pendingMutations).getSingle();
    expect(pending.clientReferenceId, 'legacy-ref');
    expect(pending.ownerUserId, '');
    expect(pending.localTransactionId, isNull);
    expect(await db.select(db.localWallets).get(), isEmpty);
    expect(await db.select(db.syncCursors).get(), isEmpty);
    await db
        .into(db.localWallets)
        .insert(
          LocalWalletsCompanion.insert(
            id: 'w1',
            payloadJson: '{}',
            sortIndex: 0,
          ),
        );
    await db.into(db.localTransactions).insert(_tx('t1'));
    expect(await db.select(db.localTransactions).get(), hasLength(1));
    final indexes = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND tbl_name = 'local_transactions' AND name LIKE 'local_transactions_%_idx'",
        )
        .get();
    expect(indexes, hasLength(3));
  });

  test('clear can keep every pending mutation', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.pendingMutations).insert(_pending('r1', 'u1'));
    await db.into(db.pendingMutations).insert(_pending('r2', 'u2'));
    await db.into(db.localTransactions).insert(_tx('t1'));
    await db
        .into(db.localCategories)
        .insert(LocalCategoriesCompanion.insert(id: 'c1', payloadJson: '{}'));

    await db.clearUserScopedData(keepPendingMutations: true);

    final pending = await db.select(db.pendingMutations).get();
    expect(pending.map((row) => row.ownerUserId), ['u1', 'u2']);
    expect(await db.select(db.localTransactions).get(), isEmpty);
    expect(await db.select(db.localCategories).get(), isEmpty);
  });

  test('clear without owner removes every pending mutation', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.pendingMutations).insert(_pending('r1', 'u1'));
    await db.clearUserScopedData();
    expect(await db.select(db.pendingMutations).get(), isEmpty);
  });
}
