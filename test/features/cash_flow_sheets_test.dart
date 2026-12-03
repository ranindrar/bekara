import 'dart:async';

import 'package:bekara/app/theme.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/cash_flow/data/cash_flow_service.dart';
import 'package:bekara/core/sync/sync_providers.dart';
import 'package:bekara/features/cash_flow/domain/obligation_batch.dart';
import 'package:bekara/features/cash_flow/presentation/cash_flow_page.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_onboarding_page.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _FakeUser extends CurrentUserIdNotifier {
  @override
  String? build() => 'u1';
}

final _wallets = <Map<String, dynamic>>[
  {'id': 'w1', 'name': 'BCA', 'active': true, 'ownerId': 'u1'},
  {'id': 'w2', 'name': 'Dana', 'active': true, 'ownerId': 'u1'},
  {'id': 'w3', 'name': 'Dompet Istri', 'active': true, 'ownerId': 'u2'},
];

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

class _FakeCashFlow implements CashFlowService {
  Map<String, Object?>? obligation;
  Object? obligationError;
  Completer<void>? confirmGate;
  int confirmCalls = 0;
  int resolveCalls = 0;
  final confirms = <Map<String, Object?>>[];
  final failIds = <String>{};
  Object? failError;

  /// When non-null, successful confirmations remove the row (server reload).
  List<Map<String, dynamic>>? liveRows;

