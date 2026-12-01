import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../logging/app_logger.dart';
import 'sync_pull_applier.dart';
import 'sync_transport.dart';

enum SyncPhase { idle, syncing, offline, error }

class SyncStatus {
  const SyncStatus({
    this.phase = SyncPhase.idle,
    this.lastSuccessAt,
    this.pendingCount = 0,
    this.failedCount = 0,
  });

  final SyncPhase phase;

  /// End of the last complete pull (null: never synced on this phone).
  final DateTime? lastSuccessAt;

  /// Changes of the signed-in user still waiting to be sent.
  final int pendingCount;

  /// Changes of the signed-in user the server refused (Ubah or Buang).
  final int failedCount;

  @override
  bool operator ==(Object other) =>
      other is SyncStatus &&
      other.phase == phase &&
      other.lastSuccessAt == lastSuccessAt &&
      other.pendingCount == pendingCount &&
      other.failedCount == failedCount;

  @override
  int get hashCode =>
      Object.hash(phase, lastSuccessAt, pendingCount, failedCount);
}

/// Who is syncing: the signed-in user and their active household.
class SyncScope {
  const SyncScope({required this.userId, required this.householdId});

  final String userId;
  final String householdId;
}

/// Queue statuses that are sent on the next push.
const _pushable = ['PENDING_SYNC', 'SYNCING'];
const _failed = ['SYNC_FAILED', 'CONFLICT'];

/// Whether a queued call was refused for good (a business code): only the
/// user can resolve it (Ubah or Buang). Failures recorded without a business
/// code (app 0.1.0's `NETWORK_OR_SERVER_ERROR`, older builds' `SERVER_ERROR`)
/// may have been committed by the server and are resent with the same
/// reference instead.
bool isRefusedMutation(String syncStatus, String? lastError) =>
    _failed.contains(syncStatus) && isBusinessErrorCode(lastError);

/// Background sync: push the signed-in user's queue (oldest first), then pull
/// `sync_pull` pages until `hasMore` is false: every snapshot page when there
/// is no cursor yet, else change pages after the cursor. A row the server
/// accepted but no pull confirmed within [unconfirmedLimit] triggers a
/// reconciling snapshot (at most once per [reconcileEvery]).
///
/// Only one sync runs at a time. Requests made while it runs are coalesced
/// into exactly one follow-up round.
class SyncEngine {
  SyncEngine({
    required this.db,
    required this.transport,
    required this.scope,
    this.pageLimit = 200,
    DateTime Function()? clock,
  }) : _applier = SyncPullApplier(db),
       _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final SyncTransport transport;
  final Future<SyncScope?> Function() scope;
  final SyncPullApplier _applier;
  final int pageLimit;
  final DateTime Function() _clock;

  /// A row accepted by the server (it has a server id) that no pull has
  /// confirmed for this long means a change was missed: a snapshot pull
  /// reconciles, at most once per [reconcileEvery].
  static const unconfirmedLimit = Duration(minutes: 10);
  static const reconcileEvery = Duration(hours: 1);

  /// Since when each accepted-but-unconfirmed server id has been seen.
  final _unconfirmedSince = <String, DateTime>{};
  DateTime? _lastReconcileAt;

  final _phaseChanges = StreamController<SyncPhase>.broadcast();
  SyncPhase _phase = SyncPhase.idle;
  String? _userId;
  String? _householdId;
  Future<void>? _running;
  bool _again = false;
  bool _disposed = false;

  SyncPhase get phase => _phase;

  /// Runs a sync now, or once more after the one that is running. Completes
  /// when no sync is running any more. Never throws.
  Future<void> requestSync() {
    if (_disposed) return Future.value();
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final next = _loop();
    _running = next;
    return next;
  }

  /// Marks the engine offline without trying (the phone has no network).
  void markOffline() {
    if (_running == null) _setPhase(SyncPhase.offline);
  }

  Future<void> _loop() async {
    try {
      do {
        _again = false;
        await _runOnce();
      } while (_again && !_disposed);
    } finally {
      _running = null;
    }
  }

  Future<void> _runOnce() async {
    final SyncScope? scope;
    try {
      scope = await this.scope();
    } catch (error) {
      AppLogger.info('Sync scope unavailable: $error', name: 'bekara.sync');
      return;
    }
    if (scope == null || _disposed) return;
    _userId = scope.userId;
    _householdId = scope.householdId;
    _setPhase(SyncPhase.syncing);
    try {
      final reachable = await _push(scope.userId);
      if (!reachable) {
        _setPhase(SyncPhase.offline);
        return;
      }
      await _pull(scope);
      _setPhase(SyncPhase.idle);
    } catch (error) {
      AppLogger.info('Sync failed: $error', name: 'bekara.sync');
      _setPhase(isNetworkError(error) ? SyncPhase.offline : SyncPhase.error);
    }
  }

