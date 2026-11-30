import 'package:bekara/features/app_update/data/apk_installer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ota_update/ota_update.dart';

void main() {
  test('downloading maps percent, bad value to 0', () {
    expect(
      (mapOtaEvent(OtaStatus.DOWNLOADING, '42') as Downloading).percent,
      42,
    );
    expect(
      (mapOtaEvent(OtaStatus.DOWNLOADING, null) as Downloading).percent,
      0,
    );
  });

  test('installing states map to Installing', () {
    expect(mapOtaEvent(OtaStatus.INSTALLING, null), isA<Installing>());
    expect(mapOtaEvent(OtaStatus.INSTALLATION_DONE, null), isA<Installing>());
  });

  test('every error status maps to an Indonesian failure', () {
    const errors = [
      OtaStatus.ALREADY_RUNNING_ERROR,
      OtaStatus.INSTALLATION_ERROR,
      OtaStatus.PERMISSION_NOT_GRANTED_ERROR,
      OtaStatus.INTERNAL_ERROR,
      OtaStatus.DOWNLOAD_ERROR,
      OtaStatus.CHECKSUM_ERROR,
      OtaStatus.CANCELED,
    ];
    for (final s in errors) {
      final r = mapOtaEvent(s, 'boom');
      expect(r, isA<InstallFailed>(), reason: s.name);
      expect((r as InstallFailed).message, isNot(contains('boom')));
    }
    expect(
      (mapOtaEvent(OtaStatus.PERMISSION_NOT_GRANTED_ERROR, null)
              as InstallFailed)
          .message,
      contains('Izinkan'),
    );
  });
}
