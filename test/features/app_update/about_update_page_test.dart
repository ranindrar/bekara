import 'dart:async';

import 'package:bekara/app/theme.dart';
import 'package:bekara/features/app_update/application/app_update_providers.dart';
import 'package:bekara/features/app_update/data/apk_installer.dart';
import 'package:bekara/features/app_update/data/app_update_repository.dart';
import 'package:bekara/features/app_update/domain/app_release.dart';
import 'package:bekara/features/app_update/presentation/about_update_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _release = AppRelease.tryParse({
  'version': '0.2.0',
  'build': 3,
  'min_build': 1,
  'apk': 'bekara-0.2.0.apk',
  'notes': 'Edit transaksi',
})!;

class _FakeInstaller implements ApkInstaller {
  int calls = 0;
  @override
  Stream<InstallProgress> install(Uri apkUrl, String fileName) {
    calls++;
    return StreamController<InstallProgress>().stream;
  }
}

Future<({ProviderContainer container, int Function() checks})> _pump(
  WidgetTester t,
  UpdateStatus status, {
  ApkInstaller? installer,
}) async {
  var checks = 0;
  final container = ProviderContainer(
    overrides: [
      installedVersionProvider.overrideWith(
        (ref) async => (version: '0.1.0', build: 2),
      ),
      updateStatusProvider.overrideWith((ref) async {
        checks++;
        return status;
      }),
      appUpdateRepositoryProvider.overrideWithValue(
        AppUpdateRepository(supabaseUrl: 'https://x.supabase.co'),
      ),
      apkInstallerProvider.overrideWithValue(installer ?? _FakeInstaller()),
    ],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: const AboutUpdatePage(),
      ),
    ),
  );
  await t.pumpAndSettle();
  return (container: container, checks: () => checks);
}

UpdateStatus _status(UpdateDecision d, {bool failed = false}) => UpdateStatus(
  installedBuild: 2,
  installedVersion: '0.1.0',
  release: d == UpdateDecision.none ? null : _release,
  decision: d,
  checkFailed: failed,
);

void main() {
  testWidgets('about page shows installed version', (t) async {
    await _pump(t, _status(UpdateDecision.none));
    expect(find.text('Versi 0.1.0 (build 2)'), findsOneWidget);
  });

  testWidgets('Cek pembaruan with none shows up-to-date', (t) async {
    final h = await _pump(t, _status(UpdateDecision.none));
    final before = h.checks();
    await t.tap(find.text('Cek pembaruan'));
    await t.pumpAndSettle();
    expect(h.checks(), before + 1);
    expect(find.text('Bekara sudah versi terbaru'), findsOneWidget);
  });

  testWidgets('Cek pembaruan with optional shows Perbarui', (t) async {
    final installer = _FakeInstaller();
    await _pump(t, _status(UpdateDecision.optional), installer: installer);
    expect(find.text('Versi 0.2.0 tersedia'), findsOneWidget);
    expect(find.text('Edit transaksi'), findsOneWidget);
    await t.tap(find.text('Perbarui'));
    await t.pump();
    expect(installer.calls, 1);
  });

  testWidgets('failed check shows message', (t) async {
    await _pump(t, _status(UpdateDecision.none, failed: true));
    expect(
      find.text('Tidak bisa memeriksa pembaruan. Periksa koneksi.'),
      findsOneWidget,
    );
    expect(find.text('Bekara sudah versi terbaru'), findsNothing);
  });
}
