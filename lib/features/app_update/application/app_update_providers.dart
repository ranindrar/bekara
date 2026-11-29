import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/providers/core_providers.dart';
import '../data/app_update_repository.dart';
import '../domain/app_release.dart';

class UpdateStatus {
  const UpdateStatus({
    required this.installedBuild,
    required this.installedVersion,
    required this.decision,
    this.release,
    this.checkFailed = false,
  });

  final int installedBuild;
  final String installedVersion;
  final AppRelease? release;
  final UpdateDecision decision;

  /// The manifest could not be read (offline, missing, malformed).
  final bool checkFailed;
}

final installedVersionProvider = FutureProvider<({String version, int build})>(
  (ref) async {
    final info = await PackageInfo.fromPlatform();
    return (version: info.version, build: int.tryParse(info.buildNumber) ?? 0);
  },
);

final appUpdateRepositoryProvider = Provider<AppUpdateRepository?>((ref) {
  final environment = ref.watch(appEnvironmentProvider);
  if (!environment.hasSupabaseConfiguration) return null;
  return AppUpdateRepository(supabaseUrl: environment.supabaseUrl);
});

/// Checked once per app start; `ref.invalidate` re-checks on demand.
final updateStatusProvider = FutureProvider<UpdateStatus>((ref) async {
  final installed = await ref.watch(installedVersionProvider.future);
  final repository = ref.watch(appUpdateRepositoryProvider);
  final release = await repository?.fetchLatest();
  return UpdateStatus(
    installedBuild: installed.build,
    installedVersion: installed.version,
    release: release,
    decision: release == null
        ? UpdateDecision.none
        : decideUpdate(installedBuild: installed.build, release: release),
    checkFailed: repository != null && release == null,
  );
});
