import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/auth/application/password_recovery.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/auth/presentation/otp_code_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException;

import 'fake_auth_service.dart';

final _code = find.byKey(const Key('otp-code'));

FilledButton _confirm(WidgetTester t) =>
    t.widget(find.widgetWithText(FilledButton, 'Konfirmasi'));

Future<ProviderContainer> _pump(
  WidgetTester t,
  FakeAuthService auth, {
  OtpPurpose purpose = OtpPurpose.signup,
  InMemoryThemePreferences? prefs,
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        supabaseClientProvider.overrideWithValue(null),
        authServiceProvider.overrideWithValue(auth),
        themePreferencesProvider.overrideWithValue(
          prefs ?? InMemoryThemePreferences(),
        ),
      ],
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: OtpCodePage(email: 'asqa@contoh.test', purpose: purpose),
      ),
    ),
  );
  return ProviderScope.containerOf(t.element(find.byType(OtpCodePage)));
}

void main() {
  testWidgets('shows email and accepts only 8 digits', (t) async {
    await _pump(t, FakeAuthService());
    expect(find.text('asqa@contoh.test'), findsOneWidget);

    await t.enterText(_code, '12ab345678901');
    await t.pump();
    expect(t.widget<TextField>(_code).controller!.text, '12345678');
  });

  testWidgets('confirm disabled until 8 digits', (t) async {
    final auth = FakeAuthService();
    await _pump(t, auth);
    await t.enterText(_code, '1234567');
    await t.pump();
    expect(_confirm(t).onPressed, isNull);

    await t.enterText(_code, '12345678');
    await t.pump();
    expect(_confirm(t).onPressed, isNotNull);
    await t.tap(find.text('Konfirmasi'));
    await t.pump();
    expect(auth.calls, ['verifySignup:asqa@contoh.test:12345678']);
  });

  testWidgets('resend locked for 60s with countdown', (t) async {
    final auth = FakeAuthService();
    await _pump(t, auth);
    TextButton resend() => t.widget(find.byKey(const Key('otp-resend')));

    expect(find.text('Kirim ulang kode (60)'), findsOneWidget);
    expect(resend().onPressed, isNull);
    await t.pump(const Duration(seconds: 59));
    expect(find.text('Kirim ulang kode (1)'), findsOneWidget);
    expect(resend().onPressed, isNull);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Kirim ulang kode'), findsOneWidget);
    expect(resend().onPressed, isNotNull);

    await t.tap(find.byKey(const Key('otp-resend')));
    await t.pump();
    expect(auth.calls, ['resendSignup:asqa@contoh.test']);
    expect(resend().onPressed, isNull);
    expect(find.text('Kirim ulang kode (60)'), findsOneWidget);
  });

  testWidgets('recovery resend calls resetPassword', (t) async {
    final auth = FakeAuthService();
    await _pump(t, auth, purpose: OtpPurpose.recovery);
    await t.pump(const Duration(seconds: 60));
    await t.tap(find.byKey(const Key('otp-resend')));
    await t.pump();
    expect(auth.calls, ['resetPassword:asqa@contoh.test']);
  });

  testWidgets('wrong code shows otp_expired message and clears recovery flag', (
    t,
  ) async {
    final prefs = InMemoryThemePreferences();
    final auth = FakeAuthService()
      ..verifyError = const AuthApiException(
        'Token has expired or is invalid',
        statusCode: '403',
        code: 'otp_expired',
      );
    final container = await _pump(
      t,
      auth,
      purpose: OtpPurpose.recovery,
      prefs: prefs,
    );
    await t.enterText(_code, '87654321');
    await t.pump();
    await t.tap(find.text('Konfirmasi'));
    await t.pump();

    expect(auth.calls, ['verifyRecovery:asqa@contoh.test:87654321']);
    expect(
      find.text(
        'Kode salah atau sudah kedaluwarsa. Periksa lagi atau kirim ulang kode.',
      ),
      findsOneWidget,
    );
    expect(container.read(passwordRecoveryProvider), isFalse);
    expect(await prefs.read(recoveryPendingKey), '0');
  });

  testWidgets('recovery code sets the recovery flag before verifying', (
    t,
  ) async {
    final auth = FakeAuthService();
    final container = await _pump(t, auth, purpose: OtpPurpose.recovery);
    await t.enterText(_code, '87654321');
    await t.pump();
    await t.tap(find.text('Konfirmasi'));
    await t.pump();
    expect(auth.userId, isNotNull);
    expect(container.read(passwordRecoveryProvider), isTrue);
  });
}
