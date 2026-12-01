import '../../finance/domain/transaction_folding.dart';

/// Active credit account as shown in the transaction form picker.
class CreditAccountOption {
  const CreditAccountOption({
    required this.id,
    required this.walletId,
    required this.accountType,
    required this.scope,
    required this.accountName,
    required this.remainingLimit,
    required this.outstanding,
    required this.statementDay,
    required this.dueDay,
  });

  factory CreditAccountOption.fromPayload(Map<String, dynamic> payload) =>
      CreditAccountOption(
        id: payload['id'] as String,
        walletId: payload['walletId'] as String,
        accountType: payload['accountType'] as String,
        scope: payload['scope'] as String,
        accountName: payload['accountName'] as String,
        remainingLimit: '${payload['remainingLimit'] ?? '0'}',
        outstanding: '${payload['outstanding'] ?? '0'}',
        statementDay: (payload['statementDay'] as num?)?.toInt() ?? 1,
        dueDay: (payload['dueDay'] as num?)?.toInt() ?? 1,
      );

  final String id;
  final String walletId;
  final String accountType;
  final String scope;
  final String accountName;
  final String remainingLimit;
  final String outstanding;
  final int statementDay;
  final int dueDay;

  bool get isPaylater => accountType == 'PAYLATER';

  /// Scope the form must use for this account, or null when the user chooses.
  String? get lockedScope {
    if (isPaylater) return 'PRIVATE';
    if (scope == 'HOUSEHOLD') return 'HOUSEHOLD';
    return null;
  }
}

const _printedStatuses = {'OPEN', 'PARTIALLY_PAID', 'OVERDUE'};

/// Sum of outstanding printed bills and the earliest due date among them.
({BigInt amount, String? dueDate}) printedBill(
  List<Map<String, dynamic>> bills,
) {
  var amount = BigInt.zero;
  String? dueDate;
  for (final bill in bills) {
    if (!_printedStatuses.contains(bill['status'])) continue;
    amount += rupiahOf('${bill['outstanding'] ?? '0'}');
    final due = bill['dueDate'] as String?;
    if (due != null && (dueDate == null || due.compareTo(dueDate) < 0)) {
      dueDate = due;
    }
  }
  return (amount: amount, dueDate: dueDate);
}
