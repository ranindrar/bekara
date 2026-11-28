import 'package:bekara/app/theme.dart';
import 'package:bekara/features/cash_flow/data/cash_flow_service.dart';
import 'package:bekara/features/cash_flow/presentation/cash_flow_page.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_onboarding_page.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

class _FakeCashFlow implements CashFlowService {
  Map<String, Object?>? obligation;
  Object? obligationError;

  @override
  Future<void> saveObligation({
    required String name,
    required String walletId,
    required String categoryId,
    required String scope,
    required String frequency,
    required String estimatedAmount,
    required DateTime nextDueDate,
  }) async {
    if (obligationError != null) throw obligationError!;
    obligation = {
      'name': name,
      'walletId': walletId,
      'categoryId': categoryId,
      'scope': scope,
      'frequency': frequency,
      'estimatedAmount': estimatedAmount,
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _data() => {
  'periods': <Map<String, dynamic>>[],
  'forecast': <String, dynamic>{
    'safeDailyLimit': '95000',
    'availableCash': '1140000',
    'remainingDays': 12,
    'cashBalance': '2000000',
    'lockedFunds': '500000',
    'routineNeeds': '360000',
    'health': 'AMAN',
  },
  'funds': <Map<String, dynamic>>[],
  'obligations': <Map<String, dynamic>>[],
  'wallets': <Map<String, dynamic>>[
    {'id': 'w1', 'name': 'BCA', 'availableBalance': '100000'},
  ],
  'categories': <Map<String, dynamic>>[
    {'id': 'c1', 'name': 'Listrik'},
  ],
  'budgets': <Map<String, dynamic>>[],
  'activeHouseholdPeriod': null,
  'activePersonalPeriod': null,
};

Widget _host(_FakeCashFlow fake) => ProviderScope(
  overrides: [
    cashFlowServiceProvider.overrideWithValue(fake),
    cashFlowDataProvider.overrideWith((ref) async => _data()),
  ],
  child: MaterialApp(
    theme: _theme(),
    home: const Scaffold(
      body: CashFlowPage(
        contextData: HouseholdContext(displayName: 'Suami', householdId: 'h1'),
      ),
    ),
  ),
);

Future<void> _openObligation(WidgetTester t) async {
  await t.tap(find.widgetWithText(FilledButton, 'Tagihan rutin'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('recurring obligation sheet uses choice cards for frequency', (
    t,
  ) async {
    final fake = _FakeCashFlow();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();

    await _openObligation(t);
    expect(find.byType(BottomSheet), findsOneWidget);
    final frequency = find.byWidgetPredicate(
      (w) =>
          w is ChoiceCards<String> &&
          w.options.any((o) => o.label == 'Mingguan') &&
          w.options.any((o) => o.label == 'Bulanan'),
    );
    expect(frequency, findsOneWidget);

    await t.enterText(
      find.widgetWithText(TextField, 'Nama tagihan'),
      'Listrik PLN',
    );
    await t.enterText(find.widgetWithText(TextField, 'Estimasi'), '250000');
    await t.tap(
      find.descendant(of: frequency, matching: find.text('Mingguan')),
    );
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(fake.obligation?['frequency'], 'WEEKLY');
    expect(fake.obligation?['name'], 'Listrik PLN');
    expect(fake.obligation?['estimatedAmount'], '250000');
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('recurring obligation sheet shows validation errors inline', (
    t,
  ) async {
    final fake = _FakeCashFlow();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();

    await _openObligation(t);
    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(fake.obligation, isNull);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Nama tagihan minimal 2 karakter.'), findsOneWidget);
  });

  testWidgets('onboarding offers create or join as choice cards', (t) async {
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: _theme(),
          home: const HouseholdOnboardingPage(),
        ),
      ),
    );
    await t.pumpAndSettle();

    final cards = find.byWidgetPredicate(
      (w) =>
          w is ChoiceCards &&
          w.options.any((o) => o.label == 'Buat household') &&
          w.options.any((o) => o.label == 'Gabung dengan kode'),
    );
    expect(cards, findsOneWidget);
    expect(find.byType(HintBox), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Nama keluarga'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Kode undangan'), findsNothing);

    await t.tap(find.text('Gabung dengan kode'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Kode undangan'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Nama keluarga'), findsNothing);
  });
}
