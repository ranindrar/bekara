import 'package:bekara/features/finance/domain/category_vocabulary.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'local_finance_fixture.dart';

void main() {
  final active = [
    testCategory('c5', 'Sayur'),
    testCategory('c3', 'Bensin'),
    testCategory('c9', 'Gaji', direction: 'INCOME'),
  ];

  test('adds categories only transactions carry, after the active ones', () {
    final rows = [
      localTransaction('a').copyWith(categoryId: const Value('c1')),
      localTransaction(
        'b',
        categoryName: 'Bensin',
      ).copyWith(categoryId: const Value('c3')),
      localTransaction(
        'c',
        kind: 'INCOME',
        categoryName: 'Bonus',
      ).copyWith(categoryId: const Value('c2')),
      localTransaction('t', kind: 'TRANSFER', categoryName: null),
    ];
    final all = categoriesWithHidden(active, rows);
    expect(all.take(3), active);
    expect(all.skip(3).map((c) => c['id']), ['c1', 'c2']);
    expect(all[3], {
      'id': 'c1',
      'name': 'Makanan',
      'direction': 'EXPENSE',
      'scope': 'HOUSEHOLD',
      'active': false,
    });
    expect(all[4]['direction'], 'INCOME');
    expect(categoryPickerLabel(all[3]), 'Makanan (tersembunyi)');
    expect(categoryPickerLabel(all[0]), 'Sayur');
  });

  test('uses the name of the latest transaction', () {
    final rows = [
      localTransaction(
        'a',
        categoryName: 'Jajan',
      ).copyWith(updatedAt: DateTime.utc(2026, 12, 2)),
      localTransaction(
        'b',
        categoryName: 'Makanan lama',
      ).copyWith(updatedAt: DateTime.utc(2026, 11, 1)),
    ];
    expect(categoriesWithHidden(const [], rows).single['name'], 'Jajan');
  });

  test('slot order keeps active ids first so colours do not shift', () {
    final all = categoriesWithHidden(active, [
      localTransaction('a').copyWith(categoryId: const Value('c1')),
    ]);
    expect(expenseSlotOrder(all), ['c3', 'c5', 'c1']);
  });
}
