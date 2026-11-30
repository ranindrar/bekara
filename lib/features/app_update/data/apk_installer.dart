import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ota_update/ota_update.dart';

sealed class InstallProgress {
  const InstallProgress();
}

class Downloading extends InstallProgress {
  const Downloading(this.percent);
  final int percent;
}

/// Android's installer has been opened; the user finishes it there.
class Installing extends InstallProgress {
  const Installing();
}

class InstallFailed extends InstallProgress {
  const InstallFailed(this.message);
  final String message;
}

abstract interface class ApkInstaller {
  Stream<InstallProgress> install(Uri apkUrl, String fileName);
}

/// Downloads with Android's download manager and opens the system installer.
class OtaApkInstaller implements ApkInstaller {
  @override
  Stream<InstallProgress> install(Uri apkUrl, String fileName) async* {
    try {
      await for (final event in OtaUpdate().execute(
        apkUrl.toString(),
        destinationFilename: fileName,
      )) {
        yield mapOtaEvent(event.status, event.value);
      }
    } catch (_) {
      yield const InstallFailed('Gagal memulai unduhan. Coba lagi.');
    }
  }
}

InstallProgress mapOtaEvent(OtaStatus status, String? value) {
  switch (status) {
    case OtaStatus.DOWNLOADING:
      return Downloading(int.tryParse(value ?? '') ?? 0);
    case OtaStatus.INSTALLING:
    case OtaStatus.INSTALLATION_DONE:
      return const Installing();
    case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
      return const InstallFailed(
        'Izinkan Bekara memasang aplikasi, lalu coba lagi.',
      );
    case OtaStatus.ALREADY_RUNNING_ERROR:
      return const InstallFailed('Unduhan masih berjalan. Tunggu sebentar.');
    case OtaStatus.DOWNLOAD_ERROR:
    case OtaStatus.CANCELED:
      return const InstallFailed('Gagal mengunduh. Periksa koneksi.');
    case OtaStatus.CHECKSUM_ERROR:
    case OtaStatus.INSTALLATION_ERROR:
    case OtaStatus.INTERNAL_ERROR:
      return const InstallFailed('Pembaruan gagal dipasang. Coba lagi.');
  }
}

final apkInstallerProvider = Provider<ApkInstaller>((_) => OtaApkInstaller());
