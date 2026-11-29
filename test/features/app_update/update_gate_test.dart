import 'dart:async';

import 'package:bekara/app/security/app_lock_controller.dart';
import 'package:bekara/app/security/device_authenticator.dart';
import 'package:bekara/app/security/lock_gate.dart';
import 'package:bekara/app/security/recents_privacy.dart';
import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/features/app_update/application/app_update_providers.dart';
import 'package:bekara/features/app_update/data/apk_installer.dart';
import 'package:bekara/features/app_update/data/app_update_repository.dart';
import 'package:bekara/features/app_update/domain/app_release.dart';
import 'package:bekara/features/app_update/presentation/update_gate.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _childKey = Key('app-child');

final _release = AppRelease.tryParse({
  'version': '0.2.0',
  'build': 3,
  'min_build': 2,
  'apk': 'bekara-0.2.0.apk',
  'notes': 'Edit transaksi',
})!;

UpdateStatus _status(UpdateDecision decision) => UpdateStatus(
  installedBuild: 2,
  installedVersion: '0.1.0',
  release: decision == UpdateDecision.none ? null : _release,
  decision: decision,
);

class FakeInstaller implements ApkInstaller {
  final calls = <(Uri, String)>[];
  StreamController<InstallProgress>? controller;

  @override
  Stream<InstallProgress> install(Uri apkUrl, String fileName) {
    calls.add((apkUrl, fileName));
    controller = StreamController<InstallProgress>();
    return controller!.stream;
  }
}

class _FakeRecents implements RecentsPrivacy {
  @override
  Future<void> setScreenshotEnabled(bool enabled) async {}
}

Future<void> _pump(
  WidgetTester t,
  UpdateDecision decision, {
  FakeInstaller? installer,
  AppLockState? lock,
}) async {
  final container = ProviderContainer(
    overrides: [
      updateStatusProvider.overrideWith((ref) async => _status(decision)),
      appUpdateRepositoryProvider.overrideWithValue(
        AppUpdateRepository(supabaseUrl: 'https://x.supabase.co'),
      ),
      apkInstallerProvider.overrideWithValue(installer ?? FakeInstaller()),
      if (lock != null) ...[
        themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
        deviceAuthenticatorProvider.overrideWithValue(
          FakeAuthenticator(result: false),
        ),
        initialAppLockStateProvider.overrideWithValue(lock),
        authServiceProvider.overrideWithValue(null),
        recentsPrivacyProvider.overrideWithValue(_FakeRecents()),
      ],
    ],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        builder: (context, child) => lock == null
            ? UpdateGate(child: child!)
            : LockGate(child: UpdateGate(child: child!)),
        home: const Scaffold(body: Text('isi aplikasi', key: _childKey)),
      ),
    ),
  );
  await t.pump();
}

void main() {
  testWidgets('none shows only child', (t) async {
    await _pump(t, UpdateDecision.none);
    expect(find.byKey(_childKey), findsOneWidget);
    expect(find.text('Perbarui'), findsNothing);
  });

  testWidgets('optional shows overlay with version and notes; Nanti hides it', (
    t,
  ) async {
    await _pump(t, UpdateDecision.optional);
    expect(find.byKey(_childKey), findsOneWidget);
    expect(find.textContaining('0.2.0'), findsWidgets);
    expect(find.text('Edit transaksi'), findsOneWidget);
    await t.tap(find.text('Nanti'));
    await t.pump();
    expect(find.text('Perbarui'), findsNothing);
    expect(find.byKey(_childKey), findsOneWidget);
  });

  testWidgets('required blocks app', (t) async {
    await _pump(t, UpdateDecision.required);
    expect(find.byKey(_childKey), findsNothing);
    expect(find.text('Perbarui'), findsOneWidget);
    expect(find.text('Nanti'), findsNothing);
  });

  testWidgets('Perbarui shows download progress', (t) async {
    final installer = FakeInstaller();
    await _pump(t, UpdateDecision.optional, installer: installer);
    await t.tap(find.text('Perbarui'));
    await t.pump();
    expect(
      installer.calls.single.$1.toString(),
      'https://x.supabase.co/storage/v1/object/public/app-releases/bekara-0.2.0.apk',
    );
    expect(installer.calls.single.$2, 'bekara-0.2.0.apk');
    installer.controller!.add(const Downloading(40));
    await t.pump();
    expect(find.text('Mengunduh 40%'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  for (final decision in [UpdateDecision.optional, UpdateDecision.required]) {
    testWidgets('shows retry after installer error (${decision.name})', (
      t,
    ) async {
      final installer = FakeInstaller();
      await _pump(t, decision, installer: installer);
      await t.tap(find.text('Perbarui'));
      await t.pump();
      installer.controller!.add(const InstallFailed('Gagal mengunduh'));
      await t.pump();
      expect(find.text('Gagal mengunduh'), findsOneWidget);
      await t.tap(find.text('Coba lagi'));
      await t.pump();
      expect(installer.calls, hasLength(2));
    });
  }

  testWidgets('Nanti stays available during download', (t) async {
    final installer = FakeInstaller();
    await _pump(t, UpdateDecision.optional, installer: installer);
    await t.tap(find.text('Perbarui'));
    await t.pump();
    installer.controller!.add(const Downloading(10));
    await t.pump();
    await t.tap(find.text('Nanti'));
    await t.pump();
    expect(find.text('Mengunduh 10%'), findsNothing);
    expect(find.byKey(_childKey), findsOneWidget);
  });

  testWidgets('download stream ending without result offers retry', (
    t,
  ) async {
    final installer = FakeInstaller();
    await _pump(t, UpdateDecision.required, installer: installer);
    await t.tap(find.text('Perbarui'));
    await t.pump();
    installer.controller!.add(const Downloading(60));
    await installer.controller!.close();
    await t.pump();
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  testWidgets('Nanti survives the gate being rebuilt (app lock)', (t) async {
    final show = ValueNotifier(true);
    final container = ProviderContainer(
      overrides: [
        updateStatusProvider.overrideWith(
          (ref) async => _status(UpdateDecision.optional),
        ),
        apkInstallerProvider.overrideWithValue(FakeInstaller()),
      ],
    );
    addTearDown(container.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
          builder: (context, child) => ValueListenableBuilder<bool>(
            valueListenable: show,
            // Mimics LockGate replacing the subtree while locked.
            builder: (_, visible, _) => visible
                ? UpdateGate(child: child!)
                : const Text('terkunci', textDirection: TextDirection.ltr),
          ),
          home: const Scaffold(body: Text('isi aplikasi', key: _childKey)),
        ),
      ),
    );
    await t.pump();
    await t.tap(find.text('Nanti'));
    await t.pump();
    show.value = false;
    await t.pump();
    show.value = true;
    await t.pump();
    expect(find.text('Perbarui'), findsNothing);
    expect(find.byKey(_childKey), findsOneWidget);
  });

  testWidgets('update overlay is not built while locked', (t) async {
    await _pump(
      t,
      UpdateDecision.optional,
      lock: const AppLockState(enabled: true, locked: true, available: true),
    );
    expect(find.text('Bekara terkunci'), findsOneWidget);
    expect(find.text('Perbarui'), findsNothing);
  });
}
