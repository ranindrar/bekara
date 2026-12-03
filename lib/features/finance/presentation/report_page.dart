import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../ui/ui.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';
import '../data/report_sharer.dart';
import '../domain/category_report.dart';
import '../domain/category_vocabulary.dart';
import '../domain/report_csv.dart';
import '../domain/transaction_filter.dart';
import '../domain/transaction_folding.dart';
import 'filter_providers.dart';
import 'local_finance_providers.dart';
import 'transaction_filter_bar.dart';
import 'transactions_tab.dart';

enum ReportChart { bar, donut }

/// Colour of a category in the charts and legend.
Color categoryColor(BekaraPalette p, String key, List<String> slotOrder) {
  if (key == partnerPrivateKey) return p.seriesPartner;
  final slot = slotOrder.indexOf(key);
  if (slot >= 0 && slot < chartSlotCount && slot < p.series.length) {
    return p.series[slot];
  }
  return p.seriesOther;
}

Color _sliceColor(BekaraPalette p, ChartSlice slice) {
  if (slice.slot case final slot? when slot < p.series.length) {
    return p.series[slot];
  }
  return slice.key == partnerPrivateKey ? p.seriesPartner : p.seriesOther;
}

/// Expense category ids, active ones in id order then hidden ones in id
/// order: the fixed colour slot of each category.
final expenseSlotOrderProvider = Provider<List<String>>(
  (ref) => expenseSlotOrder(ref.watch(filterCategoriesProvider)),
);

final _expenseCategoriesProvider = Provider<List<Map<String, dynamic>>>((ref) {
  final categories = ref.watch(filterCategoriesProvider);
  return [
    for (final category in categories)
      if (category['direction'] == 'EXPENSE') category,
  ];
});

