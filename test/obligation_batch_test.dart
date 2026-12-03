import 'package:bekara/features/cash_flow/domain/obligation_batch.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _occ(String id, String name, String due, String status) =>
    {'occurrenceId': id, 'name': name, 'dueDate': due, 'status': status};

ObligationPayment _pay(String id, {String amount = '1000'}) => ObligationPayment(
  occurrenceId: id,
  name: 'n$id',
  amount: amount,
  date: DateTime(2026, 12, 3),
);

void main() {
  test('due returns only PENDING on or before today, ordered by date then name', () {
    final result = ObligationBatch.due([
      _occ('1', 'Zeta', '2026-12-03', 'PENDING'),
      _occ('2', 'Alfa', '2026-12-03', 'PENDING'),
      _occ('3', 'Listrik', '2026-12-01', 'PENDING'),
      _occ('4', 'Besok', '2026-12-04', 'PENDING'),
      _occ('5', 'Lunas', '2026-12-02', 'PAID'),
    ], DateTime(2026, 12, 3, 15, 30));
    expect(result.map((e) => e['occurrenceId']), ['3', '2', '1']);
  });

  test('referenceFor is stable for same inputs and differs when amount, date or occurrence differs', () {
    String ref(String id, DateTime d, String a) =>
        ObligationBatch.referenceFor(occurrenceId: id, date: d, amount: a);
    final base = ref('a', DateTime(2026, 12, 3), '1000');
    expect(ref('a', DateTime(2026, 12, 3, 22), '1000'), base);
    expect(ref('a', DateTime(2026, 12, 3), '2000'), isNot(base));
    expect(ref('a', DateTime(2026, 12, 4), '1000'), isNot(base));
    expect(ref('b', DateTime(2026, 12, 3), '1000'), isNot(base));
  });

  test('payAll continues after a failure and reports per item', () async {
    var calls = 0;
    final results = await ObligationBatch.payAll(
      [_pay('1'), _pay('2'), _pay('3')],
      (p) async {
        calls++;
        if (p.occurrenceId == '2') throw Exception('gagal');
      },
    );
    expect(calls, 3);
    expect(results.map((r) => r.ok), [true, false, true]);
    expect(results[1].error, isNotNull);
  });

  test('payAll with empty list returns empty', () async {
    expect(await ObligationBatch.payAll([], (_) async {}), isEmpty);
  });
}
