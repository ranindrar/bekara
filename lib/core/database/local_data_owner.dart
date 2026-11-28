import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/theme_preferences.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../logging/app_logger.dart';
import '../providers/core_providers.dart';
import 'app_database.dart';

const localDataOwnerKey = 'local.ownerUserId';

/// Makes the local cache belong to [userId]. When another account wrote it,
/// its cached rows and queued mutations are wiped so they are neither shown
/// to nor pushed under the new user. With no recorded owner (fresh install,
/// or data from before this check) the current user adopts the cache.
Future<void> claimLocalData({
  required ThemePreferences preferences,
  required AppDatabase database,
  required String userId,
}) async {
  final owner = await preferences.read(localDataOwnerKey);
  if (owner == userId) return;
  if (owner != null) {
    AppLogger.info(
      'Local cache belongs to another account; clearing it',
      name: 'bekara.local',
    );
    await database.clearUserScopedData();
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
