import '../../../core/database/app_database.dart';
import 'transaction_filter.dart';
import 'transaction_folding.dart';

/// Report key of the partner's private transactions (category unknown).
const partnerPrivateKey = '__partner_private__';

/// Report key of expenses without a category.
const uncategorizedKey = '__uncategorized__';

/// Chart key of categories without a colour slot.
const otherKey = '__other__';

/// How many categories get their own colour.
const chartSlotCount = 6;

/// Expense total of one category.
class CategoryTotal {
  const CategoryTotal({
    required this.key,
    required this.name,
    required this.amount,
    required this.count,
  });

  /// Category id, [partnerPrivateKey] or [uncategorizedKey].
  final String key;
  final String name;
  final BigInt amount;
  final int count;

  double fraction(BigInt total) =>
      total == BigInt.zero ? 0 : amount.toDouble() / total.toDouble();
}

class CategoryReport {
  const CategoryReport({
    required this.total,
    required this.count,
    required this.rows,
  });

  final BigInt total;

  /// Counted expense transactions.
  final int count;

  /// Largest first.
  final List<CategoryTotal> rows;
}

/// Category key of [row] in the report.
String reportKeyOf(LocalTransaction row) {
  if (isPartnerSummary(row)) return partnerPrivateKey;
  return row.categoryId ?? uncategorizedKey;
}

String _nameOf(LocalTransaction row) {
  if (isPartnerSummary(row)) return 'Pribadi pasangan';
  if (row.categoryId == null) return 'Tanpa kategori';
  return row.categoryName ?? 'Tanpa nama';
}

/// Whether [item] is real money: not cancelled (corrections are already
/// folded to their latest value) and not refused by the server. Rows still
/// waiting to be sent count.
bool countsInReport(DisplayTransaction item) =>
    item.counted && item.row.syncState != 'FAILED';

/// Whether the report counts [item] as an expense. Transfers, income and
/// credit bill payments are not expenses here.
bool countsAsExpense(DisplayTransaction item) =>
    countsInReport(item) && item.row.kind == 'EXPENSE';

/// Expense per category of already filtered, folded [items].
CategoryReport buildCategoryReport(Iterable<DisplayTransaction> items) {
  final amounts = <String, BigInt>{};
  final counts = <String, int>{};
  final names = <String, String>{};
  var total = BigInt.zero;
  var count = 0;
  for (final item in items) {
    if (!countsAsExpense(item)) continue;
    final row = item.row;
    final key = reportKeyOf(row);
    final amount = rupiahOf(row.amount);
    amounts[key] = (amounts[key] ?? BigInt.zero) + amount;
    counts[key] = (counts[key] ?? 0) + 1;
    names.putIfAbsent(key, () => _nameOf(row));
    total += amount;
    count++;
  }
  final rows =
      [
        for (final key in amounts.keys)
          CategoryTotal(
            key: key,
            name: names[key]!,
            amount: amounts[key]!,
            count: counts[key]!,
          ),
      ]..sort((a, b) {
        final byAmount = b.amount.compareTo(a.amount);
        return byAmount != 0 ? byAmount : a.name.compareTo(b.name);
      });
  return CategoryReport(total: total, count: count, rows: rows);
}

/// One bar or donut slice.
class ChartSlice {
  const ChartSlice({
    required this.key,
    required this.name,
    required this.amount,
    this.slot,
  });

  /// Category id, [partnerPrivateKey] or [otherKey].
  final String key;
  final String name;
  final BigInt amount;

  /// Colour slot (0–5) of a category; null for "Pribadi pasangan" and
  /// "Lainnya".
  final int? slot;
}

/// Slices of [report]: each category among the first [chartSlotCount] of
/// [slotOrder] (expense category ids in id order) keeps its own fixed colour
/// slot; "Pribadi pasangan" follows; every other category is merged into
/// "Lainnya" at the end.
List<ChartSlice> chartSlices(
  CategoryReport report, {
  required List<String> slotOrder,
}) {
  final slotted = <ChartSlice>[];
  ChartSlice? partner;
  var rest = BigInt.zero;
  for (final row in report.rows) {
    if (row.key == partnerPrivateKey) {
      partner = ChartSlice(key: row.key, name: row.name, amount: row.amount);
      continue;
    }
    final slot = slotOrder.indexOf(row.key);
    if (slot >= 0 && slot < chartSlotCount) {
      slotted.add(
        ChartSlice(
          key: row.key,
          name: row.name,
          amount: row.amount,
          slot: slot,
        ),
      );
    } else {
      rest += row.amount;
    }
  }
  return [
    ...slotted,
    ?partner,
    if (rest > BigInt.zero)
      ChartSlice(key: otherKey, name: 'Lainnya', amount: rest),
  ];
}
