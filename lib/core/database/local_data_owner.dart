import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/theme_preferences.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../logging/app_logger.dart';
import '../providers/core_providers.dart';
import 'app_database.dart';

const localDataOwnerKey = 'local.ownerUserId';

/// Makes the local cache belong to [userId].
///
/// Queue items without an owner (queued by app 0.1.0) belong to the account
/// that last used the cache, or to [userId] when none is recorded. When
/// another account wrote the cache, its cached rows are wiped so they are not
/// shown to the new user; the queue is kept, since each item is only pushed
/// for its own owner (set aside until that account signs in again).
Future<void> claimLocalData({
  required ThemePreferences preferences,
  required AppDatabase database,
  required String userId,
}) async {
  final owner = await preferences.read(localDataOwnerKey);
  await (database.update(database.pendingMutations)
        ..where((row) => row.ownerUserId.equals('')))
      .write(PendingMutationsCompanion(ownerUserId: Value(owner ?? userId)));
  if (owner == userId) return;
  if (owner != null) {
    AppLogger.info(
      'Local cache belongs to another account; clearing it',
      name: 'bekara.local',
    );
    await database.clearUserScopedData(keepPendingMutations: true);
  }
  await preferences.write(localDataOwnerKey, userId);
}

/// Completes once the local cache belongs to the signed-in user. User-scoped
/// data providers await it before reading anything.
final localDataOwnerProvider = FutureProvider<void>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return;
  await claimLocalData(
    preferences: ref.read(themePreferencesProvider),
    database: ref.read(appDatabaseProvider),
    userId: userId,
  );
});

/// Changes of [userId] not accepted by the server yet (waiting or refused).
Future<int> unsentCountFor(AppDatabase db, String userId) async =>
    (await (db.select(
      db.pendingMutations,
    )..where((row) => row.ownerUserId.equals(userId))).get()).length;

Expression<bool> _foreign(PendingMutations row, String userId) =>
    row.ownerUserId.equals(userId).not() & row.ownerUserId.equals('').not();

/// Changes of other accounts still queued on this phone.
Future<int> foreignUnsentCount(AppDatabase db, String userId) async =>
    (await (db.select(
      db.pendingMutations,
    )..where((row) => _foreign(row, userId))).get()).length;

/// Live [foreignUnsentCount].
Stream<int> watchForeignUnsentCount(AppDatabase db, String userId) =>
    (db.select(db.pendingMutations)..where((row) => _foreign(row, userId)))
        .watch()
        .map((rows) => rows.length);

/// Drops the queue of every account other than [userId].
Future<void> discardForeignUnsent(AppDatabase db, String userId) => (db.delete(
  db.pendingMutations,
)..where((row) => _foreign(row, userId))).go();
