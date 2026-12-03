import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/presentation/filter_providers.dart';
import 'package:bekara/ui/ui.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'local_finance_fixture.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> pumpTransactions(WidgetTester t) async {
    await seedLocal(
      db,
      wallets: [
        testWallet('w1', 'BCA'),
        {...testWallet('w2', 'Dompet'), 'walletType': 'CASH'},
      ],
      categories: [testCategory('c1', 'Makanan'), testCategory('c2', 'Bensin')],
      rows: [
        testRow('a', description: 'Bakso', date: DateTime(2026, 11, 10)),
        testRow(
          'b',
          description: 'Pertalite',
          categoryName: 'Bensin',
          walletId: 'w2',
          walletName: 'Dompet',
          date: DateTime(2026, 11, 12),
        ).copyWith(categoryId: const Value('c2')),
        testRow('old', description: 'Sate', date: DateTime(2026, 10, 5)),
      ],
    );
    await pumpLocalHome(
      t,
      db,
      overrides: [
        filterClockProvider.overrideWithValue(() => DateTime(2026, 11, 20)),
      ],
    );
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Transaksi'),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> pick(WidgetTester t, Key chip, String option) async {
    await t.ensureVisible(find.byKey(chip));
    await t.pumpAndSettle();
    await t.tap(find.byKey(chip));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(option),
      ),
    );
    await t.pumpAndSettle();
  }

  localTestWidgets('default shows this period with a count', (t) async {
    await pumpTransactions(t);
    expect(find.text('Periode ini · 1 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('2 transaksi'), findsOneWidget);
    expect(find.text('Bakso'), findsOneWidget);
    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Sate'), findsNothing);
    expect(find.byKey(const Key('filter-reset')), findsNothing);
  });

  localTestWidgets('category filter, then Reset', (t) async {
    await pumpTransactions(t);
    await pick(t, const Key('filter-category'), 'Bensin');
    expect(find.text('1 transaksi'), findsOneWidget);
    expect(find.text('Bakso'), findsNothing);
    expect(find.text('Pertalite'), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('filter-reset')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('filter-reset')));
    await t.pumpAndSettle();
    expect(find.text('2 transaksi'), findsOneWidget);
    expect(find.byKey(const Key('filter-reset')), findsNothing);
  });

  Finder inStrip(String text) =>
      find.descendant(of: find.byType(StatStrip), matching: find.text(text));

  localTestWidgets('summary strip follows the active filter', (t) async {
    await pumpTransactions(t);
    // Two 50.000 expenses in the period.
    expect(find.text('Keluar'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Selisih'), findsOneWidget);
    expect(inStrip('Rp 100 rb'), findsOneWidget);
    expect(inStrip('-Rp 100 rb'), findsOneWidget);
    await pick(t, const Key('filter-category'), 'Bensin');
    expect(inStrip('Rp 50 rb'), findsOneWidget);
    expect(inStrip('-Rp 50 rb'), findsOneWidget);
    expect(find.text('1 transaksi'), findsOneWidget);
  });

  localTestWidgets('wallet type Tunai and last period', (t) async {
    await pumpTransactions(t);
    await pick(t, const Key('filter-wallet-type'), 'Tunai');
    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Bakso'), findsNothing);

    await pick(t, const Key('filter-range'), 'Periode lalu');
    expect(find.text('Tidak ada transaksi untuk filter ini.'), findsOneWidget);

    await pick(t, const Key('filter-wallet-type'), 'Semua');
    expect(find.text('Sate'), findsOneWidget);
    expect(find.text('Periode lalu · 1 Okt – 31 Okt'), findsOneWidget);
  });

  localTestWidgets('wallet and scope chips', (t) async {
    await pumpTransactions(t);
    await pick(t, const Key('filter-wallet'), 'BCA');
    expect(find.text('Bakso'), findsOneWidget);
    expect(find.text('Pertalite'), findsNothing);

    await pick(t, const Key('filter-scope'), 'Pribadi');
    expect(find.text('Tidak ada transaksi untuk filter ini.'), findsOneWidget);
  });

  localTestWidgets('hidden category from transactions is offered last', (
    t,
  ) async {
    // c1 "Makanan" is hidden: only transactions still carry it.
    await seedLocal(
      db,
      wallets: [testWallet('w1', 'BCA')],
      categories: [testCategory('c2', 'Sayur')],
      rows: [
        testRow('a', description: 'Bakso', date: DateTime(2026, 11, 10)),
        testRow(
          'b',
          description: 'Bayam',
          categoryName: 'Sayur',
          date: DateTime(2026, 11, 12),
        ).copyWith(categoryId: const Value('c2')),
      ],
    );
    await pumpLocalHome(
      t,
      db,
      overrides: [
        filterClockProvider.overrideWithValue(() => DateTime(2026, 11, 20)),
      ],
    );
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Transaksi'),
      ),
    );
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('filter-category')));
    await t.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    final active = find.descendant(of: sheet, matching: find.text('Sayur'));
    final hidden = find.descendant(
      of: sheet,
      matching: find.text('Makanan (tersembunyi)'),
    );
    expect(hidden, findsOneWidget);
    expect(t.getTopLeft(active).dy, lessThan(t.getTopLeft(hidden).dy));

    await t.tap(hidden);
    await t.pumpAndSettle();
    expect(find.text('1 transaksi'), findsOneWidget);
    expect(find.text('Bakso'), findsOneWidget);
    expect(find.text('Bayam'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('filter-category')),
        matching: find.text('Makanan'),
      ),
      findsOneWidget,
    );
  });
}
