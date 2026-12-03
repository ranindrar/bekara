import 'package:bekara/app/theme.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/cash_flow/data/cash_flow_service.dart';
import 'package:bekara/features/cash_flow/presentation/cash_flow_page.dart';
import 'package:bekara/features/finance/presentation/filter_providers.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FakeUser extends CurrentUserIdNotifier {
  @override
  String? build() => 'u1';
}

class FakeCashFlow implements CashFlowService {
  final budgetCalls = <String>[];

  @override
  Future<List<Map<String, dynamic>>> budgets(String periodId) async {
    budgetCalls.add(periodId);
    return [
      {
        'id': 'bp',
        'periodId': periodId,
        'category': 'Transport',
        'scope': 'HOUSEHOLD',
        'amount': '500000',
        'spent': '200000',
        'remaining': '300000',
        'percentage': 40,
        'status': 'SAFE',
      },
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Fixed "today" used by the Cash Flow tests.
final testToday = DateTime(2026, 12, 3);

Map<String, dynamic> period(
  String id,
  String type,
  String start,
  String end, {
  required num income,
  required num expense,
}) => {
  'id': id,
  'type': type,
  'status': 'OPEN',
  'startDate': start,
  'endDate': end,
  'summary': {'income': income, 'expense': expense, 'transactionCount': 3},
};

Map<String, dynamic> cashFlowTestData() {
  final current = period(
    'p1',
    'HOUSEHOLD',
    '2026-11-25',
    '2026-12-24',
    income: 5000000,
    expense: 2000000,
  );
  final personal = period(
    'q1',
    'PERSONAL',
    '2026-12-01',
    '2026-12-31',
    income: 1000000,
    expense: 700000,
  );
  return {
    'periods': [
      current,
      period(
        'p0',
        'HOUSEHOLD',
        '2026-10-25',
        '2026-11-24',
        income: 4000000,
        expense: 3000000,
      ),
      period(
        'p2',
        'HOUSEHOLD',
        '2026-12-25',
        '2027-01-24',
        income: 0,
        expense: 0,
      ),
      personal,
    ],
    'forecast': <String, dynamic>{
      'safeDailyLimit': '95000',
      'availableCash': '1140000',
      'remainingDays': 22,
      'cashBalance': '2000000',
      'lockedFunds': '500000',
      'routineNeeds': '360000',
      'health': 'SAFE',
    },
    'funds': <Map<String, dynamic>>[],
    'obligations': <Map<String, dynamic>>[],
    'wallets': <Map<String, dynamic>>[],
    'categories': <Map<String, dynamic>>[],
    'budgets': <Map<String, dynamic>>[
      {
        'id': 'b1',
        'periodId': 'p1',
        'category': 'Makan',
        'scope': 'HOUSEHOLD',
        'amount': '1000000',
        'spent': '620000',
        'remaining': '380000',
        'percentage': 62,
        'status': 'SAFE',
      },
      {
        'id': 'b2',
        'periodId': 'p1',
        'category': 'Hiburan',
        'scope': 'HOUSEHOLD',
        'amount': '200000',
        'spent': '250000',
        'remaining': '0',
        'percentage': 125,
        'status': 'EXCEEDED',
      },
    ],
    'activeHouseholdPeriod': current,
    'activePersonalPeriod': personal,
  };
}

Widget cashFlowHost(
  FakeCashFlow fake, {
  BekaraPalette? palette,
  double textScale = 1.0,
  Map<String, dynamic>? data,
  ProviderContainer? container,
}) {
  final overrides = [
    currentUserIdProvider.overrideWith(FakeUser.new),
    cashFlowServiceProvider.overrideWithValue(fake),
    cashFlowDataProvider.overrideWith(
      (ref) async => data ?? cashFlowTestData(),
    ),
    filterClockProvider.overrideWithValue(() => testToday),
    cashFlowOnlineProvider.overrideWith((ref) => Stream.value(true)),
    personalStartDayProvider.overrideWith((ref) async => null),
    householdContextProvider.overrideWith(
      (ref) async => const HouseholdContext(
        displayName: 'Suami',
        householdId: 'h1',
        reportingStartDay: 25,
      ),
    ),
  ];
  final app = MaterialApp(
    theme: buildAppTheme(palette ?? paletteFor(BekaraThemeId.jingga)),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: const Scaffold(
      body: CashFlowPage(
        contextData: HouseholdContext(displayName: 'Suami', householdId: 'h1'),
      ),
    ),
  );
  return container == null
      ? ProviderScope(overrides: overrides, child: app)
      : UncontrolledProviderScope(container: container, child: app);
}
