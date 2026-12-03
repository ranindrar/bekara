import 'package:bekara/app/theme.dart';
import 'package:bekara/features/cash_flow/data/cash_flow_service.dart';
import 'package:bekara/features/cash_flow/presentation/cash_flow_page.dart';
import 'package:bekara/features/finance/presentation/dashboard_tab.dart';
import 'package:bekara/features/finance/presentation/filter_providers.dart';
import 'package:bekara/features/household/data/household_service.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:bekara/features/settings/presentation/period_settings_page.dart';
import 'package:bekara/features/settings/presentation/settings_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/cash_flow/cash_flow_test_data.dart';

class _NoopHousehold implements HouseholdService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopCashFlow implements CashFlowService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _context = HouseholdContext(
  displayName: 'Asqa',
  householdId: 'h1',
  householdName: 'Keluarga',
  role: 'OWNER',
  reportingStartDay: 25,
);

Widget _wrap(BekaraPalette palette, double scale, Widget home) => MaterialApp(
  theme: buildAppTheme(palette),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: home,
);

Widget _home(BekaraPalette p, double scale) => _wrap(
  p,
  scale,
  Scaffold(
    body: DashboardTab(
      displayName: 'Suami',
      householdName: 'Rumah Demo',
      currentUserId: 'me',
      dashboard: const {
        'totalBalance': '28080000.00',
        'monthlyIncome': '5000000.00',
        'monthlyExpense': '670000.00',
      },
      wallets: const [
        {
          'id': 'w1',
          'name': 'BCA',
          'walletType': 'BANK_ACCOUNT',
          'balance': '4530000.00',
          'isShared': true,
          'ownerId': 'me',
          'partnerVisible': true,
        },
        {
          'id': 'w2',
          'name': 'Tunai',
          'walletType': 'CASH',
          'balance': '500000',
          'isShared': false,
          'ownerId': 'me',
          'partnerVisible': false,
        },
      ],
      onRecord: () {},
      onTransfer: () {},
      onBills: () {},
      onAddWallet: () {},
    ),
  ),
);

Widget _settings(BekaraPalette p, double scale) => _wrap(
  p,
  scale,
  Scaffold(
    body: SettingsTab(
      profile: const ProfileSummary(
        name: 'Rani Putri',
        email: 'rani@contoh.test',
        householdLabel: 'Keluarga · Pemilik',
      ),
      onProfile: () {},
      onWallets: () {},
      onCategory: () {},
      onPeriod: () {},
      onTheme: () {},
      onSecurity: () {},
      onNotifications: () {},
      onBackup: () {},
      onAbout: () {},
      onLogout: () {},
      onInvitePartner: () {},
    ),
  ),
);

Widget _periodPage(BekaraPalette p, double scale) => ProviderScope(
  overrides: [
    householdServiceProvider.overrideWithValue(_NoopHousehold()),
    cashFlowServiceProvider.overrideWithValue(_NoopCashFlow()),
    householdContextProvider.overrideWith((ref) async => _context),
    personalStartDayProvider.overrideWith((ref) async => null),
    cashFlowOnlineProvider.overrideWith((ref) => Stream.value(true)),
    filterClockProvider.overrideWithValue(() => DateTime(2026, 12, 3)),
  ],
  child: _wrap(p, scale, const PeriodSettingsPage()),
);

void main() {
  final themes = [...BekaraThemeId.values.map(paletteFor), malamHangat];
  final pages = <String, Widget Function(BekaraPalette, double)>{
    'Beranda': _home,
    'Pengaturan': _settings,
    'Cash Flow': (p, s) =>
        cashFlowHost(FakeCashFlow(), palette: p, textScale: s),
    'Periode & tanggal gajian': _periodPage,
  };

  for (final MapEntry(key: name, value: build) in pages.entries) {
    for (var i = 0; i < themes.length; i++) {
      for (final width in [360.0, 411.0]) {
        for (final scale in [1.0, 1.3]) {
          testWidgets('$name tema #$i lebar ${width.toInt()} skala $scale', (
            t,
          ) async {
            t.view.physicalSize = Size(width, 800);
            t.view.devicePixelRatio = 1;
            addTearDown(t.view.reset);
            await t.pumpWidget(build(themes[i], scale));
            await t.pumpAndSettle();
            expect(t.takeException(), isNull);
            final list = find.byType(Scrollable);
            if (list.evaluate().isNotEmpty) {
              await t.drag(list.first, const Offset(0, -900));
              await t.pumpAndSettle();
              expect(t.takeException(), isNull);
            }
          });
        }
      }
    }
  }

  group('aksesibilitas kontrol baru', () {
    for (final entry in {
      'Beranda': _home,
      'Pengaturan': _settings,
      'Periode & tanggal gajian': _periodPage,
    }.entries) {
      testWidgets('${entry.key}: target sentuh >= 44 dan berlabel', (t) async {
        t.view.physicalSize = const Size(411, 1400);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final handle = t.ensureSemantics();
        await t.pumpWidget(entry.value(paletteFor(BekaraThemeId.jingga), 1.0));
        await t.pumpAndSettle();
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
        handle.dispose();
      });
    }
  });
}
