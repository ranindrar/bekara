import '../../cash_flow/domain/cash_flow_rules.dart';
import 'category_report.dart';
import 'transaction_filter.dart';
import 'transaction_folding.dart';

/// Keluar/Masuk of a set of transactions.
class RangeSummary {
  const RangeSummary({required this.expense, required this.income});

  static final empty = RangeSummary(expense: BigInt.zero, income: BigInt.zero);

  final BigInt expense;
  final BigInt income;

  BigInt get net => income - expense;
  bool get isEmpty => expense == BigInt.zero && income == BigInt.zero;
}

/// Keluar (EXPENSE + BILL_PAYMENT) and Masuk (INCOME) of the folded [items]
/// dated within [range]. Cancelled rows, transfers and rows the server
/// refused are not counted.
RangeSummary summarizeRange(
  Iterable<DisplayTransaction> items,
  DateRange range,
) {
  final start = dayOf(range.start);
  final end = dayOf(range.end);
  var expense = BigInt.zero;
  var income = BigInt.zero;
  for (final item in items) {
    if (!countsInReport(item)) continue;
    final row = item.row;
    final date = dayOf(row.transactionDate);
    if (date.isBefore(start) || date.isAfter(end)) continue;
    switch (row.kind) {
      case 'EXPENSE' || 'BILL_PAYMENT':
        expense += rupiahOf(row.amount);
      case 'INCOME':
        income += rupiahOf(row.amount);
    }
  }
  return RangeSummary(expense: expense, income: income);
}
