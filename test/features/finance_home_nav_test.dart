import 'package:bekara/app/theme.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/features/cash_flow/presentation/cash_flow_page.dart';
import 'package:bekara/features/finance/presentation/categories_page.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:bekara/features/notifications/application/notification_providers.dart';
import 'package:bekara/features/notifications/domain/notification_schedule.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'finance/local_finance_fixture.dart';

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

Future<void> _pumpHome(
  WidgetTester t, {
  String? role,
  List<Map<String, dynamic>> wallets = const [],
  SyncStatus? status,
  NotificationTarget? tap,
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  await seedLocal(db, wallets: wallets);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...localFinanceOverrides(db, status: status),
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
        cashFlowDataProvider.overrideWith((ref) async => _cashFlowData()),
        pendingNotificationTapProvider.overrideWith(() => PresetTap(tap)),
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
    ),
  );
  await t.pumpAndSettle();
}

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

  localTestWidgets('five tabs in order', (t) async {
    await _pumpHome(t);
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

  localTestWidgets('Catat FAB only on Beranda and Transaksi', (t) async {
    await _pumpHome(t);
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

  localTestWidgets('cash flow tab shows one app bar with Laporan', (t) async {
    await _pumpHome(t);
    await _openTab(t, 'Cash Flow');

    expect(find.byType(AppBar), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Cash Flow'), findsOneWidget);
    expect(find.text('Backup/CSV'), findsNothing);

    await t.tap(find.text('Laporan'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Laporan'), findsOneWidget);
  });

  localTestWidgets('pending changes show in the sync status, not a banner', (
    t,
  ) async {
    await _pumpHome(
      t,
      status: SyncStatus(
        phase: SyncPhase.offline,
        lastSuccessAt: DateTime.now().subtract(const Duration(minutes: 5)),
        pendingCount: 2,
      ),
    );
    expect(find.text('2 perubahan menunggu sinkronisasi'), findsNothing);
    expect(
      find.text('Offline · diperbarui 5 menit lalu · 2 belum terkirim'),
      findsOneWidget,
    );
  });

  localTestWidgets('Tagihan quick action switches to Cash Flow tab', (t) async {
    await _pumpHome(t);
    // The Beranda is taller: scroll the tile above the navigation bar.
    await t.ensureVisible(find.text('Tagihan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tagihan'));
    await t.pumpAndSettle();
    expect(_selectedTab(t), 2);
    expect(find.text('Belum ada tagihan rutin.'), findsOneWidget);
  });

  localTestWidgets('Pengaturan lists entries in order', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await _pumpHome(t, role: 'OWNER');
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

  localTestWidgets('opens profile page from Pengaturan', (t) async {
    await _pumpHome(t, role: 'MEMBER');
    await _openTab(t, 'Pengaturan');
    expect(find.text('Keluarga · Anggota'), findsOneWidget);

    await t.tap(find.text('Rani'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Profil'), findsOneWidget);
  });

  for (final (role, visible) in [('OWNER', true), ('MEMBER', false)]) {
    localTestWidgets(
      '$role ${visible ? 'sees' : 'does not see'} invite entry',
      (t) async {
        await _pumpHome(t, role: role);
        await _openTab(t, 'Pengaturan');
        expect(
          find.text('Undang pasangan'),
          visible ? findsOneWidget : findsNothing,
        );
      },
    );
  }

  localTestWidgets('Pengaturan → Dompet opens wallets page with add button', (
    t,
  ) async {
    await _pumpHome(t, wallets: [_wallet]);
    await _openTab(t, 'Pengaturan');
    await t.tap(find.text('Dompet'));
    await t.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Dompet'), findsOneWidget);
    expect(find.text('BCA Rani'), findsOneWidget);
    expect(find.byTooltip('Sembunyikan dari pasangan'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);

    await t.tap(find.byTooltip('Tambah dompet'));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Saldo awal'), findsOneWidget);
  });

  localTestWidgets('Pengaturan → Kategori opens categories page', (t) async {
    await _pumpHome(t);
    await _openTab(t, 'Pengaturan');
    await t.tap(find.text('Kategori'));
    await t.pumpAndSettle();

    expect(find.byType(CategoriesPage), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Kategori'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    // No server in this test: the list cannot load.
    expect(find.text('Daftar kategori butuh internet.'), findsOneWidget);
  });

  localTestWidgets('long-press wallet opens reconcile sheet', (t) async {
    await _pumpHome(t, wallets: [_wallet]);
    await _openTab(t, 'Pengaturan');
    await t.tap(find.text('Dompet'));
    await t.pumpAndSettle();

    await t.longPress(find.text('BCA Rani'));
    await t.pumpAndSettle();
    expect(find.text('Rekonsiliasi BCA Rani'), findsOneWidget);
  });

  group('ketuk notifikasi', () {
    localTestWidgets('tagihan kredit membuka tab Kredit', (t) async {
      await _pumpHome(t, tap: NotificationTarget.credit);
      expect(_selectedTab(t), 3);
      expect(find.widgetWithText(AppBar, 'Kredit'), findsOneWidget);
    });

    localTestWidgets('tagihan rutin membuka tab Cash Flow', (t) async {
      await _pumpHome(t, tap: NotificationTarget.cashFlow);
      expect(_selectedTab(t), 2);
    });

    localTestWidgets('pengingat harian membuka form Catat', (t) async {
      await _pumpHome(
        t,
        tap: NotificationTarget.record,
        wallets: [testWallet('w1', 'BCA Rani')],
      );
      expect(_selectedTab(t), 0);
      expect(find.text('Catat transaksi'), findsOneWidget);
    });

    localTestWidgets('ketukan saat app terbuka menutup halaman di atasnya', (
      t,
    ) async {
      await _pumpHome(t);
      await _openTab(t, 'Pengaturan');
      await t.tap(find.text('Notifikasi'));
      await t.pumpAndSettle();
      expect(find.text('Pengingat catat harian'), findsOneWidget);

      final container = ProviderScope.containerOf(
        t.element(find.byType(FinanceHomePage, skipOffstage: false)),
      );
      (container.read(pendingNotificationTapProvider.notifier) as PresetTap)
          .emit(NotificationTarget.credit);
      await t.pumpAndSettle();
      expect(find.text('Pengingat catat harian'), findsNothing);
      expect(_selectedTab(t), 3);
      expect(container.read(pendingNotificationTapProvider), isNull);
    });
  });
}

class PresetTap extends PendingNotificationTap {
  PresetTap(this.initial);

  final NotificationTarget? initial;

  @override
  NotificationTarget? build() => initial;

  void emit(NotificationTarget target) => state = target;
}