  /// Sends the queue of [userId]. Returns false when the server could not be
  /// reached; the rest of the queue then waits for the next sync.
  Future<bool> _push(String userId) async {
    final queue =
        await (db.select(db.pendingMutations)
              ..where(
                (row) =>
                    row.ownerUserId.equals(userId) &
                    (row.syncStatus.isIn(_pushable) |
                        row.syncStatus.equals('SYNC_FAILED')),
              )
              ..orderBy([
                (row) => OrderingTerm.asc(row.createdAt),
                (_) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
              ]))
            .get();
    for (final mutation in queue) {
      if (isRefusedMutation(mutation.syncStatus, mutation.lastError)) continue;
      if (_disposed) return false;
      if (mutation.syncStatus == 'SYNC_FAILED') await _requeue(mutation);
      final Object? result;
      try {
        result = await transport.rpc(mutation.operation, _params(mutation));
      } catch (error) {
        final code = businessErrorCodeOf(error);
        if (code == null) {
          // Maybe temporary, maybe committed: keep it queued, stop this round
          // (later changes may depend on it) and resend the same reference on
          // the next trigger.
          if (isNetworkError(error)) return false;
          rethrow;
        }
        await _refused(mutation, error, code);
        continue;
      }
      await _accepted(mutation, result);
    }
    return true;
  }

