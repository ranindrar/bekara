import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/auth/application/password_recovery.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/auth/presentation/auth_gate.dart';
import 'package:bekara/features/auth/presentation/new_password_page.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException;

import 'fake_auth_service.dart';

const _onboarding = 'Mulai bersama Bekara';

Future<ProviderContainer> _pumpGate(
  WidgetTester t,
  FakeAuthService auth, {
  ThemePreferences? prefs,
  bool initialRecovery = false,
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        initialPasswordRecoveryProvider.overrideWithValue(initialRecovery),
        supabaseClientProvider.overrideWithValue(null),
        authServiceProvider.overrideWithValue(auth),
        themePreferencesProvider.overrideWithValue(
          prefs ?? InMemoryThemePreferences(),
        ),
        // A fresh account without a household lands on onboarding.
        householdContextProvider.overrideWith(
          (ref) async => const HouseholdContext(displayName: 'Asqa'),
        ),
      ],
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: const AuthGate(),
      ),
    ),
  );
  await t.pumpAndSettle();
  return ProviderScope.containerOf(t.element(find.byType(AuthGate)));
}

Future<void> _fill(WidgetTester t, String label, String value) =>
    t.enterText(find.widgetWithText(TextFormField, label), value);

Future<void> _enterCode(WidgetTester t, String code) async {
  await t.enterText(find.byKey(const Key('otp-code')), code);
  await t.pump();
  await t.tap(find.text('Konfirmasi'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('signup without session opens code screen', (t) async {
    final auth = FakeAuthService();
    await _pumpGate(t, auth);

    await t.tap(find.text('Belum punya akun? Daftar'));
    await t.pump();
    await _fill(t, 'Nama', 'Asqa');
    await _fill(t, 'Email', 'asqa@contoh.test');
    await _fill(t, 'Kata sandi', 'rahasia123');
    await t.tap(find.widgetWithText(FilledButton, 'Daftar'));
    await t.pumpAndSettle();

    expect(find.text('Masukkan kode'), findsOneWidget);
    expect(find.text('asqa@contoh.test'), findsOneWidget);
    expect(auth.calls, ['signUp:Asqa:asqa@contoh.test']);
  });

  testWidgets('signup code verified goes to onboarding', (t) async {
    final auth = FakeAuthService();
    await _pumpGate(t, auth);
    await t.tap(find.text('Belum punya akun? Daftar'));
    await t.pump();
    await _fill(t, 'Nama', 'Asqa');
    await _fill(t, 'Email', 'asqa@contoh.test');
    await _fill(t, 'Kata sandi', 'rahasia123');
    await t.tap(find.widgetWithText(FilledButton, 'Daftar'));
    await t.pumpAndSettle();

    await _enterCode(t, '12345678');

    expect(auth.calls.last, 'verifySignup:asqa@contoh.test:12345678');
    expect(find.text('Masukkan kode'), findsNothing);
    expect(find.text(_onboarding), findsOneWidget);
  });

  testWidgets('unconfirmed sign in opens code screen and resends code', (
    t,
  ) async {
    final auth = FakeAuthService()
      ..signInError = const AuthApiException(
        'Email not confirmed',
        statusCode: '400',
        code: 'email_not_confirmed',
      );
    await _pumpGate(t, auth);
    await _fill(t, 'Email', 'asqa@contoh.test');
    await _fill(t, 'Kata sandi', 'rahasia123');
    await t.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await t.pumpAndSettle();

    expect(find.text('Masukkan kode'), findsOneWidget);
    expect(auth.calls, [
      'signIn:asqa@contoh.test:rahasia123',
      'resendSignup:asqa@contoh.test',
    ]);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('wrong password shows Email atau kata sandi salah', (t) async {
    final auth = FakeAuthService()
      ..signInError = const AuthApiException(
        'Invalid login credentials',
        statusCode: '400',
        code: 'invalid_credentials',
      );
    await _pumpGate(t, auth);
    await _fill(t, 'Email', 'asqa@contoh.test');
    await _fill(t, 'Kata sandi', 'salah1234');
    await t.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await t.pump();

    expect(find.text('Email atau kata sandi salah'), findsOneWidget);
    expect(find.textContaining('koneksi'), findsNothing);
  });

  testWidgets('forgot password: email -> code -> new password -> app', (
    t,
  ) async {
    final prefs = InMemoryThemePreferences();
    final auth = FakeAuthService();
    final container = await _pumpGate(t, auth, prefs: prefs);
    await _fill(t, 'Email', 'asqa@contoh.test');
    await t.tap(find.text('Lupa kata sandi?'));
    await t.pumpAndSettle();

    // Email is carried over from the sign-in form.
    expect(find.widgetWithText(AppBar, 'Lupa kata sandi'), findsOneWidget);
    expect(find.text('asqa@contoh.test'), findsOneWidget);
    await t.tap(find.text('Kirim kode'));
    await t.pumpAndSettle();
    expect(auth.calls, ['resetPassword:asqa@contoh.test']);
    expect(find.text('Masukkan kode'), findsOneWidget);

    await _enterCode(t, '87654321');

    // Recovery session: new password screen, not the app.
    expect(find.byType(NewPasswordPage), findsOneWidget);
    expect(find.text(_onboarding), findsNothing);
    expect(await prefs.read(recoveryPendingKey), '1');

    await _fill(t, 'Kata sandi baru', 'rahasia-baru');
    await _fill(t, 'Ulangi kata sandi baru', 'rahasia-baru');
    await t.tap(find.text('Simpan kata sandi'));
    await t.pumpAndSettle();

    expect(auth.calls.last, 'updatePassword:rahasia-baru');
    expect(find.byType(NewPasswordPage), findsNothing);
    expect(find.text(_onboarding), findsOneWidget);
    expect(container.read(passwordRecoveryProvider), isFalse);
    expect(await prefs.read(recoveryPendingKey), '0');
  });

  testWidgets('recovery session shows new password page, not the app', (
    t,
  ) async {
    final auth = FakeAuthService(userId: 'u1', email: 'asqa@contoh.test');
    final container = await _pumpGate(t, auth);
    expect(find.text(_onboarding), findsOneWidget);

    await container.read(passwordRecoveryProvider.notifier).begin();
    await t.pumpAndSettle();
    expect(find.byType(NewPasswordPage), findsOneWidget);
    expect(find.text(_onboarding), findsNothing);
  });

  testWidgets('new password validates before saving', (t) async {
    final auth = FakeAuthService(userId: 'u1', email: 'asqa@contoh.test');
    final container = await _pumpGate(t, auth);
    await container.read(passwordRecoveryProvider.notifier).begin();
    await t.pumpAndSettle();

    await _fill(t, 'Kata sandi baru', 'rahasia-baru');
    await _fill(t, 'Ulangi kata sandi baru', 'rahasia-lain');
    await t.tap(find.text('Simpan kata sandi'));
    await t.pumpAndSettle();
    expect(find.text('Ulangi kata sandi baru belum sama'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('leaving new password page signs out', (t) async {
    final prefs = InMemoryThemePreferences();
    final auth = FakeAuthService(userId: 'u1', email: 'asqa@contoh.test');
    final container = await _pumpGate(t, auth, prefs: prefs);
    await container.read(passwordRecoveryProvider.notifier).begin();
    await t.pumpAndSettle();

    await t.tap(find.text('Batal'));
    await t.pumpAndSettle();

    expect(auth.calls, ['signOut']);
    expect(find.widgetWithText(FilledButton, 'Masuk'), findsOneWidget);
    expect(container.read(passwordRecoveryProvider), isFalse);
    expect(await prefs.read(recoveryPendingKey), '0');
  });

  testWidgets('system back on new password page also signs out', (t) async {
    final auth = FakeAuthService(userId: 'u1', email: 'asqa@contoh.test');
    final container = await _pumpGate(t, auth);
    await container.read(passwordRecoveryProvider.notifier).begin();
    await t.pumpAndSettle();

    await t.binding.handlePopRoute();
    await t.pumpAndSettle();

    expect(auth.calls, ['signOut']);
    expect(container.read(passwordRecoveryProvider), isFalse);
  });

  group('recovery left over from a killed app', () {
    testWidgets('session restored after start opens new password page', (
      t,
    ) async {
      final prefs = InMemoryThemePreferences();
      await prefs.write(recoveryPendingKey, '1');
      final auth = FakeAuthService();
      await _pumpGate(t, auth, prefs: prefs, initialRecovery: true);
      expect(find.widgetWithText(FilledButton, 'Masuk'), findsOneWidget);

      // Supabase restores the persisted session only after start-up.
      auth.restoreSession('asqa@contoh.test');
      await t.pump(); // auth event delivered
      await t.pump();
      expect(find.byType(NewPasswordPage), findsOneWidget);
      expect(find.byType(HouseholdGate), findsNothing);
      await t.pumpAndSettle();
      expect(find.byType(NewPasswordPage), findsOneWidget);
      expect(find.text(_onboarding), findsNothing);
    });

    testWidgets('session present at start opens new password page', (t) async {
      final auth = FakeAuthService(userId: 'u1', email: 'asqa@contoh.test');
      await _pumpGate(t, auth, initialRecovery: true);
      expect(find.byType(NewPasswordPage), findsOneWidget);
      expect(find.text(_onboarding), findsNothing);
    });

    testWidgets('losing the session ends it, a later sign in opens the app', (
      t,
    ) async {
      final prefs = InMemoryThemePreferences();
      await prefs.write(recoveryPendingKey, '1');
      final auth = FakeAuthService(userId: 'u1', email: 'asqa@contoh.test');
      final container = await _pumpGate(
        t,
        auth,
        prefs: prefs,
        initialRecovery: true,
      );

      await auth.signOut(); // e.g. the refresh token was rejected
      await t.pumpAndSettle();
      expect(container.read(passwordRecoveryProvider), isFalse);
      expect(await prefs.read(recoveryPendingKey), '0');

      await auth.signIn('asqa@contoh.test', 'rahasia-lama');
      await t.pumpAndSettle();
      expect(find.byType(NewPasswordPage), findsNothing);
      expect(find.text(_onboarding), findsOneWidget);
    });
  });

  testWidgets('saved password counts even if clearing the flag fails', (
    t,
  ) async {
    final prefs = _FailingClearPreferences();
    final auth = FakeAuthService(userId: 'u1', email: 'asqa@contoh.test');
    final container = await _pumpGate(t, auth, prefs: prefs);
    await container.read(passwordRecoveryProvider.notifier).begin();
    await t.pumpAndSettle();

    await _fill(t, 'Kata sandi baru', 'rahasia-baru');
    await _fill(t, 'Ulangi kata sandi baru', 'rahasia-baru');
    await t.tap(find.text('Simpan kata sandi'));
    await t.pump();

    expect(auth.calls.last, 'updatePassword:rahasia-baru');
    expect(find.text('Kata sandi baru disimpan.'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byType(NewPasswordPage), findsNothing);
    expect(find.text(_onboarding), findsOneWidget);
    expect(container.read(passwordRecoveryProvider), isFalse);
  });
}

/// Clearing the recovery flag fails (storage error); setting it works.
class _FailingClearPreferences extends InMemoryThemePreferences {
  @override
  Future<void> write(String key, String value) async {
    if (key == recoveryPendingKey && value == '0') {
      throw StateError('storage unavailable');
    }
    await super.write(key, value);
  }
}
