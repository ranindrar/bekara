import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/app_update_providers.dart';
import '../data/apk_installer.dart';
import '../domain/app_release.dart';

/// Null until the user taps "Perbarui". Calling [start] again retries.
class UpdateInstallerController extends Notifier<InstallProgress?> {
  StreamSubscription<InstallProgress>? _subscription;

  @override
  InstallProgress? build() {
    ref.onDispose(() => _subscription?.cancel());
    return null;
  }

  Future<void> start(AppRelease release) async {
    final repository = ref.read(appUpdateRepositoryProvider);
    if (repository == null) {
      state = const InstallFailed('Pembaruan tidak tersedia.');
      return;
    }
    // Not awaited: a stalled download must never block a retry.
    unawaited(_subscription?.cancel());
    state = const Downloading(0);
    _subscription = ref
        .read(apkInstallerProvider)
        .install(repository.apkUri(release), release.apk)
        .listen(
          (progress) => state = progress,
          onError: (Object _) =>
              state = const InstallFailed('Pembaruan gagal. Coba lagi.'),
        );
  }
}

final updateInstallerControllerProvider =
    NotifierProvider<UpdateInstallerController, InstallProgress?>(
      UpdateInstallerController.new,
    );
