import 'package:bekara/app/theme.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/finance/data/finance_service.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

class _FakeAuth implements GoTrueClient {
  @override
  User? get currentUser => const User(
    id: 'me',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeClient implements SupabaseClient {
  final _auth = _FakeAuth();

  @override
  GoTrueClient get auth => _auth;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFinance implements FinanceService {
  bool? lastShared;
  String? lastName;
  int postCalls = 0;

  @override
  Future<void> createWallet({
    required String name,
    required String type,
    required String openingBalance,
    bool shared = false,
    bool partnerVisible = true,
  }) async {
    lastName = name;
    lastShared = shared;
  }

  @override
  Future<List<Map<String, dynamic>>> categories([String? direction]) async => [
    {
      'id': 'c1',
      'name': 'Makanan',
      'direction': 'EXPENSE',
      'scope': 'HOUSEHOLD',
      'active': true,
    },
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #postTransaction) postCalls++;
    return super.noSuchMethod(invocation);
  }
}

Widget _host(_FakeFinance fake) => ProviderScope(
  overrides: [
    supabaseClientProvider.overrideWithValue(_FakeClient()),
    financeServiceProvider.overrideWithValue(fake),
    financeDataProvider.overrideWith(
      (ref) async => {
        'dashboard': <String, dynamic>{
          'totalBalance': 0,
          'monthlyIncome': 0,
          'monthlyExpense': 0,
        },
        'wallets': <Map<String, dynamic>>[
          {
            'id': 'w1',
            'name': 'BCA',
            'walletType': 'BANK_ACCOUNT',
            'balance': '100000',
            'availableBalance': '100000',
            'isShared': false,
            'ownerId': 'me',
            'partnerVisible': true,
            'active': true,
            'version': 1,
          },
        ],
        'transactions': <Map<String, dynamic>>[],
        'report': <Map<String, dynamic>>[],
        'pendingCount': 0,
      },
    ),
  ],
  child: MaterialApp(
    theme: _theme(),
    home: const FinanceHomePage(
      contextData: HouseholdContext(
        displayName: 'Rani',
        householdId: 'h1',
        householdName: 'Keluarga',
      ),
    ),
  ),
);

Future<void> _openTab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
  await t.tap(find.byType(FloatingActionButton));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets(
    'wallet sheet uses choice cards and hides partner switch when shared',
    (t) async {
      final fake = _FakeFinance();
      await t.pumpWidget(_host(fake));
      await t.pumpAndSettle();
      await _openTab(t, 'Dompet');

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Tambah dompet'), findsOneWidget);
      expect(find.text('Terlihat oleh pasangan'), findsOneWidget);

      await t.tap(find.text('Dompet bersama'));
      await t.pumpAndSettle();
      expect(find.text('Terlihat oleh pasangan'), findsNothing);

      await t.enterText(find.widgetWithText(TextField, 'Nama'), 'Kas');
      await t.ensureVisible(find.text('Simpan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Simpan'));
      await t.pumpAndSettle();

      expect(fake.lastShared, isTrue);
      expect(fake.lastName, 'Kas');
      expect(find.byType(BottomSheet), findsNothing);
    },
  );

  testWidgets('transaction sheet keeps open on invalid amount', (t) async {
    final fake = _FakeFinance();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Catat transaksi'), findsOneWidget);

    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Masukkan nominal yang valid.'), findsOneWidget);
    expect(fake.postCalls, 0);
  });

  testWidgets('transfer card replaces the transfer switch', (t) async {
    final fake = _FakeFinance();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    expect(find.text('Transfer internal'), findsNothing);
    expect(
      find.widgetWithText(DropdownButtonFormField<String>, 'Kategori'),
      findsOneWidget,
    );

    await t.tap(find.text('Transfer'));
    await t.pumpAndSettle();
    expect(find.text('Tidak ada dompet tujuan yang tersedia.'), findsOneWidget);
    expect(find.text('Kategori'), findsNothing);
    expect(find.text('Siapa yang boleh melihat?'.toUpperCase()), findsNothing);

    await t.tap(find.text('Pemasukan'));
    await t.pumpAndSettle();
    expect(find.text('Tidak ada dompet tujuan yang tersedia.'), findsNothing);
    expect(
      find.text('Belum ada kategori untuk jenis dan cakupan ini.'),
      findsOneWidget,
    );
  });
}
