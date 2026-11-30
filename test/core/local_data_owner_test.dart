import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/database/local_data_owner.dart';
import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/core/sync/sync_transport.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pending(AppDatabase db, String reference, String owner) => db
    .into(db.pendingMutations)
    .insert(
      PendingMutationsCompanion.insert(
        clientReferenceId: reference,
        operation: 'post_transaction',
        payloadJson:
            '{"params":{"payload":{"clientReferenceId":"$reference"}}}',
        ownerUserId: Value(owner),
      ),
    );

Future<void> _cache(AppDatabase db) => db
    .into(db.localCreditNotifications)
    .insert(
      LocalCreditNotificationsCompanion.insert(
        eventKey: 'notif-suami',
        payloadJson: '{}',
        updatedAt: DateTime.utc(2026, 11, 28),
      ),
    );

Future<Map<String, String>> _queue(AppDatabase db) async => {
  for (final row in await db.select(db.pendingMutations).get())
    row.clientReferenceId: row.ownerUserId,
};

class _RecordingTransport implements SyncTransport {
  final pushed = <String>[];

  @override
  Future<dynamic> rpc(String function, Map<String, dynamic> params) async {
    if (function == 'sync_pull') {
      return {
        'transactions': <Object>[],
        'wallets': <Object>[],
        'categories': <Object>[],
        'dashboard': <String, dynamic>{},
        'nextCursor': 1,
        'hasMore': false,
        'snapshot': true,
      };
    }
    pushed.add((params['payload'] as Map)['clientReferenceId'] as String);
    return {'id': 's-${pushed.length}'};
  }
}

void main() {
  late AppDatabase db;
  late InMemoryThemePreferences prefs;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    prefs = InMemoryThemePreferences();
  });
  tearDown(() => db.close());

  Future<void> claim(String userId) =>
      claimLocalData(preferences: prefs, database: db, userId: userId);

  test('another account signing in wipes cached rows', () async {
    await claim('suami');
    await _cache(db);
    await claim('istri');
    expect(await db.select(db.localCreditNotifications).get(), isEmpty);
    expect(await prefs.read(localDataOwnerKey), 'istri');
  });

  test('same account signing in again keeps its cache and queue', () async {
    await claim('suami');
    await _cache(db);
    await _pending(db, 'ref-1', 'suami');
    await claim('suami');
    expect(await db.select(db.localCreditNotifications).get(), hasLength(1));
    expect(await _queue(db), {'ref-1': 'suami'});
  });

  test("claim by new user keeps previous owner's queue", () async {
    await claim('suami');
    await _pending(db, 'ref-1', 'suami');
    await claim('istri');
    expect(await _queue(db), {'ref-1': 'suami'});
    expect(await unsentCountFor(db, 'istri'), 0);
    expect(await foreignUnsentCount(db, 'istri'), 1);
  });

  test('legacy pending with empty owner adopted by first claimant', () async {
    await _pending(db, 'legacy', '');
    await claim('suami');
    expect(await _queue(db), {'legacy': 'suami'});
  });

  test('legacy pending belongs to the account that used the cache', () async {
    await claim('suami');
    await _pending(db, 'legacy', '');
    await claim('istri');
    expect(await _queue(db), {'legacy': 'suami'});
  });

  test("returning owner's queue becomes pushable again", () async {
    await claim('suami');
    await _pending(db, 'ref-1', 'suami');
    await claim('istri');
    await claim('suami');
    expect(await _queue(db), {'ref-1': 'suami'});

    final transport = _RecordingTransport();
    final engine = SyncEngine(
      db: db,
      transport: transport,
      scope: () async => const SyncScope(userId: 'suami', householdId: 'h1'),
    );
    addTearDown(engine.dispose);
    await engine.requestSync();
    expect(transport.pushed, ['ref-1']);
    expect(await _queue(db), isEmpty);
  });

  test('foreign queue can be discarded', () async {
    await _pending(db, 'mine', 'istri');
    await _pending(db, 'other', 'suami');
    await discardForeignUnsent(db, 'istri');
    expect(await _queue(db), {'mine': 'istri'});
  });
}
