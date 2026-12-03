import 'package:bekara/app/theme.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/finance/data/report_sharer.dart';
import 'package:bekara/features/finance/presentation/filter_providers.dart';
import 'package:bekara/features/finance/presentation/report_page.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'local_finance_fixture.dart';

class _FakeSharer implements ReportSharer {
  final shared = <(String, String)>[];

  @override
  Future<void> shareCsv({required String fileName, required String csv}) async {
    shared.add((fileName, csv));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  late AppDatabase db;
  late _FakeSharer sharer;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    sharer = _FakeSharer();
  });
  tearDown(() => db.close());

  Future<void> pumpReport(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await seedLocal(
      db,
      wallets: [testWallet('w1', 'BCA')],
      categories: [
        testCategory('c1', 'Makanan'),
        testCategory('c2', 'Bensin'),
        testCategory('c9', 'Gaji', direction: 'INCOME'),
      ],
      rows: [
        testRow(
          'a',
          description: 'Bakso',
          amount: '30000',
          date: DateTime(2026, 11, 10),
        ),
        testRow(
          'b',
          description: 'Pertalite',
          categoryName: 'Bensin',
          amount: '10000',
          date: DateTime(2026, 11, 12),
        ).copyWith(categoryId: const Value('c2')),
        testRow(
          'gone',
          description: 'Batal',
          status: 'REVERSED',
          amount: '99000',
          date: DateTime(2026, 11, 12),
        ),
        testRow(
          'tf',
          kind: 'TRANSFER',
          description: 'Tarik tunai',
          categoryName: null,
          amount: '500000',
          date: DateTime(2026, 11, 13),
        ),
        testRow('old', description: 'Sate', date: DateTime(2026, 10, 5)),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...localFinanceOverrides(db),
          supabaseClientProvider.overrideWithValue(null),
          filterClockProvider.overrideWithValue(() => DateTime(2026, 11, 20)),
          reportSharerProvider.overrideWithValue(sharer),
        ],
        child: MaterialApp(
          theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
          home: const ReportPage(householdStartDay: 1),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  localTestWidgets('total, legend with percentages, no transfers', (t) async {
    await pumpReport(t);
    expect(find.text('Total pengeluaran'), findsOneWidget);
    expect(find.text('Rp 40.000'), findsOneWidget);
    expect(
      find.text('2 transaksi · Periode ini · 1 Nov – 30 Nov'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('report-row-c1')), findsOneWidget);
    expect(find.byKey(const Key('report-row-__uncategorized__')), findsNothing);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  localTestWidgets('bar/donut toggle', (t) async {
    await pumpReport(t);
    await t.tap(find.text('Donat'));
    await t.pumpAndSettle();
    expect(find.byType(PieChart), findsOneWidget);
    expect(find.byType(BarChart), findsNothing);
    await t.tap(find.text('Grafik batang'));
    await t.pumpAndSettle();
    expect(find.byType(BarChart), findsOneWidget);
  });

  localTestWidgets('tapping a category opens its transactions', (t) async {
    await pumpReport(t);
    await t.tap(find.byKey(const Key('report-row-c2')));
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Bensin'), findsOneWidget);
    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Bakso'), findsNothing);
    expect(
      find.text('1 transaksi · filter Laporan ikut diterapkan'),
      findsOneWidget,
    );
  });

  localTestWidgets('filter applies to the report', (t) async {
    await pumpReport(t);
    await t.tap(find.byKey(const Key('filter-range')));
    await t.pumpAndSettle();
    await t.tap(find.text('Periode lalu'));
    await t.pumpAndSettle();
    expect(find.text('Rp 50.000'), findsWidgets);
    expect(find.byKey(const Key('report-row-c2')), findsNothing);
  });

  localTestWidgets('Unduh CSV shares the filtered rows', (t) async {
    await pumpReport(t);
    await t.tap(find.text('Unduh CSV'));
    await t.pumpAndSettle();
    expect(sharer.shared, hasLength(1));
    final (name, csv) = sharer.shared.single;
    expect(name, 'laporan-2026-11-01-2026-11-30.csv');
    expect(csv, startsWith('Tanggal,Jenis,Dompet,'));
    expect(csv, contains('Bakso'));
    expect(csv, contains('Tarik tunai'));
    expect(csv, isNot(contains('Batal')));
    expect(csv, isNot(contains('Sate')));
  });

  localTestWidgets('empty filter shows a message', (t) async {
    await pumpReport(t);
    await t.tap(find.byKey(const Key('filter-range')));
    await t.pumpAndSettle();
    await t.tap(find.text('Tahun ini'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('filter-scope')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-scope')));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Pribadi'),
      ),
    );
    await t.pumpAndSettle();
    expect(
      find.text('Tidak ada pengeluaran untuk filter ini.'),
      findsOneWidget,
    );
  });

  localTestWidgets('hidden category keeps its own slot after active ones', (
    t,
  ) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // c2 "Bensin" is hidden: only transactions still carry it.
    await seedLocal(
      db,
      wallets: [testWallet('w1', 'BCA')],
      categories: [
        testCategory('c1', 'Makanan'),
        testCategory('c3', 'Sayur'),
        testCategory('c9', 'Gaji', direction: 'INCOME'),
      ],
      rows: [
        testRow('a', description: 'Bakso', date: DateTime(2026, 11, 10)),
        testRow(
          'b',
          description: 'Pertalite',
          categoryName: 'Bensin',
          amount: '10000',
          date: DateTime(2026, 11, 12),
        ).copyWith(categoryId: const Value('c2')),
        testRow(
          'c',
          description: 'Bayam',
          categoryName: 'Sayur',
          amount: '5000',
          date: DateTime(2026, 11, 13),
        ).copyWith(categoryId: const Value('c3')),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...localFinanceOverrides(db),
          supabaseClientProvider.overrideWithValue(null),
          filterClockProvider.overrideWithValue(() => DateTime(2026, 11, 20)),
          reportSharerProvider.overrideWithValue(sharer),
        ],
        child: MaterialApp(
          theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
          home: const ReportPage(householdStartDay: 1),
        ),
      ),
    );
    await t.pumpAndSettle();

    final container = ProviderScope.containerOf(
      t.element(find.byType(ReportPage)),
    );
    expect(container.read(expenseSlotOrderProvider), ['c1', 'c3', 'c2']);
    expect(find.byKey(const Key('report-row-c2')), findsOneWidget);
    expect(find.text('Lainnya'), findsNothing);

    await t.tap(find.byKey(const Key('filter-category')));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Bensin (tersembunyi)'),
      ),
      findsOneWidget,
    );
  });

  localTestWidgets('fits 360px with long category names, all themes', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await seedLocal(
      db,
      wallets: [testWallet('w1', 'BCA')],
      categories: [testCategory('c1', 'K' * 40)],
      rows: [
        testRow(
          'a',
          description: 'Bakso',
          amount: '1234567890123',
          categoryName: 'K' * 40,
          date: DateTime(2026, 11, 10),
        ),
      ],
    );
    for (final id in BekaraThemeId.values) {
      await t.pumpWidget(
        ProviderScope(
          key: ValueKey(id),
          overrides: [
            ...localFinanceOverrides(db),
            supabaseClientProvider.overrideWithValue(null),
            filterClockProvider.overrideWithValue(() => DateTime(2026, 11, 20)),
            reportSharerProvider.overrideWithValue(sharer),
          ],
          child: MaterialApp(
            theme: buildAppTheme(paletteFor(id)),
            home: const ReportPage(householdStartDay: 1),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Total pengeluaran'), findsOneWidget);
      expect(t.takeException(), isNull, reason: '$id');
      await t.tap(find.text('Donat'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: '$id donut');
    }
  });
}
