import 'package:bekara/app/security/app_lock_controller.dart';
import 'package:bekara/app/security/device_authenticator.dart';
import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/features/settings/presentation/security_settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ProviderContainer> _pump(
  WidgetTester t,
  AppLockState initial, {
  FakeAuthenticator? auth,
  ThemePreferences? prefs,
}) async {
  final container = ProviderContainer(
    overrides: [
      themePreferencesProvider.overrideWithValue(
        prefs ?? InMemoryThemePreferences(),
      ),
      deviceAuthenticatorProvider.overrideWithValue(
        auth ?? FakeAuthenticator(),
      ),
      initialAppLockStateProvider.overrideWithValue(initial),
    ],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: const SecuritySettingsPage(),
      ),
    ),
  );
  return container;
}

final _switchFinder = find.widgetWithText(SwitchListTile, 'Kunci aplikasi');

SwitchListTile _switch(WidgetTester t) =>
    t.widget<SwitchListTile>(_switchFinder);

void main() {
  testWidgets('security page disables switch on unsupported device', (t) async {
    await _pump(
      t,
      const AppLockState(available: false),
      auth: FakeAuthenticator(available: false),
    );
    await t.pump();
    expect(find.text('Atur kunci layar HP terlebih dahulu'), findsOneWidget);
    expect(_switch(t).onChanged, isNull);
    expect(_switch(t).value, isFalse);
  });

  testWidgets('supported device has no hint and an active switch', (t) async {
    await _pump(t, const AppLockState(available: true));
    expect(find.text('Atur kunci layar HP terlebih dahulu'), findsNothing);
    expect(_switch(t).onChanged, isNotNull);
  });

  testWidgets('timeout choices appear only when lock enabled', (t) async {
    final c = await _pump(t, const AppLockState(available: true));
    expect(find.text('Kunci setelah'), findsNothing);
    expect(find.text('Langsung'), findsNothing);

    await t.tap(_switchFinder);
    await t.pumpAndSettle();
    expect(c.read(appLockControllerProvider).enabled, isTrue);
    expect(find.text('Kunci setelah'), findsOneWidget);
    expect(find.text('Langsung'), findsOneWidget);
    expect(find.text('1 menit'), findsOneWidget);
    expect(find.text('5 menit'), findsOneWidget);

    await t.tap(find.text('5 menit'));
    await t.pumpAndSettle();
    expect(
      c.read(appLockControllerProvider).timeout,
      const Duration(seconds: 300),
    );

    await t.tap(_switchFinder);
    await t.pumpAndSettle();
    expect(c.read(appLockControllerProvider).enabled, isFalse);
    expect(find.text('Langsung'), findsNothing);
  });

  testWidgets('failed verification leaves the switch off', (t) async {
    final c = await _pump(
      t,
      const AppLockState(available: true),
      auth: FakeAuthenticator(result: false),
    );
    await t.tap(_switchFinder);
    await t.pumpAndSettle();
    expect(c.read(appLockControllerProvider).enabled, isFalse);
    expect(_switch(t).value, isFalse);
    expect(find.text('Langsung'), findsNothing);
  });

  testWidgets('enabled lock can be turned off when availability is unknown', (
    t,
  ) async {
    final c = await _pump(t, const AppLockState(enabled: true));
    expect(_switch(t).onChanged, isNotNull);
    await t.tap(_switchFinder);
    await t.pumpAndSettle();
    expect(c.read(appLockControllerProvider).enabled, isFalse);
  });

  testWidgets('opening the page re-checks availability', (t) async {
    await _pump(
      t,
      const AppLockState(available: false),
      auth: FakeAuthenticator(available: true),
    );
    await t.pumpAndSettle();
    expect(find.text('Atur kunci layar HP terlebih dahulu'), findsNothing);
    expect(_switch(t).onChanged, isNotNull);
  });

  testWidgets('returning to the app re-checks availability', (t) async {
    final auth = FakeAuthenticator(available: false);
    await _pump(t, const AppLockState(available: false), auth: auth);
    await t.pumpAndSettle();
    expect(_switch(t).onChanged, isNull);

    // The user sets a screen lock in Android settings, then comes back.
    auth.available = true;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(_switch(t).onChanged, isNotNull);
    expect(find.text('Atur kunci layar HP terlebih dahulu'), findsNothing);
  });

  testWidgets('a failed save reverts the switch and shows a message', (
    t,
  ) async {
    final c = await _pump(
      t,
      const AppLockState(available: true),
      prefs: _FailingWritePrefs(),
    );
    await t.tap(_switchFinder);
    await t.pumpAndSettle();
    expect(c.read(appLockControllerProvider).enabled, isFalse);
    expect(_switch(t).value, isFalse);
    expect(find.text('Pengaturan kunci gagal disimpan.'), findsOneWidget);
  });
}

class _FailingWritePrefs extends InMemoryThemePreferences {
  @override
  Future<void> write(String key, String value) async =>
      throw StateError('disk full');
}