/// Laporan (Cash Flow → Laporan): expense per category of the local copy,
/// with the shared filter bar, bar/donut chart and "Unduh CSV".
class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({
    required this.householdStartDay,
    this.onTransactionTap,
    this.onTransactionLongPress,
    super.key,
  });

  final int householdStartDay;
  final ValueChanged<DisplayTransaction>? onTransactionTap;
  final ValueChanged<DisplayTransaction>? onTransactionLongPress;

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  ReportChart _chart = ReportChart.bar;
  bool _sharing = false;

  void _openCategory(String key, String name) {
    if (key == otherKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Lainnya = gabungan kategori kecil; lihat daftar di bawah.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportCategoryPage(
          categoryKey: key,
          categoryName: name,
          householdStartDay: widget.householdStartDay,
          onTransactionTap: widget.onTransactionTap,
          onTransactionLongPress: widget.onTransactionLongPress,
        ),
      ),
    );
  }

  Future<void> _share(List<DisplayTransaction> items, DateRange range) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(reportSharerProvider)
          .shareCsv(
            fileName: reportFileName(range),
            csv: buildReportCsv(
              items,
              walletTypes: ref.read(walletTypesProvider),
            ),
          );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('CSV gagal dibuat. Coba lagi.')),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final filter = ref.watch(reportFilterProvider);
    final range = watchFilterRange(
      ref,
      filter,
      householdStartDay: widget.householdStartDay,
    );
    final all = ref.watch(localTransactionsProvider);
    final items = applyTransactionFilter(
      all.valueOrNull ?? const [],
      filter,
      range,
      ref.watch(walletTypesProvider),
    );
    final report = buildCategoryReport(items);
    final slotOrder = ref.watch(expenseSlotOrderProvider);
    final slices = chartSlices(report, slotOrder: slotOrder);

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: all.isLoading && !all.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                TransactionFilterBar(
                  filter: filter,
                  range: range,
                  categories: ref.watch(_expenseCategoriesProvider),
                  wallets:
                      ref.watch(localWalletsProvider).valueOrNull ?? const [],
                  onChanged: (value) =>
                      ref.read(reportFilterProvider.notifier).state = value,
                ),
                _TotalCard(
                  title: 'Total pengeluaran',
                  amount: report.total,
                  caption:
                      '${report.count} transaksi · ${rangeLabel(filter, range)}',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: _sharing ? null : () => _share(items, range),
                      icon: const Icon(Icons.download),
                      label: const Text('Unduh CSV'),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: SegmentedPills<ReportChart>(
                    value: _chart,
                    options: const [
                      PillOption(ReportChart.bar, 'Grafik batang'),
                      PillOption(ReportChart.donut, 'Donat'),
                    ],
                    onChanged: (value) => setState(() => _chart = value),
                  ),
                ),
                if (report.rows.isEmpty)
                  const EmptyState(
                    icon: Icons.bar_chart,
                    message: 'Tidak ada pengeluaran untuk filter ini.',
                  )
                else ...[
                  BekaraCard(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.fromLTRB(4, 12, 12, 8),
                    child: SizedBox(
                      height: 240,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: _chart == ReportChart.bar
                            ? _BarChart(
                                slices: slices,
                                onTap: (slice) =>
                                    _openCategory(slice.key, slice.name),
                              )
                            : _DonutChart(
                                slices: slices,
                                total: report.total,
                                onTap: (slice) =>
                                    _openCategory(slice.key, slice.name),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  BekaraCard(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final row in report.rows)
                          _LegendRow(
                            key: Key('report-row-${row.key}'),
                            color: categoryColor(p, row.key, slotOrder),
                            name: row.name,
                            percent: (row.fraction(report.total) * 100).round(),
                            amount: row.amount,
                            onTap: () => _openCategory(row.key, row.name),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      'Ketuk batang, irisan, atau baris untuk melihat '
                      'transaksinya. Transfer tidak dihitung sebagai '
                      'pengeluaran.',
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({
    required this.title,
    required this.amount,
    required this.caption,
  });

  final String title;
  final BigInt amount;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BekaraCard(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 12, color: p.muted)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(
              amount.toString(),
              tone: MoneyTone.expense,
              style: const TextStyle(fontSize: 26, letterSpacing: -0.5),
            ),
          ),
          const SizedBox(height: 6),
          Text(caption, style: TextStyle(fontSize: 11, color: p.muted)),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.name,
    required this.percent,
    required this.amount,
    required this.onTap,
    super.key,
  });

  final Color color;
  final String name;
  final int percent;
  final BigInt amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, color: p.ink),
              ),
            ),
            Pill('$percent%'),
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: MoneyText(amount.toString(), tone: MoneyTone.expense),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.slices, required this.onTap});

  final List<ChartSlice> slices;
  final ValueChanged<ChartSlice> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final max = slices.fold<double>(
      0,
      (value, slice) =>
          slice.amount.toDouble() > value ? slice.amount.toDouble() : value,
    );
    String shortName(String name) =>
        name.length <= 9 ? name : '${name.substring(0, 8)}…';
    return BarChart(
      BarChartData(
        maxY: max == 0 ? 1 : max * 1.1,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: p.track, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 64,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  formatRupiah(value, compact: true),
                  style: TextStyle(fontSize: 10, color: p.muted),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= slices.length) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    shortName(slices[index].name),
                    style: TextStyle(fontSize: 10, color: p.muted),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => p.ink,
            getTooltipItem: (group, _, _, _) {
              final slice = slices[group.x];
              return BarTooltipItem(
                '${slice.name}\n${formatRupiah(slice.amount.toString())}',
                TextStyle(color: p.card, fontSize: 12),
              );
            },
          ),
          touchCallback: (event, response) {
            if (event is! FlTapUpEvent) return;
            final index = response?.spot?.touchedBarGroupIndex;
            if (index != null && index >= 0 && index < slices.length) {
              onTap(slices[index]);
            }
          },
        ),
        barGroups: [
          for (final (index, slice) in slices.indexed)
            BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: slice.amount.toDouble(),
                  color: _sliceColor(p, slice),
                  width: 20,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(9),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DonutChart extends StatelessWidget {
  const _DonutChart({
    required this.slices,
    required this.total,
    required this.onTap,
  });

  final List<ChartSlice> slices;
  final BigInt total;
  final ValueChanged<ChartSlice> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      alignment: Alignment.center,
      children: [
        PieChart(
          PieChartData(
            centerSpaceRadius: 64,
            sectionsSpace: slices.length > 1 ? 2 : 0,
            pieTouchData: PieTouchData(
              touchCallback: (event, response) {
                if (event is! FlTapUpEvent) return;
                final index = response?.touchedSection?.touchedSectionIndex;
                if (index != null && index >= 0 && index < slices.length) {
                  onTap(slices[index]);
                }
              },
            ),
            sections: [
              for (final slice in slices)
                PieChartSectionData(
                  value: slice.amount.toDouble(),
                  color: _sliceColor(p, slice),
                  radius: 36,
                  showTitle: false,
                ),
            ],
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Total', style: TextStyle(fontSize: 11, color: p.muted)),
            Text(
              formatRupiah(total.toString(), compact: true),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Laporan → one category: its expenses under the Laporan filter.
class ReportCategoryPage extends ConsumerWidget {
  const ReportCategoryPage({
    required this.categoryKey,
    required this.categoryName,
    required this.householdStartDay,
    this.onTransactionTap,
    this.onTransactionLongPress,
    super.key,
  });

  /// Category id, [partnerPrivateKey] or [uncategorizedKey].
  final String categoryKey;
  final String categoryName;
  final int householdStartDay;
  final ValueChanged<DisplayTransaction>? onTransactionTap;
  final ValueChanged<DisplayTransaction>? onTransactionLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(reportFilterProvider);
    final range = watchFilterRange(
      ref,
      filter,
      householdStartDay: householdStartDay,
    );
    final items = [
      for (final item in applyTransactionFilter(
        ref.watch(localTransactionsProvider).valueOrNull ?? const [],
        filter,
        range,
        ref.watch(walletTypesProvider),
      ))
        if (item.row.kind == 'EXPENSE' && reportKeyOf(item.row) == categoryKey)
          item,
    ];
    final total = items
        .where(countsAsExpense)
        .fold(BigInt.zero, (sum, item) => sum + rupiahOf(item.row.amount));
    return Scaffold(
      appBar: AppBar(title: Text(categoryName)),
      body: TransactionsTab(
        header: _TotalCard(
          title: rangeLabel(filter, range),
          amount: total,
          caption: '${items.length} transaksi · filter Laporan ikut diterapkan',
        ),
        emptyMessage: 'Tidak ada transaksi.',
        items: items,
        onTap: (item) => onTransactionTap?.call(item),
        onLongPress: (item) => onTransactionLongPress?.call(item),
        onRefresh: () async => ref.read(syncEngineProvider)?.requestSync(),
      ),
    );
  }
}
