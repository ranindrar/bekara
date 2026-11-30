import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Writes one `sync_pull` response into the local tables, in one Drift
/// transaction:
/// - a snapshot comes in pages (`snapshot: true`, `hasMore`): the server ids
///   of every page are collected in `snapshotSeen`, and only after the final
///   page are SYNCED rows the snapshot did not contain deleted (rows still
///   PENDING/FAILED on this phone stay);
/// - each UPSERT updates the row with that server id, else adopts this
///   user's unconfirmed row with the same clientReferenceId, else inserts a
///   new row (localId = server id). Correction markers are never adopted by
///   `correctionOfId`: the partner may have corrected the same original, and
///   this user's accepted correction already got its server id from the push
///   (`SyncEngine._accepted`);
/// - each TOMBSTONE deletes the row with that server id;
/// - wallets, categories and the dashboard are replaced wholesale;
/// - the cursor and `lastSuccessAt` are saved in [SyncCursors] — for a
///   snapshot only with its final page, so a snapshot cut short starts over.
class SyncPullApplier {
  SyncPullApplier(this.db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _clock;

  /// Applies [response] and returns its `nextCursor`. Pass the same
  /// [snapshotSeen] set to every page of one snapshot.
  Future<int> apply(
    Map<String, dynamic> response, {
    required String householdId,
    required String ownerUserId,
    Set<String>? snapshotSeen,
  }) async {
    final nextCursor = (response['nextCursor'] as num).toInt();
    final now = _clock().toUtc();
    final snapshot = response['snapshot'] == true;
    final finalPage = !snapshot || response['hasMore'] != true;
    final seen = snapshotSeen ?? <String>{};
    await db.transaction(() async {
      for (final raw in response['transactions'] as List? ?? const []) {
        final change = Map<String, dynamic>.from(raw as Map);
        final id = change['id'] as String;
        final row = change['row'];
        if (snapshot) seen.add(id);
        if (change['operation'] == 'TOMBSTONE' || row == null) {
          await (db.delete(
            db.localTransactions,
          )..where((local) => local.serverId.equals(id))).go();
          continue;
        }
        await _upsert(
          Map<String, dynamic>.from(row as Map),
          ownerUserId: ownerUserId,
        );
      }

      await db.delete(db.localWallets).go();
      final wallets = response['wallets'] as List? ?? const [];
      for (var index = 0; index < wallets.length; index++) {
        final wallet = Map<String, dynamic>.from(wallets[index] as Map);
        await db
            .into(db.localWallets)
            .insert(
              LocalWalletsCompanion.insert(
                id: wallet['id'] as String,
                payloadJson: jsonEncode(wallet),
                sortIndex: index,
              ),
            );
      }

      await db.delete(db.localCategories).go();
      for (final raw in response['categories'] as List? ?? const []) {
        final category = Map<String, dynamic>.from(raw as Map);
        await db
            .into(db.localCategories)
            .insert(
              LocalCategoriesCompanion.insert(
                id: category['id'] as String,
                payloadJson: jsonEncode(category),
              ),
            );
      }

      final dashboard = response['dashboard'];
      if (dashboard != null) {
        await db
            .into(db.localDashboard)
            .insertOnConflictUpdate(
              LocalDashboardCompanion.insert(
                key: 'current',
                payloadJson: jsonEncode(dashboard),
                syncedAt: now,
              ),
            );
      }

      if (snapshot && finalPage) await _deleteStale(seen);
      if (!finalPage) return;
      await db
          .into(db.syncCursors)
          .insertOnConflictUpdate(
            SyncCursorsCompanion.insert(
              householdId: householdId,
              cursor: Value(BigInt.from(nextCursor)),
              lastSuccessAt: Value(now),
            ),
          );
    });
    return nextCursor;
  }

  /// Deletes SYNCED rows a finished snapshot did not contain.
  Future<void> _deleteStale(Set<String> seen) async {
    final synced = await (db.select(
      db.localTransactions,
    )..where((row) => row.syncState.equals('SYNCED'))).get();
    final stale = [
      for (final row in synced)
        if (!seen.contains(row.serverId)) row.localId,
    ];
    for (var start = 0; start < stale.length; start += 500) {
      final chunk = stale.sublist(
        start,
        start + 500 > stale.length ? stale.length : start + 500,
      );
      await (db.delete(
        db.localTransactions,
      )..where((row) => row.localId.isIn(chunk))).go();
    }
  }

  Future<void> _upsert(
    Map<String, dynamic> row, {
    required String ownerUserId,
  }) async {
    final serverId = row['id'] as String;
    final values = _columns(row);

    final existing = await (db.select(
      db.localTransactions,
    )..where((local) => local.serverId.equals(serverId))).getSingleOrNull();
    if (existing != null) {
      await _replace(existing.localId, values);
      return;
    }

    final reference = row['clientReferenceId'] as String?;
    if (reference != null) {
      final own =
          await (db.select(db.localTransactions)..where(
                (local) =>
                    local.serverId.isNull() &
                    local.clientReferenceId.equals(reference) &
                    local.ownerUserId.equals(ownerUserId),
              ))
              .getSingleOrNull();
      if (own != null) {
        await _replace(own.localId, values);
        return;
      }
    }

    await db
        .into(db.localTransactions)
        .insert(values.copyWith(localId: Value(serverId)));
  }

  Future<void> _replace(String localId, LocalTransactionsCompanion values) =>
      (db.update(
        db.localTransactions,
      )..where((local) => local.localId.equals(localId))).write(values);

  /// Explicit TxRow → column mapping. The local id is left absent so updates
  /// keep it.
  LocalTransactionsCompanion _columns(Map<String, dynamic> row) =>
      LocalTransactionsCompanion(
        serverId: Value(row['id'] as String),
        clientReferenceId: Value(row['clientReferenceId'] as String?),
        ownerUserId: Value(row['ownerId'] as String),
        kind: Value(row['kind'] as String),
        status: Value(row['status'] as String),
        scope: Value(row['scope'] as String),
        privacy: Value(row['privacy'] as String),
        isOwner: Value(row['isOwner'] as bool),
        transactionDate: Value(_date(row['transactionDate'] as String)),
        amount: Value(row['amount'].toString()),
        direction: Value(row['direction'] as String?),
        description: Value(row['description'] as String?),
        walletId: Value(row['walletId'] as String?),
        walletName: Value(row['walletName'] as String?),
        counterpartWalletId: Value(row['counterpartWalletId'] as String?),
        counterpartWalletName: Value(row['counterpartWalletName'] as String?),
        counterpartName: Value(row['counterpartName'] as String?),
        categoryId: Value(row['categoryId'] as String?),
        categoryName: Value(row['categoryName'] as String?),
        reversalOfId: Value(row['reversalOfId'] as String?),
        correctionOfId: Value(row['correctionOfId'] as String?),
        syncState: const Value('SYNCED'),
        errorMessage: const Value(null),
        serverVersion: Value((row['version'] as num).toInt()),
        updatedAt: Value(DateTime.parse(row['updatedAt'] as String).toUtc()),
      );

  /// `yyyy-mm-dd` as a local calendar date.
  DateTime _date(String value) {
    final parts = value.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }
}
