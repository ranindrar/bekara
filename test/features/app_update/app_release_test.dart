import 'package:bekara/features/app_update/domain/app_release.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> manifest({
  Object? version = '0.2.0',
  Object? build = 3,
  Object? minBuild = 2,
  Object? apk = 'bekara-0.2.0.apk',
}) => {
  'version': version,
  'build': build,
  'min_build': minBuild,
  'apk': apk,
  'notes': 'Edit transaksi',
  'released_at': '2026-11-30T10:00:00Z',
};

AppRelease release({int build = 3, int minBuild = 2}) =>
    AppRelease.tryParse(manifest(build: build, minBuild: minBuild))!;

void main() {
  test('parses full manifest', () {
    final r = AppRelease.tryParse(manifest())!;
    expect(r.version, '0.2.0');
    expect(r.build, 3);
    expect(r.minBuild, 2);
    expect(r.apk, 'bekara-0.2.0.apk');
    expect(r.notes, 'Edit transaksi');
    expect(r.releasedAt, DateTime.parse('2026-11-30T10:00:00Z'));
  });

  test('notes and released_at are optional', () {
    final r = AppRelease.tryParse({
      'version': '0.2.0',
      'build': 3,
      'min_build': 1,
      'apk': 'bekara-0.2.0.apk',
      'released_at': 'kemarin',
    })!;
    expect(r.notes, '');
    expect(r.releasedAt, isNull);
  });

  test('rejects invalid', () {
    expect(AppRelease.tryParse(null), isNull);
    expect(AppRelease.tryParse(<Object?>[]), isNull);
    expect(AppRelease.tryParse(manifest(build: '3')), isNull);
    expect(AppRelease.tryParse(manifest(build: 0)), isNull);
    expect(AppRelease.tryParse(manifest(minBuild: -1)), isNull);
    expect(AppRelease.tryParse(manifest(apk: '../x.apk')), isNull);
    expect(AppRelease.tryParse(manifest(apk: 'dir/x.apk')), isNull);
    expect(AppRelease.tryParse(manifest(version: '')), isNull);
    expect(AppRelease.tryParse(manifest(apk: '')), isNull);
  });

  test('newer build => optional', () {
    expect(
      decideUpdate(installedBuild: 2, release: release(build: 3, minBuild: 2)),
      UpdateDecision.optional,
    );
  });

  test('below min_build => required', () {
    expect(
      decideUpdate(installedBuild: 2, release: release(build: 4, minBuild: 3)),
      UpdateDecision.required,
    );
  });

  test('same or older build => none', () {
    expect(
      decideUpdate(installedBuild: 3, release: release(build: 3, minBuild: 3)),
      UpdateDecision.none,
    );
    expect(
      decideUpdate(installedBuild: 5, release: release(build: 3, minBuild: 4)),
      UpdateDecision.none,
    );
  });
}