  @override
  Future<void> confirmObligation({
    required String occurrenceId,
    required String actualAmount,
    required DateTime transactionDate,
    required String clientReferenceId,
  }) async {
    confirmCalls++;
    confirms.add({
      'id': occurrenceId,
      'amount': actualAmount,
      'date': transactionDate,
      'ref': clientReferenceId,
    });
    await confirmGate?.future;
    if (failError != null) throw failError!;
    if (failIds.contains(occurrenceId)) throw Exception('FORBIDDEN');
    liveRows?.removeWhere((o) => o['occurrenceId'] == occurrenceId);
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
      'kind': kind,
      'destinationWalletId': destinationWalletId,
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
  List<Map<String, dynamic>>? wallets,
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
  'wallets':
      wallets ??
      <Map<String, dynamic>>[
        {
          'id': 'w1',
          'name': 'BCA',
          'ownerId': 'u1',
          'availableBalance': '100000',
        },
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
  List<Map<String, dynamic>>? wallets,
}) => ProviderScope(
  overrides: [
    currentUserIdProvider.overrideWith(_FakeUser.new),
    cashFlowServiceProvider.overrideWithValue(fake),
    cashFlowDataProvider.overrideWith(
      (ref) async => _data(obligations: obligations, wallets: wallets),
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

Map<String, dynamic> _due(
  String id,
  String name,
  String amount, {
  String kind = 'EXPENSE',
  String? destination,
  String walletId = 'w1',
}) => {
  'name': name,
  'occurrenceId': id,
  'dueDate': '2020-01-05',
  'frequency': 'MONTHLY',
  'status': 'PENDING',
  'walletId': walletId,
  'kind': kind,
  'destinationWallet': destination,
  'estimatedAmount': amount,
  'actualAmount': null,
};

Widget _liveHost(
  _FakeCashFlow fake, {
  bool online = true,
  List<Map<String, dynamic>>? wallets,
}) => ProviderScope(
  overrides: [
    currentUserIdProvider.overrideWith(_FakeUser.new),
    cashFlowServiceProvider.overrideWithValue(fake),
    connectivityChangesProvider.overrideWithValue(Stream.value(online)),
    cashFlowDataProvider.overrideWith((ref) async {
      ref.watch(cashFlowRefreshProvider);
      return _data(obligations: [...?fake.liveRows], wallets: wallets);
    }),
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

_FakeCashFlow _threeDue() => _FakeCashFlow()
  ..liveRows = [
    _due('o1', 'Listrik', '250000.00'),
    _due('o2', 'Sekolah', '3000000.00'),
    _due('o3', 'Tabungan', '850000.00', kind: 'TRANSFER', destination: 'Dana'),
  ];

String _payLabel(int n, num total) => 'Bayar $n pos · ${formatRupiah(total)}';

Future<void> _openPayAll(WidgetTester t, String label) async {
  await t.ensureVisible(find.text(label));
  await t.pumpAndSettle();
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}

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
  await t.tap(find.text('Tagihan'));
  await t.pumpAndSettle();
}

Future<void> _chooseTransfer(WidgetTester t) async {
  await t.tap(find.text('Transfer'));
  await t.pumpAndSettle();
}

Future<void> _save(WidgetTester t) async {
  await t.ensureVisible(find.text('Simpan'));
  await t.pumpAndSettle();
  await t.tap(find.text('Simpan'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('obligation sheet defaults to Pengeluaran and shows category', (
    t,
  ) async {
    await t.pumpWidget(_host(_FakeCashFlow(), wallets: _wallets));
    await t.pumpAndSettle();
    await _openObligation(t);

    expect(
      find.byWidgetPredicate(
        (w) =>
            w is ChoiceCards<String> &&
            w.value == 'EXPENSE' &&
            w.options.any((o) => o.label == 'Pengeluaran') &&
            w.options.any((o) => o.label == 'Transfer'),
      ),
      findsOneWidget,
    );
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('UNTUK'), findsOneWidget);
    expect(find.text('Ke dompet'), findsNothing);
  });

  testWidgets(
    'choosing Transfer hides category and untuk-scope, shows Dompet tujuan and saves kind TRANSFER with destinationWalletId, categoryId null',
    (t) async {
      final fake = _FakeCashFlow();
      await t.pumpWidget(_host(fake, wallets: _wallets));
      await t.pumpAndSettle();
      await _openObligation(t);
      await _chooseTransfer(t);

      expect(find.text('Kategori'), findsNothing);
      expect(find.text('UNTUK'), findsNothing);
      expect(find.text('Dari dompet'), findsOneWidget);
      expect(find.text('Ke dompet'), findsOneWidget);
      expect(
        find.text('Pengingat transfer; transfer tercatat saat dibayar.'),
        findsOneWidget,
      );

      await t.enterText(
        find.widgetWithText(TextField, 'Nama tagihan'),
        'Tabungan',
      );
      await t.enterText(find.widgetWithText(TextField, 'Estimasi'), '500000');
      await _save(t);

      expect(fake.obligation?['kind'], 'TRANSFER');
      expect(fake.obligation?['walletId'], 'w1');
      expect(fake.obligation?['destinationWalletId'], 'w2');
      expect(fake.obligation?['categoryId'], isNull);
      expect(fake.obligation?['scope'], 'HOUSEHOLD');
    },
  );

  testWidgets('Transfer sheet lists partner wallets under Dompet pasangan', (
    t,
  ) async {
    await t.pumpWidget(_host(_FakeCashFlow(), wallets: _wallets));
    await t.pumpAndSettle();
    await _openObligation(t);
    await _chooseTransfer(t);

    await t.tap(find.text('Dana'));
    await t.pumpAndSettle();
    expect(find.text('Dompetku'), findsOneWidget);
    expect(find.text('Dompet pasangan'), findsOneWidget);
    expect(find.text('Dompet Istri'), findsOneWidget);
  });

  testWidgets(
    'Transfer destination excludes the source and resets when source becomes the destination',
    (t) async {
      final fake = _FakeCashFlow();
      await t.pumpWidget(_host(fake, wallets: _wallets));
      await t.pumpAndSettle();
      await _openObligation(t);
      await _chooseTransfer(t);
      await t.enterText(
        find.widgetWithText(TextField, 'Nama tagihan'),
        'Tabungan',
      );
      await t.enterText(find.widgetWithText(TextField, 'Estimasi'), '500000');

      // Source BCA is not offered as destination (default destination Dana).
      await t.tap(find.text('Dana'));
      await t.pumpAndSettle();
      expect(find.text('BCA'), findsOneWidget); // only the source field
      await t.tap(find.text('Dana').last);
      await t.pumpAndSettle();

      // Make Dana the source: destination must reset to BCA.
      await t.tap(find.text('BCA'));
      await t.pumpAndSettle();
      await t.tap(find.text('Dana').last);
      await t.pumpAndSettle();
      await _save(t);

      expect(find.text('Dompet tujuan harus berbeda.'), findsNothing);
      expect(fake.obligation?['walletId'], 'w2');
      expect(fake.obligation?['destinationWalletId'], 'w1');
    },
  );

  testWidgets('baris daftar transfer menampilkan arrow dan dompet tujuan', (
    t,
  ) async {
    await t.pumpWidget(
      _host(
        _FakeCashFlow(),
        wallets: _wallets,
        obligations: [
          {
            'name': 'Tabungan',
            'occurrenceId': 'o1',
            'dueDate': '2999-01-05',
            'frequency': 'MONTHLY',
            'status': 'PENDING',
            'estimatedAmount': '500000',
            'actualAmount': null,
            'kind': 'TRANSFER',
            'destinationWallet': 'Dana',
            'destinationWalletId': 'w2',
            'category': null,
          },
        ],
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Tabungan'));
    expect(
      find.text('→ Dana · 2999-01-05 · Bulanan · Menunggu'),
      findsOneWidget,
    );
  });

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
            'dueDate': '2999-01-05',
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
    await t.pumpAndSettle();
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
            'dueDate': '2999-01-05',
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
    await t.pumpAndSettle();
    expect(find.text('2999-01-05 · Bulanan · Menunggu'), findsOneWidget);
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
    final rutin = t.getTopLeft(find.text('Tagihan'));
    expect(laporan.dy > rutin.dy || laporan.dx > rutin.dx, isTrue);
    await t.tap(find.text('Laporan'));
    expect(reports, 1);
  });

  testWidgets('cash flow has no Sinkronkan or lock menu', (t) async {
    await t.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => t.binding.setSurfaceSize(null));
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

  testWidgets('no Jatuh tempo section when nothing is due', (t) async {
    final fake = _FakeCashFlow()
      ..liveRows = [
        {..._due('o9', 'Nanti', '1000'), 'dueDate': '2999-01-01'},
      ];
    await t.pumpWidget(_liveHost(fake));
    await t.pumpAndSettle();
    expect(find.text('Jatuh tempo'), findsNothing);
    expect(find.textContaining('Bayar 1 pos'), findsNothing);
  });

  testWidgets('Jatuh tempo lists due items, all checked, button shows count '
      'and total', (t) async {
    await t.pumpWidget(_liveHost(_threeDue()));
    await t.pumpAndSettle();
    expect(find.text('Jatuh tempo'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNWidgets(3));
    expect(
      t
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .every((c) => c.value == true),
      isTrue,
    );
    expect(find.textContaining('→ Dana'), findsOneWidget);
    expect(find.text(_payLabel(3, 4100000)), findsOneWidget);
  });

  testWidgets('unchecking an item updates the button count and total', (
    t,
  ) async {
    await t.pumpWidget(_liveHost(_threeDue()));
    await t.pumpAndSettle();
    await t.ensureVisible(find.widgetWithText(CheckboxListTile, 'Sekolah'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(CheckboxListTile, 'Sekolah'));
    await t.pumpAndSettle();
    expect(find.text(_payLabel(2, 1100000)), findsOneWidget);
  });

  testWidgets(
    "button is disabled with 'Perlu koneksi untuk membayar' when offline",
    (t) async {
      await t.pumpWidget(_liveHost(_threeDue(), online: false));
      await t.pumpAndSettle();
      final button = find.widgetWithText(
        FilledButton,
        'Perlu koneksi untuk membayar',
      );
      expect(button, findsOneWidget);
      expect(t.widget<FilledButton>(button).onPressed, isNull);
    },
  );

  testWidgets('confirm calls confirmObligation once per checked item with the '
      'chosen date and edited amount, using referenceFor', (t) async {
    final fake = _threeDue();
    await t.pumpWidget(_liveHost(fake));
    await t.pumpAndSettle();
    await t.ensureVisible(find.widgetWithText(CheckboxListTile, 'Tabungan'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(CheckboxListTile, 'Tabungan'));
    await t.pumpAndSettle();
    await _openPayAll(t, _payLabel(2, 3250000));
    await t.enterText(find.widgetWithText(TextField, 'Listrik'), '260.000');
    await t.tap(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();

    expect(fake.confirms.map((c) => c['id']), ['o1', 'o2']);
    expect(fake.confirms[0]['amount'], '260000');
    expect(fake.confirms[1]['amount'], '3000000');
    final date = fake.confirms[0]['date'] as DateTime;
    final today = DateTime.now();
    expect(
      [date.year, date.month, date.day],
      [today.year, today.month, today.day],
    );
    expect(
      fake.confirms[0]['ref'],
      ObligationBatch.referenceFor(
        occurrenceId: 'o1',
        date: date,
        amount: '260000',
      ),
    );
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Jatuh tempo'), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, 'Tabungan'), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, 'Listrik'), findsNothing);
  });

  testWidgets('result shows failure for one item and keeps it listed while '
      'successful items disappear', (t) async {
    final fake = _threeDue()..failIds.add('o2');
    await t.pumpWidget(_liveHost(fake));
    await t.pumpAndSettle();
    await _openPayAll(t, _payLabel(3, 4100000));
    await t.tap(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();

    expect(fake.confirmCalls, 3);
    expect(
      find.text('Anda tidak memiliki izin untuk aksi ini.'),
      findsOneWidget,
    );
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    await t.tap(find.text('Batal'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'Sekolah'), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, 'Listrik'), findsNothing);
    expect(find.widgetWithText(CheckboxListTile, 'Tabungan'), findsNothing);
  });

  testWidgets('retry after failure reuses the same reference for the '
      'unchanged item', (t) async {
    final fake = _threeDue()..failIds.add('o2');
    await t.pumpWidget(_liveHost(fake));
    await t.pumpAndSettle();
    await _openPayAll(t, _payLabel(3, 4100000));
    await t.tap(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();
    final firstRef = fake.confirms.firstWhere((c) => c['id'] == 'o2')['ref'];

    fake.failIds.clear();
    await t.tap(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();

    final o2 = fake.confirms.where((c) => c['id'] == 'o2').toList();
    expect(o2, hasLength(2));
    expect(o2[1]['ref'], firstRef);
    expect(fake.confirms.where((c) => c['id'] == 'o1'), hasLength(1));
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Jatuh tempo'), findsNothing);
  });

  testWidgets('unedited prefilled server decimal amounts are sent as-is, not '
      'scaled by 100', (t) async {
    final fake = _threeDue();
    await t.pumpWidget(_liveHost(fake));
    await t.pumpAndSettle();
    await _openPayAll(t, _payLabel(3, 4100000));
    expect(find.text('Total: ${formatRupiah(4100000)}'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();
    expect(fake.confirms.map((c) => c['amount']), [
      '250000',
      '3000000',
      '850000',
    ]);
  });

  testWidgets('single-item sheet sends an unedited server decimal amount '
      'as-is', (t) async {
    final fake = _FakeCashFlow();
    await t.pumpWidget(
      _host(
        fake,
        obligations: [
          {..._due('o1', 'Listrik PLN', '500000.00'), 'dueDate': '2999-01-05'},
        ],
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Listrik PLN'));
    await t.pumpAndSettle();
    await t.pumpAndSettle();
    await t.tap(find.text('Listrik PLN'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sudah dibayar'));
    await t.pumpAndSettle();
    expect(fake.confirms.single['amount'], '500000');
  });

  testWidgets('invalid amount on one item is rejected inline while a valid '
      'sibling is still paid', (t) async {
    final fake = _threeDue();
    await t.pumpWidget(_liveHost(fake));
    await t.pumpAndSettle();
    await _openPayAll(t, _payLabel(3, 4100000));
    await t.enterText(find.widgetWithText(TextField, 'Sekolah'), 'abc');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();

    expect(find.text('Masukkan nominal yang valid.'), findsOneWidget);
    expect(fake.confirms.map((c) => c['id']), ['o1', 'o3']);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('partner-owned source item is shown disabled, unchecked and '
      'not counted', (t) async {
    final fake = _threeDue()
      ..liveRows!.add(_due('o4', 'Cicilan Istri', '999000.00', walletId: 'w9'));
    await t.pumpWidget(
      _liveHost(
        fake,
        wallets: [
          {'id': 'w1', 'name': 'BCA', 'ownerId': 'u1', 'availableBalance': '1'},
          {
            'id': 'w9',
            'name': 'Mandiri Istri',
            'ownerId': 'u2',
            'isShared': false,
            'availableBalance': '1',
          },
        ],
      ),
    );
    await t.pumpAndSettle();
    final tile = t.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Cicilan Istri'),
    );
    expect(tile.value, isFalse);
    expect(tile.onChanged, isNull);
    expect(find.textContaining('Dibayar oleh pasangan'), findsOneWidget);
    expect(find.text(_payLabel(3, 4100000)), findsOneWidget);
  });

  testWidgets('already-resolved occurrence shows a clear message', (t) async {
    final fake = _threeDue()
      ..failError = Exception('VALIDATION_ERROR: occurrence resolved');
    await t.pumpWidget(_liveHost(fake));
    await t.pumpAndSettle();
    await _openPayAll(t, _payLabel(3, 4100000));
    await t.tap(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();
    expect(find.text('Pos ini sudah dibayar.'), findsWidgets);
  });
}
