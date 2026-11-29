import 'package:bekara/app/theme.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/more/presentation/more_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

void main() {
  testWidgets('MoreTab lists entries in order and fires callbacks', (t) async {
    final calls = <String>[];
    await t.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Scaffold(
          body: MoreTab(
            onCashFlow: () => calls.add('cashflow'),
            onReport: () => calls.add('report'),
            onCategory: () => calls.add('category'),
            onTheme: () => calls.add('theme'),
            onSecurity: () => calls.add('security'),
            onAbout: () => calls.add('about'),
            onLogout: () => calls.add('logout'),
          ),
        ),
      ),
    );

    final order = [
      'Cash Flow',
      'Laporan',
      'Kategori',
      'Tema tampilan',
      'Keamanan',
      'Tentang & pembaruan',
      'Keluar',
    ];
    final ys = [for (final s in order) t.getTopLeft(find.text(s)).dy];
    expect([...ys]..sort(), ys);

    await t.tap(find.text('Tema tampilan'));
    await t.tap(find.text('Keamanan'));
    await t.tap(find.text('Tentang & pembaruan'));
    await t.tap(find.text('Cash Flow'));
    await t.tap(find.text('Keluar'));
    expect(calls, ['theme', 'security', 'about', 'cashflow', 'logout']);
  });

  testWidgets('pending sync banner opens cash flow page', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(null),
          financeDataProvider.overrideWith(
            (ref) async => {
              'dashboard': <String, dynamic>{
                'totalBalance': 0,
                'monthlyIncome': 0,
                'monthlyExpense': 0,
              },
              'wallets': <Map<String, dynamic>>[],
              'transactions': <Map<String, dynamic>>[],
              'report': <Map<String, dynamic>>[],
              'pendingCount': 2,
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
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('2 perubahan menunggu sinkronisasi'), findsOneWidget);

    await t.tap(find.text('2 perubahan menunggu sinkronisasi'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Cash Flow'), findsOneWidget);
  });
}
