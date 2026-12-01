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
    (await unsentFor(db, userId)).total;

/// [userId]'s changes the server does not have: still [waiting] to be sent,
/// or [refused] for good (only the user can fix or drop those).
class UnsentChanges {
  const UnsentChanges({required this.waiting, required this.refused});

  final int waiting;
  final int refused;

  int get total => waiting + refused;

  /// Why signing out is refused. [locked]: said on the lock screen, where
  /// the app has to be unlocked first.
  String signOutMessage({bool locked = false}) {
    if (refused == 0) {
      return locked
          ? 'Ada $waiting transaksi belum terkirim. Buka kunci dan sambungkan '
                'internet dulu agar tidak hilang.'
          : 'Ada $waiting transaksi belum terkirim. Sambungkan internet dulu '
                'agar tidak hilang.';
    }
    if (waiting == 0) {
      return locked
          ? 'Ada $refused perubahan ditolak server. Buka kunci, lalu ubah atau '
                'buang dulu di tab Transaksi.'
          : 'Ada $refused perubahan ditolak server. Ubah atau buang dulu di '
                'tab Transaksi.';
    }
    final both =
        'Ada $waiting transaksi belum terkirim dan $refused perubahan '
        'ditolak server.';
    return locked
        ? '$both Buka kunci, sambungkan internet, lalu ubah atau buang yang '
              'ditolak di tab Transaksi.'
        : '$both Sambungkan internet, lalu ubah atau buang yang ditolak di '
              'tab Transaksi.';
  }
}

/// Queue statuses the server refused for good (see the sync engine).
const _refusedStatuses = ['SYNC_FAILED', 'CONFLICT'];

Future<UnsentChanges> unsentFor(AppDatabase db, String userId) async {
  final rows = await (db.select(
    db.pendingMutations,
  )..where((row) => row.ownerUserId.equals(userId))).get();
  final refused = rows
      .where((row) => _refusedStatuses.contains(row.syncStatus))
      .length;
  return UnsentChanges(waiting: rows.length - refused, refused: refused);
}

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
