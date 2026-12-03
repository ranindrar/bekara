import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/cash_flow/domain/cash_flow_rules.dart';
import 'package:bekara/features/finance/domain/range_summary.dart';
import 'package:bekara/features/finance/domain/transaction_folding.dart';
import 'package:flutter_test/flutter_test.dart';

LocalTransaction _row(
  String id, {
  String kind = 'EXPENSE',
  String amount = '10000.00',
  String status = 'POSTED',
  String syncState = 'SYNCED',
  String? reversalOfId,
  required DateTime date,
}) => LocalTransaction(
  localId: id,
  serverId: syncState == 'SYNCED' ? id : null,
  clientReferenceId: null,
  ownerUserId: 'me',
  kind: kind,
  status: status,
  scope: 'HOUSEHOLD',
  privacy: 'HOUSEHOLD_VISIBLE',
  isOwner: true,
  transactionDate: date,
  amount: amount,
  direction: null,
  description: null,
  walletId: 'w1',
  walletName: 'BCA',
  counterpartWalletId: null,
  counterpartWalletName: null,
  counterpartName: null,
  categoryId: null,
  categoryName: null,
  reversalOfId: reversalOfId,
  correctionOfId: null,
  syncState: syncState,
  serverVersion: 1,
  errorMessage: null,
  updatedAt: DateTime.utc(2026, 12, 1),
);

void main() {
  final range = DateRange(DateTime(2026, 11, 25), DateTime(2026, 12, 24));
  final inside = DateTime(2026, 12, 3);

  test('sums expense, bill payment and income inside the range', () {
    final s = summarizeRange(
      foldForDisplay([
        _row('a', amount: '10000.00', date: inside),
        _row('b', kind: 'BILL_PAYMENT', amount: '5000', date: inside),
        _row('c', kind: 'INCOME', amount: '100000', date: inside),
      ]),
      range,
    );
    expect(s.expense, BigInt.from(15000));
    expect(s.income, BigInt.from(100000));
    expect(s.net, BigInt.from(85000));
  });

  test('skips transfers, FAILED rows, cancelled and out-of-range rows', () {
    final s = summarizeRange(
      foldForDisplay([
        _row('t', kind: 'TRANSFER', amount: '99999', date: inside),
        _row('f', syncState: 'FAILED', amount: '77777', date: inside),
        _row('x', amount: '55555', date: inside),
        _row(
          'rev',
          kind: 'REVERSAL',
          amount: '55555',
          reversalOfId: 'x',
          date: inside,
        ),
        _row('old', amount: '33333', date: DateTime(2026, 11, 24)),
        _row('keep', amount: '1000', date: DateTime(2026, 12, 24)),
      ]),
      range,
    );
    expect(s.expense, BigInt.from(1000));
    expect(s.income, BigInt.zero);
  });

  test('empty list is empty', () {
    expect(summarizeRange(const [], range).isEmpty, isTrue);
  });
}
