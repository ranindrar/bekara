import 'package:bekara/features/finance/domain/transaction_grouping.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  test('groups by date descending with relative labels', () {
    final today = DateTime(2026, 11, 28);
    final days = groupTransactionsByDate([
      {'id': 'a', 'transaction_date': '2026-11-28'},
      {'id': 'b', 'transaction_date': '2026-11-27'},
      {'id': 'c', 'transaction_date': '2026-11-28'},
      {'id': 'd', 'transaction_date': '2026-11-20'},
    ], today: today);
    expect(days.map((d) => d.label), ['Hari ini', 'Kemarin', 'Jumat, 20 Nov']);
    expect(days.first.items.map((e) => e['id']), ['a', 'c']);
    expect(groupTransactionsByDate([], today: today), isEmpty);
  });

  test('sorts descending even when input is unordered', () {
    final days = groupTransactionsByDate([
      {'id': 'x', 'transaction_date': '2026-11-20'},
      {'id': 'y', 'transaction_date': '2026-11-28'},
    ], today: DateTime(2026, 11, 28));
    expect(days.map((d) => d.items.first['id']), ['y', 'x']);
  });
}
