import 'package:bekara/features/credit/domain/credit_account_option.dart';
import 'package:flutter_test/flutter_test.dart';

CreditAccountOption _option(String type, String scope) =>
    CreditAccountOption.fromPayload({
      'id': 'a',
      'walletId': 'w',
      'accountType': type,
      'scope': scope,
      'accountName': 'Kartu',
      'remainingLimit': '1000',
      'outstanding': '0',
      'statementDay': 5,
      'dueDay': 20,
    });

void main() {
  test('lockedScope follows account type and scope', () {
    expect(_option('PAYLATER', 'PRIVATE').lockedScope, 'PRIVATE');
    expect(_option('CREDIT_CARD', 'HOUSEHOLD').lockedScope, 'HOUSEHOLD');
    expect(_option('CREDIT_CARD', 'PRIVATE').lockedScope, isNull);
    expect(_option('PAYLATER', 'PRIVATE').isPaylater, isTrue);
  });

  test('printedBill sums printed bills and picks earliest due date', () {
    final result = printedBill([
      {'status': 'UNBILLED', 'outstanding': '500'},
      {'status': 'OPEN', 'outstanding': '1200', 'dueDate': '2026-12-05'},
      {'status': 'OVERDUE', 'outstanding': '300', 'dueDate': '2026-11-05'},
      {'status': 'PAID', 'outstanding': '0'},
    ]);
    expect(result, (amount: BigInt.from(1500), dueDate: '2026-11-05'));
  });

  test('printedBill is zero with no bills', () {
    expect(printedBill([]), (amount: BigInt.zero, dueDate: null));
  });
}
