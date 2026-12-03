import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/household/data/household_service.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/domain/household_members.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:bekara/features/cash_flow/presentation/cash_flow_page.dart';
import 'package:bekara/features/finance/presentation/filter_providers.dart';
import 'package:bekara/features/profile/presentation/profile_page.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException;

import '../auth/fake_auth_service.dart';

class _FakeHousehold implements HouseholdService {
  _FakeHousehold(this.context);

  HouseholdContext context;
  HouseholdMembers members = const HouseholdMembers(
    members: [],
    invitations: [],
    canLeave: false,
  );
  Object? leaveError;
  final calls = <String>[];

  @override
  Future<HouseholdContext> getMyContext() async => context;

  @override
  Future<HouseholdMembers> listMembers() async => members;

  @override
  Future<void> leaveHousehold() async {
    calls.add('leaveHousehold');
    if (leaveError != null) throw leaveError!;
    context = HouseholdContext(displayName: context.displayName);
  }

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
  AppDatabase? database,
}) async {
  final db = database ?? AppDatabase(NativeDatabase.memory());
  if (database == null) addTearDown(db.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        supabaseClientProvider.overrideWithValue(null),
        appDatabaseProvider.overrideWithValue(db),
        authServiceProvider.overrideWithValue(auth),
        themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
        householdServiceProvider.overrideWithValue(household),
        cashFlowOnlineProvider.overrideWith((ref) => Stream.value(true)),
        personalStartDayProvider.overrideWith((ref) async => null),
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
    await t.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final household = _FakeHousehold(_context(role: 'MEMBER'));
    await _pump(t, auth: _auth(), household: household);

    await t.ensureVisible(find.text('Periode & tanggal gajian'));
    await t.pumpAndSettle();
    await t.tap(find.text('Periode & tanggal gajian'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Berlaku mulai periode berikutnya.'),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('period-day-26')));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();

    expect(household.calls, ['setHouseholdPeriodStartDay:26']);
    expect(
      find.text('Tanggal 26 · terakhir diubah oleh Asqa Daulia, 1 Des 2026'),
      findsOneWidget,
    );
  });

  group('anggota keluarga', () {
    // Tall enough for the whole (lazy) profile list.
    setUp(() {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.views.first.physicalSize = const Size(
        1200,
        4800,
      );
      binding.platformDispatcher.views.first.devicePixelRatio = 3;
    });
    tearDown(() {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.views.first.resetPhysicalSize();
      binding.platformDispatcher.views.first.resetDevicePixelRatio();
    });

    HouseholdMembers members({bool canLeave = false}) => HouseholdMembers(
      members: [
        HouseholdMember(
          userId: 'u1',
          displayName: 'Randy',
          email: 'randy@contoh.test',
          role: 'OWNER',
          joinedAt: DateTime(2026, 11, 30, 10),
          isMe: false,
        ),
        HouseholdMember(
          userId: 'u2',
          displayName: 'Asqa Daulia',
          email: 'asqa@contoh.test',
          role: 'MEMBER',
          joinedAt: DateTime(2026, 12, 2, 10),
          isMe: true,
        ),
      ],
      invitations: [
        PendingInvitation(
          email: 'nanti@contoh.test',
          expiresAt: DateTime(2026, 12, 9, 10),
        ),
      ],
      canLeave: canLeave,
    );

    Future<void> pending(AppDatabase db, String reference, String owner) => db
        .into(db.pendingMutations)
        .insert(
          PendingMutationsCompanion.insert(
            clientReferenceId: reference,
            operation: 'post_transaction',
            payloadJson: '{"params":{}}',
            ownerUserId: Value(owner),
          ),
        );

    Future<void> tapLeave(WidgetTester t) async {
      await t.ensureVisible(find.text('Tinggalkan keluarga ini'));
      await t.pumpAndSettle();
      await t.tap(find.text('Tinggalkan keluarga ini'));
      await t.pumpAndSettle();
    }

    testWidgets('lists members and waiting invitations', (t) async {
      final household = _FakeHousehold(_context())..members = members();
      await _pump(t, auth: _auth(), household: household);

      expect(find.text('Randy'), findsOneWidget);
      expect(find.text('Pemilik · sejak 30 Nov 2026'), findsOneWidget);
      expect(find.text('Asqa Daulia (kamu)'), findsOneWidget);
      expect(find.text('Anggota · sejak 2 Des 2026'), findsOneWidget);
      expect(find.text('nanti@contoh.test'), findsOneWidget);
      expect(
        find.text('Undangan menunggu · berlaku s/d 9 Des 2026'),
        findsOneWidget,
      );
      expect(find.text('Tinggalkan keluarga ini'), findsNothing);
    });

    testWidgets('leaving an empty household clears this phone', (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db
          .into(db.syncCursors)
          .insert(SyncCursorsCompanion.insert(householdId: 'h1'));
      await pending(db, 'other', 'partner');
      final household = _FakeHousehold(_context())
        ..members = members(canLeave: true);
      await _pump(t, auth: _auth(), household: household, database: db);

      await tapLeave(t);
      expect(find.text('Tinggalkan keluarga?'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Tinggalkan'));
      await t.pumpAndSettle();

      expect(household.calls, ['leaveHousehold']);
      expect(await db.select(db.syncCursors).get(), isEmpty);
      // Another account's unsent changes stay for when it signs in again.
      expect(await db.select(db.pendingMutations).get(), hasLength(1));
      expect(find.text('Keluarga Zayyan'), findsNothing);
    });

    testWidgets('cancel keeps the household', (t) async {
      final household = _FakeHousehold(_context())
        ..members = members(canLeave: true);
      await _pump(t, auth: _auth(), household: household);
      await tapLeave(t);
      await t.tap(find.widgetWithText(TextButton, 'Batal'));
      await t.pumpAndSettle();
      expect(household.calls, isEmpty);
      expect(find.text('Keluarga Zayyan'), findsOneWidget);
    });

    testWidgets('leave is refused while changes are unsent', (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await pending(db, 'r1', 'u2');
      final household = _FakeHousehold(_context())
        ..members = members(canLeave: true);
      await _pump(t, auth: _auth(), household: household, database: db);

      await tapLeave(t);
      await t.tap(find.widgetWithText(FilledButton, 'Tinggalkan'));
      await t.pumpAndSettle();

      expect(household.calls, isEmpty);
      expect(
        find.text(
          'Ada 1 transaksi belum terkirim. Sambungkan internet dulu agar '
          'tidak hilang.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('server refusal for a household with transactions', (t) async {
      final household = _FakeHousehold(_context())
        ..members = members(canLeave: true)
        ..leaveError = Exception('VALIDATION_ERROR: household not empty');
      await _pump(t, auth: _auth(), household: household);

      await tapLeave(t);
      await t.tap(find.widgetWithText(FilledButton, 'Tinggalkan'));
      await t.pumpAndSettle();

      expect(household.calls, ['leaveHousehold']);
      expect(
        find.text(
          'Keluarga ini sudah punya transaksi, jadi tidak bisa ditinggalkan.',
        ),
        findsOneWidget,
      );
      expect(find.text('Keluarga Zayyan'), findsOneWidget);
    });
  });
}
