import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../auth/domain/auth_errors.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';
import '../../cash_flow/domain/period_scope.dart';
import '../../cash_flow/presentation/cash_flow_page.dart';
import '../../finance/presentation/filter_providers.dart';
import '../../household/presentation/household_gate.dart';

/// "Periode & tanggal gajian": hari mulai periode keluarga dan pribadi.
class PeriodSettingsPage extends ConsumerStatefulWidget {
  const PeriodSettingsPage({
    super.key,
    this.initialScope = PeriodScope.household,
  });

  final PeriodScope initialScope;

  @override
  ConsumerState<PeriodSettingsPage> createState() => _PeriodSettingsPageState();
}

class _PeriodSettingsPageState extends ConsumerState<PeriodSettingsPage> {
  late PeriodScope _scope = widget.initialScope;
  final _picked = <PeriodScope, int>{};

  /// Hari yang baru disimpan di halaman ini (sebelum data server dimuat ulang).
  final _saved = <PeriodScope, int>{};
  bool _saving = false;
  String? _error;

  static const _fallbackDay = 25;

  int _householdDay() =>
      _saved[PeriodScope.household] ??
      ref.watch(householdContextProvider).valueOrNull?.reportingStartDay ??
      _fallbackDay;

  int _savedDay(PeriodScope scope) => scope == PeriodScope.household
      ? _householdDay()
      : _saved[PeriodScope.personal] ??
            ref.watch(personalStartDayProvider).valueOrNull ??
            _householdDay();

  Future<void> _save(int day) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_scope == PeriodScope.household) {
        await ref
            .read(householdServiceProvider)
            .setHouseholdPeriodStartDay(day);
        ref.invalidate(householdContextProvider);
      } else {
        await ref.read(cashFlowServiceProvider).setPersonalStartDay(day);
        ref.invalidate(personalStartDayProvider);
      }
      // Cash Flow menyimpan periode; sudah berubah.
      ref.read(cashFlowRefreshProvider.notifier).state++;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = isNetworkError(e)
            ? noConnectionMessage
            : 'Gagal menyimpan, coba lagi';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved[_scope] = day;
      _picked.remove(_scope);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Tanggal mulai ${_scope.label.toLowerCase()}: $day, '
          'berlaku periode berikutnya.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final saved = _savedDay(_scope);
    final day = _picked[_scope] ?? saved;
    final changed = day != saved;
    final online = ref.watch(cashFlowOnlineProvider).valueOrNull ?? true;
    final today = ref.watch(filterClockProvider)();
    final current = CashFlowRules.periodFor(today, saved);
    final next = CashFlowRules.nextPeriodAfter(current, day);
    final household = ref.watch(householdContextProvider).valueOrNull;
    final totalDays = current.end.difference(current.start).inDays + 1;
    final elapsed = (today.difference(current.start).inDays + 1) / totalDays;

    final changedBy = household?.periodStartDayChangedBy;
    final changedAt = household?.periodStartDayChangedAt;
    final history = _scope == PeriodScope.personal
        ? 'Hanya kamu yang bisa mengubahnya.'
        : changedBy != null && changedAt != null
        ? 'Terakhir diubah oleh $changedBy, ${longDate(changedAt.toLocal())}. '
              'Bisa diubah kamu atau pasangan.'
        : 'Bisa diubah kamu atau pasangan.';

    final canSave = changed && online && !_saving;
    return Scaffold(
      appBar: AppBar(title: const Text('Periode & tanggal gajian')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SegmentedPills<PeriodScope>(
            value: _scope,
            options: [
              for (final s in PeriodScope.values) PillOption(s, s.label),
            ],
            onChanged: (s) => setState(() {
              _scope = s;
              _error = null;
            }),
          ),
          const SizedBox(height: 14),
          BekaraCard(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Periode dimulai setiap tanggal',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _DayGrid(
                  saved: saved,
                  selected: day,
                  onPick: (d) => setState(() => _picked[_scope] = d),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Text(
                    '* Pada bulan yang lebih pendek, periode mulai di hari '
                    'terakhir bulan itu.',
                    style: TextStyle(fontSize: 11, color: p.muted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          BekaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pratinjau',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 8),
                PeriodBar(
                  start: current.start,
                  end: current.end,
                  today: today,
                  fill: elapsed,
                ),
                const SizedBox(height: 6),
                Text(
                  'Sekarang: ${shortRange(current.start, current.end)} '
                  '${current.end.year}',
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Pill('Berikutnya', kind: PillKind.good),
                    Text(
                      '${shortRange(next.start, next.end)} ${next.end.year}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                    if (changed)
                      Pill('tanggal baru $day', kind: PillKind.accent),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          HintBox(
            'Berlaku mulai periode berikutnya. Periode yang sedang berjalan '
            'dan budget tidak berubah. $history',
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: TextStyle(color: p.error)),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: canSave ? () => _save(day) : null,
            child: Text(
              !online
                  ? 'Butuh koneksi internet'
                  : _saving
                  ? 'Menyimpan...'
                  : 'Simpan',
            ),
          ),
        ],
      ),
    );
  }
}

class _DayGrid extends StatelessWidget {
  const _DayGrid({
    required this.saved,
    required this.selected,
    required this.onPick,
  });

  final int saved;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var d = 1; d <= 31; d++)
          Semantics(
            button: true,
            selected: d == selected,
            label: 'Tanggal $d${d == saved ? ', tersimpan' : ''}',
            excludeSemantics: true,
            child: InkResponse(
              key: Key('period-day-$d'),
              onTap: () => onPick(d),
              child: Center(
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: d == selected ? p.accentStrong : null,
                    border: d == saved
                        ? Border.all(color: p.accentStrong, width: 2)
                        : null,
                  ),
                  child: Text(
                    d > 28 ? '$d*' : '$d',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: d == selected ? onPrimary : p.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
