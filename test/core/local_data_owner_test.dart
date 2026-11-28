import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/database/local_data_owner.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _seed(AppDatabase db) async {
  await db
      .into(db.pendingMutations)
      .insert(
        PendingMutationsCompanion.insert(
          clientReferenceId: 'ref-suami',
          operation: 'post_transaction',
          payloadJson: '{"params":{}}',
        ),
      );
  await db
      .into(db.localCreditNotifications)
      .insert(
        LocalCreditNotificationsCompanion.insert(
          eventKey: 'notif-suami',
          payloadJson: '{}',
          updatedAt: DateTime.utc(2026, 11, 28),
        ),
      );
}

Future<int> _rows(AppDatabase db) async =>
    (await db.select(db.pendingMutations).get()).length +
    (await db.select(db.localCreditNotifications).get()).length;

void main() {
  late AppDatabase db;
  late InMemoryThemePreferences prefs;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    prefs = InMemoryThemePreferences();
  });
  tearDown(() => db.close());

  test('another account signing in wipes cached rows and queue', () async {
    await claimLocalData(preferences: prefs, database: db, userId: 'suami');
    await _seed(db);
    await claimLocalData(preferences: prefs, database: db, userId: 'istri');
    expect(await _rows(db), 0);
    expect(await prefs.read(localDataOwnerKey), 'istri');
  });

  test('same account signing in again keeps its queued changes', () async {
    await claimLocalData(preferences: prefs, database: db, userId: 'suami');
    await _seed(db);
    await claimLocalData(preferences: prefs, database: db, userId: 'suami');
    expect(await _rows(db), 2);
  });

  test('no recorded owner: current user adopts the cache', () async {
    await _seed(db);
    await claimLocalData(preferences: prefs, database: db, userId: 'suami');
    expect(await _rows(db), 2);
    expect(await prefs.read(localDataOwnerKey), 'suami');
  });
}