  /// Puts a failure recorded without a business code back in the queue: its
  /// local row shows "Belum terkirim" again while it is resent.
  Future<void> _requeue(PendingMutation mutation) => db.transaction(() async {
    await (db.update(db.pendingMutations)..where(
          (row) => row.clientReferenceId.equals(mutation.clientReferenceId),
        ))
        .write(
          PendingMutationsCompanion(
            syncStatus: const Value('PENDING_SYNC'),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
    final localId = mutation.localTransactionId;
    if (localId == null) return;
    await (db.update(db.localTransactions)..where(
          (row) =>
              row.localId.equals(localId) &
              row.serverId.isNull() &
              row.syncState.equals('FAILED'),
        ))
        .write(
          const LocalTransactionsCompanion(
            syncState: Value('PENDING'),
            errorMessage: Value(null),
          ),
        );
  });

  Future<void> _pull(SyncScope scope) async {
    final stored =
        await (db.select(db.syncCursors)
              ..where((row) => row.householdId.equals(scope.householdId)))
            .getSingleOrNull();
    final cursor = stored?.cursor.toInt() ?? 0;
    if (cursor == 0) {
      await _snapshot(scope);
    } else {
      await _changes(scope, cursor);
    }
    if (!_disposed && await _shouldReconcile()) await _snapshot(scope);
  }

  /// Every snapshot page (cursor 0), with the cursor of the first page.
  Future<void> _snapshot(SyncScope scope) async {
    final seen = <String>{};
    String? after;
    int? snapshotCursor;
    while (!_disposed) {
      final response = Map<String, dynamic>.from(
        await transport.rpc('sync_pull', {
              'cursor_value': 0,
              'result_limit': pageLimit,
              'snapshot_after': ?after,
              'snapshot_cursor': ?snapshotCursor,
            })
            as Map,
      );
      if (_disposed) return;
      snapshotCursor ??= (response['nextCursor'] as num).toInt();
      await _applier.apply(
        response,
        householdId: scope.householdId,
        ownerUserId: scope.userId,
        snapshotSeen: seen,
      );
      if (response['hasMore'] != true) return;
      after = response['snapshotAfter'] as String?;
      if (after == null) {
        throw StateError('snapshot page without snapshotAfter');
      }
    }
  }

  /// Change pages after [cursor] until `hasMore` is false.
  Future<void> _changes(SyncScope scope, int cursor) async {
    while (!_disposed) {
      final response = Map<String, dynamic>.from(
        await transport.rpc('sync_pull', {
              'cursor_value': cursor,
              'result_limit': pageLimit,
            })
            as Map,
      );
      if (_disposed) return;
      cursor = await _applier.apply(
        response,
        householdId: scope.householdId,
        ownerUserId: scope.userId,
      );
      if (response['hasMore'] != true) return;
    }
  }

  /// Whether an accepted row has waited too long for its pull (see
  /// [unconfirmedLimit]) and no reconciling snapshot ran within the last
  /// [reconcileEvery].
  Future<bool> _shouldReconcile() async {
    final now = _clock();
    final unconfirmed =
        await (db.select(db.localTransactions)..where(
              (row) =>
                  row.serverId.isNotNull() & row.syncState.equals('PENDING'),
            ))
            .get();
    final ids = {for (final row in unconfirmed) row.serverId!};
    _unconfirmedSince.removeWhere((id, _) => !ids.contains(id));
    for (final id in ids) {
      _unconfirmedSince.putIfAbsent(id, () => now);
    }
    final overdue = _unconfirmedSince.values.any(
      (since) => now.difference(since) >= unconfirmedLimit,
    );
    final last = _lastReconcileAt;
    if (!overdue || (last != null && now.difference(last) < reconcileEvery)) {
      return false;
    }
    _lastReconcileAt = now;
    return true;
  }

  /// The server accepted [mutation]: drop it from the queue and remember the
  /// server id of its local row, so the next pull updates that row instead of
  /// adding a second one. The row stays PENDING until the pull confirms it.
  Future<void> _accepted(PendingMutation mutation, Object? result) =>
      db.transaction(() async {
        await (db.delete(db.pendingMutations)..where(
              (row) => row.clientReferenceId.equals(mutation.clientReferenceId),
            ))
            .go();
        final localId = mutation.localTransactionId;
        final serverId = _serverIdOf(mutation.operation, result);
        if (localId == null || serverId == null) return;
        final taken =
            await (db.select(db.localTransactions)..where(
                  (row) =>
                      row.serverId.equals(serverId) &
                      row.localId.equals(localId).not(),
                ))
                .getSingleOrNull();
        if (taken != null) {
          // An earlier pull already brought the server row.
          await (db.delete(
            db.localTransactions,
          )..where((row) => row.localId.equals(localId))).go();
          return;
        }
        await (db.update(db.localTransactions)
              ..where((row) => row.localId.equals(localId)))
            .write(LocalTransactionsCompanion(serverId: Value(serverId)));
      });

  Future<void> _refused(
    PendingMutation mutation,
    Object error,
    String code,
  ) async {
    AppLogger.info(
      'Server refused ${mutation.operation}: $code',
      name: 'bekara.sync',
    );
    await db.transaction(() async {
      await (db.update(db.pendingMutations)..where(
            (row) => row.clientReferenceId.equals(mutation.clientReferenceId),
          ))
          .write(
            PendingMutationsCompanion(
              syncStatus: const Value('SYNC_FAILED'),
              attemptCount: Value(mutation.attemptCount + 1),
              lastError: Value(code),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
      final localId = mutation.localTransactionId;
      if (localId == null) return;
      // Only this phone's unconfirmed row: a row with a server id belongs to
      // the server and is never marked failed.
      await (db.update(db.localTransactions)..where(
            (row) => row.localId.equals(localId) & row.serverId.isNull(),
          ))
          .write(
            LocalTransactionsCompanion(
              syncState: const Value('FAILED'),
              errorMessage: Value(userMessageFor(error)),
            ),
          );
    });
  }

  /// The server row created by a mutation, from the RPC result.
  static String? _serverIdOf(String operation, Object? result) {
    if (result is! Map) return null;
    final value = switch (operation) {
      'correct_transaction' => result['replacementId'] ?? result['reversalId'],
      'post_credit_purchase' => result['aggregateId'],
      'post_transaction' ||
      'post_transfer' ||
      'reverse_transaction' => result['id'],
      _ => null,
    };
    return value is String ? value : null;
  }

  static Map<String, dynamic> _params(PendingMutation mutation) {
    final decoded = jsonDecode(mutation.payloadJson) as Map<String, dynamic>;
    final params = decoded['params'];
    return params is Map ? Map<String, dynamic>.from(params) : decoded;
  }

  void _setPhase(SyncPhase phase) {
    if (_disposed || phase == _phase) return;
    _phase = phase;
    _phaseChanges.add(phase);
  }

  /// Current status; counts are those of the user of the last sync, or
  /// [userId] when given.
  Future<SyncStatus> currentStatus({
    String? userId,
    String? householdId,
  }) async {
    final owner = userId ?? _userId;
    final household = householdId ?? _householdId;
    var pending = 0;
    var failed = 0;
    if (owner != null) {
      final rows = await (db.select(
        db.pendingMutations,
      )..where((row) => row.ownerUserId.equals(owner))).get();
      for (final row in rows) {
        if (isRefusedMutation(row.syncStatus, row.lastError)) {
          failed++;
        } else {
          pending++;
        }
      }
    }
    DateTime? lastSuccessAt;
    if (household != null) {
      lastSuccessAt =
          (await (db.select(db.syncCursors)
                    ..where((row) => row.householdId.equals(household)))
                  .getSingleOrNull())
              ?.lastSuccessAt;
    }
    return SyncStatus(
      phase: _phase,
      lastSuccessAt: lastSuccessAt,
      pendingCount: pending,
      failedCount: failed,
    );
  }

  /// Emits the status now and whenever the phase, the queue or the cursor
  /// changes.
  Stream<SyncStatus> status({String? userId, String? householdId}) {
    late final StreamController<SyncStatus> controller;
    final subscriptions = <StreamSubscription<Object?>>[];
    SyncStatus? last;
    Future<void> emit() async {
      final next = await currentStatus(
        userId: userId,
        householdId: householdId,
      );
      if (controller.isClosed || next == last) return;
      last = next;
      controller.add(next);
    }

    controller = StreamController<SyncStatus>(
      onListen: () {
        subscriptions
          ..add(_phaseChanges.stream.listen((_) => emit()))
          ..add(
            db
                .tableUpdates(
                  TableUpdateQuery.onAllTables([
                    db.pendingMutations,
                    db.syncCursors,
                  ]),
                )
                .listen((_) => emit()),
          );
        emit();
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      },
    );
    return controller.stream;
  }

  void dispose() {
    _disposed = true;
    _phaseChanges.close();
  }
}
