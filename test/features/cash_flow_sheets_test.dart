import 'dart:async';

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
  Completer<void>? confirmGate;
  int confirmCalls = 0;
  int resolveCalls = 0;

  @override
  Future<void> confirmObligation({
    required String occurrenceId,
    required String actualAmount,
    required DateTime transactionDate,
    required String clientReferenceId,
  }) async {
    confirmCalls++;
    await confirmGate?.future;
  }

  @override
  Future<void> resolveObligation({
    required String occurrenceId,
    required String action,
    DateTime? rescheduledDate,
  }) async {
    resolveCalls++;
  }

  @override
  Future<void> saveObligation({
    required String name,
    required String walletId,
    required String scope,
    required String frequency,
    required String estimatedAmount,
    required DateTime nextDueDate,
    String kind = 'EXPENSE',
    String? categoryId,
    String? destinationWalletId,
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

Map<String, dynamic> _data({
  List<Map<String, dynamic>> obligations = const [],
  List<Map<String, dynamic>> funds = const [],
  List<Map<String, dynamic>> periods = const [],
}) => {
  'periods': [...periods],
  'forecast': <String, dynamic>{
    'safeDailyLimit': '95000',
    'availableCash': '1140000',
    'remainingDays': 12,
    'cashBalance': '2000000',
    'lockedFunds': '500000',
    'routineNeeds': '360000',
    'health': 'AMAN',
  },
  'funds': funds,
  'obligations': obligations,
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

Widget _host(
  _FakeCashFlow fake, {
  List<Map<String, dynamic>> obligations = const [],
}) => ProviderScope(
  overrides: [
    cashFlowServiceProvider.overrideWithValue(fake),
    cashFlowDataProvider.overrideWith(
      (ref) async => _data(obligations: obligations),
    ),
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

class _SectionHost extends StatefulWidget {
  const _SectionHost();
  @override
  State<_SectionHost> createState() => _SectionHostState();
}

class _SectionHostState extends State<_SectionHost> {
  int request = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        IconButton(
          tooltip: 'Lompat',
          onPressed: () => setState(() => request++),
          icon: const Icon(Icons.event_repeat),
        ),
      ],
    ),
    body: CashFlowPage(
      contextData: const HouseholdContext(
        displayName: 'Suami',
        householdId: 'h1',
      ),
      initialSection: request == 0
          ? CashFlowSection.top
          : CashFlowSection.recurring,
      sectionRequest: request,
    ),
  );
}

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

  testWidgets('occurrence secondary actions are disabled while paying', (
    t,
  ) async {
    final fake = _FakeCashFlow()..confirmGate = Completer<void>();
    await t.pumpWidget(
      _host(
        fake,
        obligations: [
          {
            'name': 'Listrik PLN',
            'occurrenceId': 'o1',
            'dueDate': '2026-12-05',
            'frequency': 'MONTHLY',
            'status': 'PENDING',
            'estimatedAmount': '250000',
            'actualAmount': null,
          },
        ],
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Listrik PLN'));
    await t.tap(find.text('Listrik PLN'));
    await t.pumpAndSettle();

    await t.tap(find.text('Sudah dibayar'));
    await t.pump();
    await t.tap(find.text('Lewati'), warnIfMissed: false);
    await t.pump();
    expect(fake.resolveCalls, 0);
    expect(find.byType(BottomSheet), findsOneWidget);

    fake.confirmGate!.complete();
    await t.pumpAndSettle();
    expect(fake.confirmCalls, 1);
    expect(fake.resolveCalls, 0);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('skipping an occurrence says so', (t) async {
    final fake = _FakeCashFlow();
    await t.pumpWidget(
      _host(
        fake,
        obligations: [
          {
            'name': 'Listrik PLN',
            'occurrenceId': 'o1',
            'dueDate': '2026-12-05',
            'frequency': 'MONTHLY',
            'status': 'PENDING',
            'estimatedAmount': '250000',
            'actualAmount': null,
          },
        ],
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Listrik PLN'));
    expect(find.text('2026-12-05 · Bulanan · Menunggu'), findsOneWidget);
    await t.tap(find.text('Listrik PLN'));
    await t.pumpAndSettle();
    await t.tap(find.text('Lewati'));
    await t.pumpAndSettle();
    expect(fake.resolveCalls, 1);
    expect(find.text('Tagihan dilewati.'), findsOneWidget);
  });

  testWidgets('cash flow shows Laporan action and no Backup/CSV', (t) async {
    var reports = 0;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          cashFlowServiceProvider.overrideWithValue(_FakeCashFlow()),
          cashFlowDataProvider.overrideWith((ref) async => _data()),
        ],
        child: MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: CashFlowPage(
              contextData: const HouseholdContext(
                displayName: 'Suami',
                householdId: 'h1',
              ),
              onReport: () => reports++,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Backup/CSV'), findsNothing);
    final laporan = t.getTopLeft(find.text('Laporan'));
    final rutin = t.getTopLeft(
      find.widgetWithText(FilledButton, 'Tagihan rutin'),
    );
    expect(laporan.dy > rutin.dy || laporan.dx > rutin.dx, isTrue);
    await t.tap(find.text('Laporan'));
    expect(reports, 1);
  });

  testWidgets('cash flow has no Sinkronkan or lock menu', (t) async {
    final today = DateTime.now();
    String day(DateTime d) => d.toIso8601String().substring(0, 10);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          cashFlowServiceProvider.overrideWithValue(_FakeCashFlow()),
          cashFlowDataProvider.overrideWith(
            (ref) async => _data(
              periods: [
                {
                  'id': 'p1',
                  'type': 'HOUSEHOLD',
                  'status': 'OPEN',
                  'startDate': day(today.subtract(const Duration(days: 3))),
                  'endDate': day(today.add(const Duration(days: 20))),
                  'autoLockOn': day(today.add(const Duration(days: 30))),
                },
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: _theme(),
          home: const Scaffold(
            body: CashFlowPage(
              contextData: HouseholdContext(
                displayName: 'Suami',
                householdId: 'h1',
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Sinkronkan'), findsNothing);
    expect(find.textContaining('Sinkron otomatis'), findsOneWidget);
    expect(find.textContaining('Auto-lock'), findsNothing);
    // Periods no longer close, so their old menu (review, lock, and the
    // "after closing" correction report) is gone entirely.
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    expect(find.text('Lihat laporan koreksi'), findsNothing);
  });

  testWidgets('section request scrolls to recurring', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          cashFlowServiceProvider.overrideWithValue(_FakeCashFlow()),
          cashFlowDataProvider.overrideWith(
            (ref) async => _data(
              funds: [
                for (var i = 0; i < 30; i++)
                  {'label': 'Dana $i', 'wallet': 'BCA', 'amount': '1000'},
              ],
            ),
          ),
        ],
        child: MaterialApp(theme: _theme(), home: const _SectionHost()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Belum ada tagihan rutin.'), findsNothing);

    await t.tap(find.byTooltip('Lompat'));
    await t.pumpAndSettle();
    expect(find.text('Belum ada tagihan rutin.'), findsOneWidget);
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
          w.options.any((o) => o.label == 'Buat rumah tangga') &&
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
