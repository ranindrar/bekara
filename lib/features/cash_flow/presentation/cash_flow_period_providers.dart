import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/period_scope.dart';
import 'cash_flow_page.dart';

/// Cakupan yang sedang dilihat di Cash Flow (Keluarga/Pribadi).
final cashFlowScopeProvider = StateProvider<PeriodScope>(
  (ref) => PeriodScope.household,
);

/// Periode terpilih di daftar [cashFlowPeriodsFor]: 0 = periode ini,
/// 1..3 = periode lalu.
final selectedPeriodIndexProvider = StateProvider<int>((ref) => 0);

/// Budget satu periode (RPC `list_budgets`); dipakai untuk periode yang bukan
/// periode aktif.
final cashFlowBudgetsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, periodId) {
      ref.watch(cashFlowRefreshProvider);
      return ref.watch(cashFlowServiceProvider).budgets(periodId);
    });

DateTime _date(Object? iso) {
  final d = DateTime.parse('$iso');
  return DateTime(d.year, d.month, d.day);
}

/// Periode [scope] untuk pemilih: periode berjalan lebih dulu, lalu periode
/// lalu terbaru ke terlama (maks. 3). Periode mendatang tidak ikut.
List<Map<String, dynamic>> cashFlowPeriodsFor(
  List<Map<String, dynamic>> periods,
  PeriodScope scope,
  DateTime today,
) {
  final day = DateTime(today.year, today.month, today.day);
  final ofScope = periods.where((p) => p['type'] == scope.type).toList();
  bool active(Map<String, dynamic> p) =>
      !day.isBefore(_date(p['startDate'])) && !day.isAfter(_date(p['endDate']));
  final current = ofScope.where(active).toList();
  final past = ofScope.where((p) => _date(p['endDate']).isBefore(day)).toList()
    ..sort((a, b) => _date(b['startDate']).compareTo(_date(a['startDate'])));
  return [...current.take(1), ...past.take(3)];
}

/// Angka `summary.income` / `summary.expense` periode (server mengirim angka
/// atau string).
num periodSummaryValue(Map<String, dynamic> period, String key) {
  final summary = period['summary'];
  if (summary is! Map) return 0;
  return num.tryParse('${summary[key]}') ?? 0;
}
