import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/domain/category_report.dart';
import 'package:bekara/features/finance/domain/transaction_folding.dart';
import 'package:flutter_test/flutter_test.dart';

LocalTransaction tx(
  String id, {
  String kind = 'EXPENSE',
  String status = 'POSTED',
  String amount = '1000.00',
  String? categoryId = 'food',
  String? categoryName = 'Makanan',
  String? reversalOfId,
  String? correctionOfId,
  String privacy = 'HOUSEHOLD_VISIBLE',
  bool isOwner = true,
  String syncState = 'SYNCED',
  DateTime? updatedAt,
}) => LocalTransaction(
  localId: id,
  serverId: id,
  ownerUserId: isOwner ? 'me' : 'partner',
  kind: kind,
  status: status,
  scope: 'HOUSEHOLD',
  privacy: privacy,
  isOwner: isOwner,
  transactionDate: DateTime(2026, 11, 20),
  amount: amount,
  categoryId: categoryId,
  categoryName: categoryName,
  reversalOfId: reversalOfId,
  correctionOfId: correctionOfId,
  syncState: syncState,
  serverVersion: 1,
  updatedAt: updatedAt ?? DateTime(2026, 11, 20),
);

void main() {
  test('counts the latest correction, skips cancelled, transfers, income', () {
    final items = foldForDisplay([
      tx('a', status: 'REVERSED', amount: '50000'),
      tx('a-rev', kind: 'REVERSAL', reversalOfId: 'a', amount: '50000'),
      tx(
        'a2',
        amount: '45000',
        correctionOfId: 'a',
        updatedAt: DateTime(2026, 11, 21),
      ),
      tx('b', status: 'REVERSED', amount: '99000'),
      tx('b-rev', kind: 'REVERSAL', reversalOfId: 'b', amount: '99000'),
      tx('c', amount: '5000', categoryId: 'fuel', categoryName: 'Bensin'),
      tx('t', kind: 'TRANSFER', amount: '700000', categoryId: null),
      tx('i', kind: 'INCOME', amount: '9000000', categoryId: 'salary'),
    ]);
    final report = buildCategoryReport(items);
    expect(report.total, BigInt.from(50000));
    expect(report.count, 2);
    expect(report.rows.map((row) => (row.name, row.amount)), [
      ('Makanan', BigInt.from(45000)),
      ('Bensin', BigInt.from(5000)),
    ]);
    expect(report.rows.first.fraction(report.total), closeTo(0.9, 1e-9));
  });

  test('rows refused by the server are not counted', () {
    final items = foldForDisplay([
      tx('ok', amount: '1000'),
      tx('refused', amount: '9000', syncState: 'FAILED'),
      tx('waiting', amount: '500', syncState: 'PENDING'),
    ]);
    final report = buildCategoryReport(items);
    expect(report.total, BigInt.from(1500));
    expect(report.count, 2);
  });

  test('partner private summaries become "Pribadi pasangan"', () {
    final items = foldForDisplay([
      tx('mine', amount: '10000'),
      tx(
        'p1',
        amount: '30000',
        privacy: 'PRIVATE_SUMMARY',
        isOwner: false,
        categoryId: null,
        categoryName: null,
      ),
      tx(
        'p2',
        amount: '20000',
        privacy: 'PRIVATE_SUMMARY',
        isOwner: false,
        categoryId: null,
        categoryName: null,
      ),
      tx('none', amount: '1000', categoryId: null, categoryName: null),
    ]);
    final report = buildCategoryReport(items);
    expect(report.total, BigInt.from(61000));
    expect(report.rows.map((row) => (row.key, row.name)), [
      (partnerPrivateKey, 'Pribadi pasangan'),
      ('food', 'Makanan'),
      (uncategorizedKey, 'Tanpa kategori'),
    ]);
    expect(
      reportKeyOf(items.firstWhere((i) => i.row.localId == 'p1').row),
      partnerPrivateKey,
    );
  });

  test('chart slices: fixed slot per category id order, rest in Lainnya', () {
    final rows = [
      for (var i = 0; i < 8; i++)
        tx(
          't$i',
          amount: '${(i + 1) * 1000}',
          categoryId: 'c$i',
          categoryName: 'K$i',
        ),
      tx(
        'p',
        amount: '500',
        privacy: 'PRIVATE_SUMMARY',
        isOwner: false,
        categoryId: null,
        categoryName: null,
      ),
    ];
    final report = buildCategoryReport(foldForDisplay(rows));
    // Slot order by id: c0..c5 have slots 0..5; c6, c7 do not.
    final slices = chartSlices(
      report,
      slotOrder: [for (var i = 0; i < 8; i++) 'c$i'],
    );
    expect(slices.map((s) => s.key), [
      'c5',
      'c4',
      'c3',
      'c2',
      'c1',
      'c0',
      partnerPrivateKey,
      otherKey,
    ]);
    expect(slices.first.slot, 5);
    expect(slices[5].slot, 0);
    expect(slices[6].slot, isNull);
    final other = slices.last;
    expect(other.name, 'Lainnya');
    expect(other.amount, BigInt.from(7000 + 8000));
    final sum = slices.fold(BigInt.zero, (a, s) => a + s.amount);
    expect(sum, report.total);
  });

  test('chart slices without leftovers have no Lainnya', () {
    final report = buildCategoryReport(foldForDisplay([tx('a')]));
    final slices = chartSlices(report, slotOrder: const ['food']);
    expect(slices.map((s) => s.key), ['food']);
    expect(slices.single.slot, 0);
  });

  test('a category missing from the slot order goes to Lainnya', () {
    final report = buildCategoryReport(foldForDisplay([tx('a')]));
    final slices = chartSlices(report, slotOrder: const []);
    expect(slices.map((s) => s.key), [otherKey]);
  });
}
