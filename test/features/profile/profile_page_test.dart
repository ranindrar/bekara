import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/household/data/household_service.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:bekara/features/profile/presentation/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException;

import '../auth/fake_auth_service.dart';

class _FakeHousehold implements HouseholdService {
  _FakeHousehold(this.context);

  HouseholdContext context;
  final calls = <String>[];

  @override
  Future<HouseholdContext> getMyContext() async => context;

  @override
  Future<void> updateMyProfile(String displayName) async {
    calls.add('updateMyProfile:$displayName');
    context = HouseholdContext(
      displayName: displayName.trim(),
      householdId: context.householdId,
      householdName: context.householdName,
      role: context.role,
      reportingStartDay: context.reportingStartDay,
    );
  }

  @override
  Future<void> setHouseholdPeriodStartDay(int day) async {
    calls.add('setHouseholdPeriodStartDay:$day');
    context = HouseholdContext(
      displayName: context.displayName,
      householdId: context.householdId,
      householdName: context.householdName,
      role: context.role,
      reportingStartDay: day,
      periodStartDayChangedBy: context.displayName,
      periodStartDayChangedAt: DateTime(2026, 12, 1),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HouseholdContext _context({
  String role = 'MEMBER',
  String? changedBy,
  DateTime? changedAt,
}) => HouseholdContext(
  displayName: 'Asqa Daulia',
  householdId: 'h1',
  householdName: 'Keluarga Zayyan',
  role: role,
  reportingStartDay: 25,
  periodStartDayChangedBy: changedBy,
  periodStartDayChangedAt: changedAt,
);

Future<void> _pump(
  WidgetTester t, {
  required FakeAuthService auth,
  required _FakeHousehold household,
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        supabaseClientProvider.overrideWithValue(null),
        authServiceProvider.overrideWithValue(auth),
        themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
        householdServiceProvider.overrideWithValue(household),
        householdContextProvider.overrideWith(
          (ref) => ref.watch(householdServiceProvider).getMyContext(),
        ),
      ],
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: const ProfilePage(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

FakeAuthService _auth() =>
    FakeAuthService(userId: 'u2', email: 'asqa@contoh.test');

Future<void> _fill(WidgetTester t, String label, String value) =>
    t.enterText(find.widgetWithText(TextField, label), value);

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('shows initials, name, email, household and role', (t) async {
    await _pump(t, auth: _auth(), household: _FakeHousehold(_context()));

    expect(find.text('AD'), findsOneWidget);
    expect(find.text('Asqa Daulia'), findsOneWidget);
    expect(find.text('asqa@contoh.test'), findsOneWidget);
    expect(find.text('asqa@contoh.test · dipakai untuk masuk'), findsOneWidget);
    expect(find.text('Keluarga Zayyan'), findsOneWidget);
    expect(find.text('Peran: Anggota'), findsOneWidget);
    expect(
      find.text('Tanggal 25 · diatur saat keluarga dibuat'),
      findsOneWidget,
    );
  });

  testWidgets('shows last changed by', (t) async {
    await _pump(
      t,
      auth: _auth(),
      household: _FakeHousehold(
        _context(changedBy: 'Randy', changedAt: DateTime(2026, 12, 1, 9)),
      ),
    );
    expect(
      find.text('Tanggal 25 · terakhir diubah oleh Randy, 1 Des 2026'),
      findsOneWidget,
    );
  });

  testWidgets('edit name validates and saves then reloads context', (t) async {
    final household = _FakeHousehold(_context());
    await _pump(t, auth: _auth(), household: household);

    await t.tap(find.text('Nama'));
    await t.pumpAndSettle();
    expect(find.text('Ubah nama'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'A');
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(find.text('Nama minimal 2 karakter'), findsOneWidget);
    expect(household.calls, isEmpty);

    await t.enterText(find.byType(TextField), '  Asqa Baru  ');
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(household.calls, ['updateMyProfile:Asqa Baru']);
    expect(find.text('Ubah nama'), findsNothing);
    expect(find.text('Asqa Baru'), findsOneWidget);
    expect(find.text('AB'), findsOneWidget);
    expect(find.text('Nama disimpan.'), findsOneWidget);
  });

  testWidgets('wrong current password does not call updatePassword', (t) async {
    final auth = _auth()
      ..reauthError = const AuthApiException(
        'Invalid login credentials',
        statusCode: '400',
        code: 'invalid_credentials',
      );
    await _pump(t, auth: auth, household: _FakeHousehold(_context()));

    await t.tap(find.text('Ganti kata sandi'));
    await t.pumpAndSettle();
    await _fill(t, 'Kata sandi saat ini', 'salah1234');
    await _fill(t, 'Kata sandi baru', 'rahasia-baru');
    await _fill(t, 'Ulangi kata sandi baru', 'rahasia-baru');
    await t.tap(find.widgetWithText(FilledButton, 'Ganti kata sandi'));
    await t.pumpAndSettle();

    expect(find.text('Kata sandi saat ini salah'), findsOneWidget);
    expect(auth.calls, ['reauthenticate:asqa@contoh.test:salah1234']);
  });

  testWidgets('change password validates locally first', (t) async {
    final auth = _auth();
    await _pump(t, auth: auth, household: _FakeHousehold(_context()));
    await t.tap(find.text('Ganti kata sandi'));
    await t.pumpAndSettle();
    await _fill(t, 'Kata sandi saat ini', 'rahasia123');
    await _fill(t, 'Kata sandi baru', 'rahasia123');
    await _fill(t, 'Ulangi kata sandi baru', 'rahasia123');
    await t.tap(find.widgetWithText(FilledButton, 'Ganti kata sandi'));
    await t.pumpAndSettle();
    expect(find.text('Kata sandi baru harus berbeda'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('change password success keeps user signed in', (t) async {
    final auth = _auth();
    await _pump(t, auth: auth, household: _FakeHousehold(_context()));
    await t.tap(find.text('Ganti kata sandi'));
    await t.pumpAndSettle();
    await _fill(t, 'Kata sandi saat ini', 'rahasia123');
    await _fill(t, 'Kata sandi baru', 'rahasia-baru');
    await _fill(t, 'Ulangi kata sandi baru', 'rahasia-baru');
    await t.tap(find.widgetWithText(FilledButton, 'Ganti kata sandi'));
    await t.pumpAndSettle();

    expect(auth.calls, [
      'reauthenticate:asqa@contoh.test:rahasia123',
      'updatePassword:rahasia-baru',
    ]);
    expect(auth.calls, isNot(contains('signOut')));
    expect(find.text('Kata sandi diganti.'), findsOneWidget);
    expect(find.byType(ProfilePage), findsOneWidget);
  });

  testWidgets('member can change household period start day', (t) async {
    final household = _FakeHousehold(_context(role: 'MEMBER'));
    await _pump(t, auth: _auth(), household: household);

    await t.ensureVisible(find.text('Awal periode keluarga'));
    await t.pumpAndSettle();
    await t.tap(find.text('Awal periode keluarga'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Berlaku mulai periode berikutnya.'),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('household-period-day')));
    await t.pumpAndSettle();
    await t.tap(find.text('Tanggal 26').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(household.calls, ['setHouseholdPeriodStartDay:26']);
    expect(
      find.text('Tanggal 26 · terakhir diubah oleh Asqa Daulia, 1 Des 2026'),
      findsOneWidget,
    );
  });
}
