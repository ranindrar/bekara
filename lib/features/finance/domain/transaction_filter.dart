import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';
import 'transaction_folding.dart';

/// Date range choices of the filter bar.
enum RangePreset {
  thisPeriod('Periode ini'),
  lastPeriod('Periode lalu'),
  thisMonth('Bulan ini'),
  last3Months('3 bulan terakhir'),
  thisYear('Tahun ini'),
  custom('Kustom');

  const RangePreset(this.label);
  final String label;
}

/// "Jenis dompet": Tunai = wallet type `CASH`, Non-tunai = everything else.
enum WalletTypeFilter {
  all('Jenis dompet'),
  cash('Tunai'),
  nonCash('Non-tunai');

  const WalletTypeFilter(this.label);
  final String label;
}

/// "Cakupan" of a transaction.
enum ScopeFilter {
  all('Pribadi & Keluarga'),
  personal('Pribadi'),
  household('Keluarga');

  const ScopeFilter(this.label);
  final String label;
}

/// What the Transaksi tab and Laporan show. Immutable; the default is
/// "Periode ini" with every other filter off.
class TransactionFilter {
  const TransactionFilter({
    this.range = RangePreset.thisPeriod,
    this.customRange,
    this.categoryId,
    this.walletId,
    this.walletType = WalletTypeFilter.all,
    this.scope = ScopeFilter.all,
  });

  final RangePreset range;

  /// Used when [range] is [RangePreset.custom].
  final DateRange? customRange;
  final String? categoryId;
  final String? walletId;
  final WalletTypeFilter walletType;
  final ScopeFilter scope;

  bool get isDefault =>
      range == RangePreset.thisPeriod &&
      categoryId == null &&
      walletId == null &&
      walletType == WalletTypeFilter.all &&
      scope == ScopeFilter.all;

  TransactionFilter copyWith({
    RangePreset? range,
    DateRange? customRange,
    String? Function()? categoryId,
    String? Function()? walletId,
    WalletTypeFilter? walletType,
    ScopeFilter? scope,
  }) => TransactionFilter(
    range: range ?? this.range,
    customRange: customRange ?? this.customRange,
    categoryId: categoryId == null ? this.categoryId : categoryId(),
    walletId: walletId == null ? this.walletId : walletId(),
    walletType: walletType ?? this.walletType,
    scope: scope ?? this.scope,
  );
}

DateTime dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

/// The dates [filter] covers on [today]. "Periode ini"/"Periode lalu" use the
/// household start day, or the personal one when only Pribadi is shown.
DateRange resolveFilterRange(
  TransactionFilter filter, {
  required DateTime today,
  required int householdStartDay,
  required int personalStartDay,
}) {
  final date = dayOf(today);
  final startDay = filter.scope == ScopeFilter.personal
      ? personalStartDay
      : householdStartDay;
  final current = CashFlowRules.periodFor(date, startDay);
  switch (filter.range) {
    case RangePreset.thisPeriod:
      return current;
    case RangePreset.lastPeriod:
      return CashFlowRules.periodFor(
        current.start.subtract(const Duration(days: 1)),
        startDay,
      );
    case RangePreset.thisMonth:
      return DateRange(
        DateTime(date.year, date.month),
        DateTime(date.year, date.month + 1, 0),
      );
    case RangePreset.last3Months:
      return DateRange(
        DateTime(date.year, date.month - 2),
        DateTime(date.year, date.month + 1, 0),
      );
    case RangePreset.thisYear:
      return DateRange(DateTime(date.year), DateTime(date.year, 12, 31));
    case RangePreset.custom:
      final custom = filter.customRange;
      if (custom == null) return current;
      return DateRange(dayOf(custom.start), dayOf(custom.end));
  }
}

/// "25 Okt – 24 Nov" (years shown when the range is not within one year).
String formatRangeDates(DateRange range) {
  final sameYear = range.start.year == range.end.year;
  final short = DateFormat('d MMM', 'id_ID');
  final long = DateFormat('d MMM yyyy', 'id_ID');
  return '${(sameYear ? short : long).format(range.start)} – '
      '${(sameYear ? short : long).format(range.end)}';
}

/// Chip/hero label: "Periode ini · 25 Okt – 24 Nov".
String rangeLabel(TransactionFilter filter, DateRange range) =>
    filter.range == RangePreset.custom
    ? formatRangeDates(range)
    : '${filter.range.label} · ${formatRangeDates(range)}';

/// The partner's private transaction: amount and date only (no category,
/// wallet or description).
bool isPartnerSummary(LocalTransaction row) =>
    !row.isOwner && row.privacy != 'HOUSEHOLD_VISIBLE';

/// Rows of [items] that [filter] keeps within [range]. [walletTypes] maps
/// wallet id → `walletType`; a wallet missing there (e.g. credit) counts as
/// Non-tunai. A transfer matches through either of its wallets.
List<DisplayTransaction> applyTransactionFilter(
  List<DisplayTransaction> items,
  TransactionFilter filter,
  DateRange range,
  Map<String, String> walletTypes,
) {
  final start = dayOf(range.start);
  final end = dayOf(range.end);
  bool matches(LocalTransaction row) {
    final date = dayOf(row.transactionDate);
    if (date.isBefore(start) || date.isAfter(end)) return false;
    switch (filter.scope) {
      case ScopeFilter.all:
        break;
      case ScopeFilter.personal:
        if (row.scope != 'PRIVATE') return false;
      case ScopeFilter.household:
        if (row.scope != 'HOUSEHOLD') return false;
    }
    if (filter.categoryId case final category?) {
      if (row.categoryId != category) return false;
    }
    final wallets = [
      ?row.walletId,
      if (row.kind == 'TRANSFER') ?row.counterpartWalletId,
    ];
    if (filter.walletId case final wallet?) {
      if (!wallets.contains(wallet)) return false;
    }
    if (filter.walletType != WalletTypeFilter.all) {
      final wantCash = filter.walletType == WalletTypeFilter.cash;
      final any = wallets.any((id) => (walletTypes[id] == 'CASH') == wantCash);
      if (!any) return false;
    }
    return true;
  }

  return [
    for (final item in items)
      if (matches(item.row)) item,
  ];
}
