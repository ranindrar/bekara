import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Wallet rows exactly as `list_wallets()` returns them; replaced wholesale on
/// every `sync_pull` page.
class LocalWallets extends Table {
  TextColumn get id => text()();
  TextColumn get payloadJson => text()();
  IntColumn get sortIndex => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Category rows exactly as `list_categories(null)` returns them.
class LocalCategories extends Table {
  TextColumn get id => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One row (`key = 'current'`) holding `dashboard_summary()` from the last
/// successful pull.
class LocalDashboard extends Table {
  TextColumn get key => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get syncedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Transactions as the server masked them for this user (one row per
/// aggregate, `sync_pull` TxRow), plus rows written on this phone that are not
/// confirmed yet (`syncState` PENDING/FAILED).
///
/// `localId` is the server id for rows that came from the server, or the
/// clientReferenceId for rows created on this phone. For transfers `walletId`
/// is the side this user sees (`direction` DEBIT = source, CREDIT =
/// destination) and `counterpartWallet*` the other side.
@TableIndex(name: 'local_transactions_date_idx', columns: {#transactionDate})
@TableIndex(name: 'local_transactions_category_idx', columns: {#categoryId})
@TableIndex(name: 'local_transactions_wallet_idx', columns: {#walletId})
class LocalTransactions extends Table {
  TextColumn get localId => text()();
  TextColumn get serverId => text().nullable().unique()();
  TextColumn get clientReferenceId => text().nullable()();
  TextColumn get ownerUserId => text()();
  TextColumn get kind => text()();
  TextColumn get status => text()();
  TextColumn get scope => text()();
  TextColumn get privacy => text()();
  BoolColumn get isOwner => boolean()();
  DateTimeColumn get transactionDate => dateTime()();
  TextColumn get amount => text()();
  TextColumn get direction => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get walletId => text().nullable()();
  TextColumn get walletName => text().nullable()();
  TextColumn get counterpartWalletId => text().nullable()();
  TextColumn get counterpartWalletName => text().nullable()();
  TextColumn get counterpartName => text().nullable()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get categoryName => text().nullable()();
  TextColumn get reversalOfId => text().nullable()();
  TextColumn get correctionOfId => text().nullable()();
  TextColumn get syncState => text()();
  TextColumn get errorMessage => text().nullable()();
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {localId};
}

class PendingMutations extends Table {
  TextColumn get clientReferenceId => text()();
  TextColumn get operation => text()();
  TextColumn get aggregateId => text().nullable()();
  TextColumn get payloadJson => text()();
  TextColumn get syncStatus =>
      text().withDefault(const Constant('PENDING_SYNC'))();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  /// Account that queued the mutation; it is only ever pushed for that
  /// account. Empty for items queued by app 0.1.0 (adopted on next sign-in).
  TextColumn get ownerUserId => text().withDefault(const Constant(''))();

  /// The `LocalTransactions.localId` this mutation creates or changes; null
  /// for items queued by app 0.1.0.
  TextColumn get localTransactionId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {clientReferenceId};
}

class CachedSyncChanges extends Table {
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get householdId => text()();
  TextColumn get operation => text()();
  Int64Column get serverSequence => int64()();
  BoolColumn get tombstone => boolean().withDefault(const Constant(false))();
  DateTimeColumn get changedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {entityType, entityId};
}

class SyncCursors extends Table {
  TextColumn get householdId => text()();
  Int64Column get cursor =>
      int64().withDefault(const CustomExpression<BigInt>('0'))();
  DateTimeColumn get lastSuccessAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {householdId};
}

class SyncEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get eventType => text()();
  TextColumn get operation => text().nullable()();
  TextColumn get errorCode => text().nullable()();
  DateTimeColumn get occurredAt => dateTime().withDefault(currentDateAndTime)();
}

class LocalCreditAccounts extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text()();
  TextColumn get payloadJson => text()();
  IntColumn get serverVersion => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalCreditBills extends Table {
  TextColumn get id => text()();
  TextColumn get creditAccountId => text()();
  TextColumn get householdId => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  TextColumn get status => text()();
  IntColumn get serverVersion => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalCreditNotifications extends Table {
  TextColumn get eventKey => text()();
  TextColumn get creditAccountId => text().nullable()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  BoolColumn get dismissed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {eventKey};
}

class LocalCreditInstallments extends Table {
  TextColumn get id => text()();
  TextColumn get creditAccountId => text()();
  TextColumn get householdId => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get dueDate => dateTime()();
  TextColumn get status => text()();
  IntColumn get serverVersion => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Description → category/wallet/scope choices the user made before; feeds
/// the transaction form and CSV import suggestions. Rebuildable from the
/// server, so it is not part of backups.
class LocalDescriptionHints extends Table {
  TextColumn get ownerId => text()();
  TextColumn get kind => text()();
  TextColumn get descriptionKey => text()();
  TextColumn get categoryId => text()();
  TextColumn get walletId => text()();
  TextColumn get scope => text()();
  TextColumn get privacyMode => text()();
  IntColumn get useCount => integer().withDefault(const Constant(1))();
  DateTimeColumn get lastUsedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {
    ownerId,
    kind,
    descriptionKey,
    categoryId,
    walletId,
    scope,
  };
}

@DriftDatabase(
  tables: [
    LocalWallets,
    LocalCategories,
    LocalDashboard,
    LocalTransactions,
    PendingMutations,
    CachedSyncChanges,
    SyncCursors,
    SyncEvents,
    LocalCreditAccounts,
    LocalCreditBills,
    LocalCreditNotifications,
    LocalCreditInstallments,
    LocalDescriptionHints,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'bekara'));

  @override
  int get schemaVersion => 5;

  /// Deletes every cached row and queued mutation. All local tables belong to
  /// the account that wrote them, so this runs when a different user signs in.
  ///
  /// With [keepPendingOfOtherThan] (the account signing in), queued mutations
  /// owned by any other account are set aside instead of deleted: they are
  /// never pushed for the new account, and are sent once their owner signs in
  /// again.
  Future<void> clearUserScopedData({String? keepPendingOfOtherThan}) =>
      transaction(() async {
        for (final table in allTables) {
          if (keepPendingOfOtherThan != null && table == pendingMutations) {
            await (delete(pendingMutations)..where(
                  (row) => row.ownerUserId.equals(keepPendingOfOtherThan),
                ))
                .go();
            continue;
          }
          await delete(table).go();
        }
      });

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.createTable(cachedSyncChanges);
        await migrator.createTable(syncCursors);
        await migrator.createTable(syncEvents);
      }
      if (from < 3) {
        await migrator.createTable(localCreditAccounts);
        await migrator.createTable(localCreditBills);
        await migrator.createTable(localCreditNotifications);
        await migrator.createTable(localCreditInstallments);
      }
      if (from < 4) {
        await migrator.createTable(localDescriptionHints);
      }
      if (from < 5) {
        await migrator.addColumn(
          pendingMutations,
          pendingMutations.ownerUserId,
        );
        await migrator.addColumn(
          pendingMutations,
          pendingMutations.localTransactionId,
        );
        // v4 local_wallets was never used as a display source; v5 stores the
        // list_wallets() payload instead.
        await migrator.deleteTable('local_wallets');
        await migrator.createTable(localWallets);
        await migrator.createTable(localCategories);
        await migrator.createTable(localDashboard);
        await migrator.createTable(localTransactions);
        await migrator.createIndex(localTransactionsDateIdx);
        await migrator.createIndex(localTransactionsCategoryIdx);
        await migrator.createIndex(localTransactionsWalletIdx);
        // The cursor of the old sync_changes feed is not a sync_pull cursor:
        // start over with a full snapshot.
        await customStatement('DELETE FROM sync_cursors');
      }
    },
  );
}
