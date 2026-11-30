import 'package:bekara/app/theme.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/cash_flow/presentation/cash_flow_page.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

Map<String, dynamic> _cashFlowData() => {
  'periods': <Map<String, dynamic>>[],
  'forecast': <String, dynamic>{
    'safeDailyLimit': '95000',
    'availableCash': '1140000',
    'remainingDays': 12,
    'cashBalance': '2000000',
    'lockedFunds': '0',
    'routineNeeds': '0',
    'health': 'AMAN',
  },
  'funds': <Map<String, dynamic>>[],
  'obligations': <Map<String, dynamic>>[],
  'wallets': <Map<String, dynamic>>[],
  'categories': <Map<String, dynamic>>[],
  'budgets': <Map<String, dynamic>>[],
  'activeHouseholdPeriod': null,
  'activePersonalPeriod': null,
};

Widget _financeHome({
  String? role,
  int pendingCount = 2,
  List<Map<String, dynamic>> wallets = const [],
}) => ProviderScope(
  overrides: [
    supabaseClientProvider.overrideWithValue(null),
    householdContextProvider.overrideWith(
      (ref) async => HouseholdContext(
        displayName: 'Rani',
        householdId: 'h1',
        householdName: 'Keluarga',
        role: role,
        reportingStartDay: 25,
      ),
    ),
    financeDataProvider.overrideWith(
      (ref) async => {
        'dashboard': <String, dynamic>{
          'totalBalance': 0,
          'monthlyIncome': 0,
          'monthlyExpense': 0,
        },
        'wallets': wallets,
        'transactions': <Map<String, dynamic>>[],
        'report': <Map<String, dynamic>>[],
        'pendingCount': pendingCount,
      },
    ),
    cashFlowDataProvider.overrideWith((ref) async => _cashFlowData()),
  ],
  child: MaterialApp(
    theme: _theme(),
    home: FinanceHomePage(
      contextData: HouseholdContext(
        displayName: 'Rani',
        householdId: 'h1',
        householdName: 'Keluarga',
        role: role,
      ),
    ),
  ),
);

Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> _openTab(WidgetTester t, String label) async {
  await t.tap(_tab(label));
  await t.pumpAndSettle();
}

int _selectedTab(WidgetTester t) =>
    t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

const _wallet = <String, dynamic>{
  'id': 'w1',
  'name': 'BCA Rani',
  'walletType': 'BANK_ACCOUNT',
  'ownerId': null,
  'isShared': false,
  'partnerVisible': true,
  'balance': '100000',
  'version': 1,
};

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('five tabs in order', (t) async {
    await t.pumpWidget(_financeHome(pendingCount: 0));
    await t.pumpAndSettle();
    final labels = t
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((d) => d.label)
        .toList();
    expect(labels, [
      'Beranda',
      'Transaksi',
      'Cash Flow',
      'Kredit',
      'Pengaturan',
    ]);
  });

  testWidgets('Catat FAB only on Beranda and Transaksi', (t) async {
    await t.pumpWidget(_financeHome(pendingCount: 0));
    await t.pumpAndSettle();
    final fab = find.widgetWithText(FloatingActionButton, 'Catat');
    for (final (tab, shown) in [
      ('Beranda', true),
      ('Transaksi', true),
      ('Cash Flow', false),
      ('Kredit', false),
      ('Pengaturan', false),
    ]) {
      await _openTab(t, tab);
      expect(fab, shown ? findsOneWidget : findsNothing, reason: tab);
      if (!shown) {
        expect(find.byType(FloatingActionButton), findsNothing, reason: tab);
      }
    }
  });

  testWidgets('cash flow tab shows one app bar with Laporan', (t) async {
    await t.pumpWidget(_financeHome(pendingCount: 0));
    await t.pumpAndSettle();
    await _openTab(t, 'Cash Flow');

    expect(find.byType(AppBar), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Cash Flow'), findsOneWidget);
    expect(find.text('Backup/CSV'), findsNothing);

    await t.tap(find.text('Laporan'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Laporan'), findsOneWidget);
  });

  testWidgets('pending sync banner switches to Cash Flow tab', (t) async {
    await t.pumpWidget(_financeHome());
    await t.pumpAndSettle();
    expect(find.text('2 perubahan menunggu sinkronisasi'), findsOneWidget);

    await t.tap(find.text('2 perubahan menunggu sinkronisasi'));
    await t.pumpAndSettle();
    expect(_selectedTab(t), 2);
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Cash Flow'), findsOneWidget);
  });

  testWidgets('Tagihan quick action switches to Cash Flow tab', (t) async {
    await t.pumpWidget(_financeHome(pendingCount: 0));
    await t.pumpAndSettle();
    await t.tap(find.text('Tagihan'));
    await t.pumpAndSettle();
    expect(_selectedTab(t), 2);
    expect(find.text('Belum ada tagihan rutin.'), findsOneWidget);
  });

  testWidgets('Pengaturan lists entries in order', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(_financeHome(role: 'OWNER', pendingCount: 0));
    await t.pumpAndSettle();
    await _openTab(t, 'Pengaturan');
    expect(find.widgetWithText(AppBar, 'Pengaturan'), findsOneWidget);

    const order = [
      'Rani',
      'Dompet',
      'Kategori',
      'Undang pasangan',
      'Tema tampilan',
      'Keamanan',
      'Backup/CSV',
      'Tentang & pembaruan',
      'Keluar',
    ];
    final ys = [for (final s in order) t.getTopLeft(find.text(s)).dy];
    expect([...ys]..sort(), ys);
  });

  testWidgets('opens profile page from Pengaturan', (t) async {
    await t.pumpWidget(_financeHome(role: 'MEMBER', pendingCount: 0));
    await t.pumpAndSettle();
    await _openTab(t, 'Pengaturan');
    expect(find.text('Keluarga · Anggota'), findsOneWidget);

    await t.tap(find.text('Rani'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Profil'), findsOneWidget);
  });

  for (final (role, visible) in [('OWNER', true), ('MEMBER', false)]) {
    testWidgets('$role ${visible ? 'sees' : 'does not see'} invite entry', (
      t,
    ) async {
      await t.pumpWidget(_financeHome(role: role, pendingCount: 0));
      await t.pumpAndSettle();
      await _openTab(t, 'Pengaturan');
      expect(
        find.text('Undang pasangan'),
        visible ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('Pengaturan → Dompet opens wallets page with add button', (
    t,
  ) async {
    await t.pumpWidget(_financeHome(pendingCount: 0, wallets: [_wallet]));
    await t.pumpAndSettle();
    await _openTab(t, 'Pengaturan');
    await t.tap(find.text('Dompet'));
    await t.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Dompet'), findsOneWidget);
    expect(find.text('BCA Rani'), findsOneWidget);
    expect(find.byTooltip('Sembunyikan dari pasangan'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    await t.tap(find.byTooltip('Tambah dompet'));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Saldo awal'), findsOneWidget);
  });

  testWidgets('long-press wallet opens reconcile sheet', (t) async {
    await t.pumpWidget(_financeHome(pendingCount: 0, wallets: [_wallet]));
    await t.pumpAndSettle();
    await _openTab(t, 'Pengaturan');
    await t.tap(find.text('Dompet'));
    await t.pumpAndSettle();

    await t.longPress(find.text('BCA Rani'));
    await t.pumpAndSettle();
    expect(find.text('Rekonsiliasi BCA Rani'), findsOneWidget);
  });
}
