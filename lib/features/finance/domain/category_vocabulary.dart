import '../../../core/database/app_database.dart';
import 'transaction_filter.dart';

/// Suffix of a hidden category in pickers.
const hiddenCategorySuffix = ' (tersembunyi)';

/// Whether [category] (from [categoriesWithHidden]) is hidden.
bool isHiddenCategory(Map<String, dynamic> category) =>
    category['active'] == false;

/// Name of [category] as pickers show it: hidden ones get
/// [hiddenCategorySuffix].
String categoryPickerLabel(Map<String, dynamic> category) =>
    isHiddenCategory(category)
    ? '${category['name']}$hiddenCategorySuffix'
    : '${category['name']}';

/// Categories for filters and report slots: the active [categories] of the
/// last pull, then every category that only [rows] still carry (it was
/// hidden), in id order, with `active: false` and the name of its latest
/// transaction. The local copy only holds active categories, so old
/// transactions would otherwise lose their category here.
List<Map<String, dynamic>> categoriesWithHidden(
  List<Map<String, dynamic>> categories,
  Iterable<LocalTransaction> rows,
) {
  final known = {for (final category in categories) category['id']};
  final latest = <String, LocalTransaction>{};
  for (final row in rows) {
    final id = row.categoryId;
    if (id == null || known.contains(id) || isPartnerSummary(row)) continue;
    final seen = latest[id];
    if (seen == null || row.updatedAt.isAfter(seen.updatedAt)) {
      latest[id] = row;
    }
  }
  final hiddenIds = latest.keys.toList()..sort();
  return [
    ...categories,
    for (final id in hiddenIds)
      {
        'id': id,
        'name': latest[id]!.categoryName ?? 'Tanpa nama',
        'direction': ?_directionOf(latest[id]!.kind),
        'scope': latest[id]!.scope,
        'active': false,
      },
  ];
}

String? _directionOf(String kind) => switch (kind) {
  'EXPENSE' => 'EXPENSE',
  'INCOME' => 'INCOME',
  _ => null,
};

/// Expense category ids of [categories] (from [categoriesWithHidden]): the
/// fixed colour slot of each. Active ones in id order, then hidden ones in id
/// order, so hiding a category never shifts the colours of the others.
List<String> expenseSlotOrder(List<Map<String, dynamic>> categories) {
  List<String> ids({required bool hidden}) => [
    for (final category in categories)
      if (category['direction'] == 'EXPENSE' &&
          isHiddenCategory(category) == hidden)
        if (category['id'] case final String id) id,
  ]..sort();
  return [...ids(hidden: false), ...ids(hidden: true)];
}
