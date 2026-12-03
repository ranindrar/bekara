import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../finance/presentation/filter_providers.dart';
import '../../settings/presentation/period_settings_page.dart';
import '../domain/cash_flow_rules.dart';
import '../domain/period_scope.dart';
import 'cash_flow_page.dart';
import 'cash_flow_period_providers.dart';

/// Sheet "Pilih periode": cakupan, periode ini + 3 periode lalu, dan tautan
/// ke pengaturan tanggal gajian.
Future<void> showPeriodPickerSheet(BuildContext context) =>
    BekaraSheet.show<void>(
      context,
      title: 'Pilih periode',
      cancelLabel: 'Tutup',
      builder: (_) => const _PickerBody(),
    );

class _PickerBody extends ConsumerWidget {
  const _PickerBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final scope = ref.watch(cashFlowScopeProvider);
    final selected = ref.watch(selectedPeriodIndexProvider);
    final today = ref.watch(filterClockProvider)();
    final data = ref.watch(cashFlowDataProvider).valueOrNull;
    final periods = data == null
        ? const <Map<String, dynamic>>[]
        : cashFlowPeriodsFor(
            data['periods'] as List<Map<String, dynamic>>,
            scope,
            today,
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedPills<PeriodScope>(
          value: scope,
          options: [for (final s in PeriodScope.values) PillOption(s, s.label)],
          onChanged: (s) {
            ref.read(cashFlowScopeProvider.notifier).state = s;
            ref.read(selectedPeriodIndexProvider.notifier).state = 0;
          },
        ),
        const SizedBox(height: 8),
        if (periods.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Belum ada periode ${scope.label.toLowerCase()}.',
              style: TextStyle(color: p.muted),
            ),
          ),
        for (var i = 0; i < periods.length; i++)
          _PeriodRow(
            period: periods[i],
            today: today,
            selected: i == selected,
            onTap: () {
              ref.read(selectedPeriodIndexProvider.notifier).state = i;
              Navigator.of(context).pop();
            },
          ),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: () {
            final navigator = Navigator.of(context);
            navigator.pop();
            navigator.push(
              MaterialPageRoute<void>(
                builder: (_) => PeriodSettingsPage(initialScope: scope),
              ),
            );
          },
          icon: const Icon(Icons.event_repeat),
          label: const Text('Ubah tanggal gajian di Pengaturan'),
        ),
      ],
    );
  }
}

class _PeriodRow extends StatelessWidget {
  const _PeriodRow({
    required this.period,
    required this.today,
    required this.selected,
    required this.onTap,
  });

  final Map<String, dynamic> period;
  final DateTime today;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final start = DateTime.parse('${period['startDate']}');
    final end = DateTime.parse('${period['endDate']}');
    final current = !today.isBefore(start) && !today.isAfter(end);
    final left = CashFlowRules.remainingCalendarDays(today, end);
    final subtitle = current
        ? 'Periode ini · sisa $left hari'
        : 'Keluar ${formatRupiah(periodSummaryValue(period, 'expense'), compact: true)}'
              ' · Masuk ${formatRupiah(periodSummaryValue(period, 'income'), compact: true)}';
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(p.radiusChip),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${shortRange(start, end)} ${end.year}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: p.ink,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 12, color: p.muted),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected ? p.accentStrong : p.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
