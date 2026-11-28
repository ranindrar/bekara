import 'package:bekara/features/finance/domain/transaction_grouping.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TransactionTone tone(String? kind, [String? direction]) =>
      transactionTone({'kind': kind, 'direction': direction});

  test('kind decides tone for plain kinds', () {
    expect(tone('INCOME', 'CREDIT'), TransactionTone.income);
    expect(tone('EXPENSE', 'DEBIT'), TransactionTone.expense);
    expect(tone('TRANSFER', 'DEBIT'), TransactionTone.neutral);
    expect(tone('BILL_PAYMENT', 'DEBIT'), TransactionTone.neutral);
  });

  test('reversal follows ledger direction', () {
    expect(tone('REVERSAL', 'CREDIT'), TransactionTone.income);
    expect(tone('REVERSAL', 'DEBIT'), TransactionTone.expense);
    expect(tone('REVERSAL'), TransactionTone.neutral);
  });

  test('partner private row (null direction, unknown kind) is neutral', () {
    expect(tone(null), TransactionTone.neutral);
    expect(tone('OTHER'), TransactionTone.neutral);
  });

  test('title falls back description -> category -> private label', () {
    expect(
      transactionTitle({'description': 'Makan', 'category_name': 'Food'}),
      'Makan',
    );
    expect(
      transactionTitle({'description': '', 'category_name': 'Food'}),
      'Food',
    );
    expect(transactionTitle({'description': null}), 'Transaksi pribadi');
    expect(
      transactionTitle({'description': ' ', 'category_name': ''}),
      'Transaksi pribadi',
    );
  });
}
