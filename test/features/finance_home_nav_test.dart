import 'package:bekara/app/theme.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

Widget _financeHome({String? role, int pendingCount = 2}) => ProviderScope(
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
        'wallets': <Map<String, dynamic>>[],
        'transactions': <Map<String, dynamic>>[],
        'report': <Map<String, dynamic>>[],
        'pendingCount': pendingCount,
      },
    ),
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

Future<void> _openTab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('finance home opens profile page from Lainnya', (t) async {
    await t.pumpWidget(_financeHome(role: 'MEMBER', pendingCount: 0));
    await t.pumpAndSettle();
    await _openTab(t, 'Lainnya');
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
      await _openTab(t, 'Lainnya');
      expect(
        find.text('Undang pasangan'),
        visible ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('pending sync banner opens cash flow page', (t) async {
    await t.pumpWidget(_financeHome());
    await t.pumpAndSettle();
    expect(find.text('2 perubahan menunggu sinkronisasi'), findsOneWidget);

    await t.tap(find.text('2 perubahan menunggu sinkronisasi'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Cash Flow'), findsOneWidget);
  });
}
