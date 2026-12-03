import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';
import '../domain/category_vocabulary.dart';
import '../domain/transaction_filter.dart';

/// Filter chips shared by the Transaksi tab and Laporan: Rentang, Kategori,
/// Dompet, Cakupan, Jenis dompet, and Reset when anything differs from the
/// default.
class TransactionFilterBar extends StatelessWidget {
  const TransactionFilterBar({
    required this.filter,
    required this.range,
    required this.categories,
    required this.wallets,
    required this.onChanged,
    super.key,
  });

  final TransactionFilter filter;

  /// Dates [filter] resolves to today.
  final DateRange range;

  /// `list_categories` rows offered by the Kategori chip, plus hidden ones
  /// (`active: false`, see `categoriesWithHidden`) listed last.
  final List<Map<String, dynamic>> categories;

  /// `list_wallets` rows offered by the Dompet chip.
  final List<Map<String, dynamic>> wallets;
  final ValueChanged<TransactionFilter> onChanged;

  String? _nameOf(List<Map<String, dynamic>> rows, String? id) {
    if (id == null) return null;
    for (final row in rows) {
      if (row['id'] == id) return '${row['name'] ?? ''}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final categoryName = _nameOf(categories, filter.categoryId);
    final walletName = _nameOf(wallets, filter.walletId);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          _Chip(
            key: const Key('filter-range'),
            icon: Icons.calendar_month,
            label: rangeLabel(filter, range),
            selected: true,
            onTap: () => _pickRange(context),
          ),
          _Chip(
            key: const Key('filter-category'),
            label: filter.categoryId == null
                ? 'Kategori'
                : (categoryName ?? 'Kategori'),
            selected: filter.categoryId != null,
            onTap: () => _pickCategory(context),
          ),
          _Chip(
            key: const Key('filter-wallet'),
            label: filter.walletId == null
                ? 'Dompet'
                : (walletName ?? 'Dompet'),
            selected: filter.walletId != null,
            onTap: () => _pickWallet(context),
          ),
          _Chip(
            key: const Key('filter-scope'),
            label: filter.scope.label,
            selected: filter.scope != ScopeFilter.all,
            onTap: () => _pickScope(context),
          ),
          _Chip(
            key: const Key('filter-wallet-type'),
            icon: Icons.payments_outlined,
            label: filter.walletType.label,
            selected: filter.walletType != WalletTypeFilter.all,
            onTap: () => _pickWalletType(context),
          ),
          if (!filter.isDefault)
            _Chip(
              key: const Key('filter-reset'),
              icon: Icons.close,
              label: 'Reset',
              selected: false,
              dropdown: false,
              onTap: () => onChanged(const TransactionFilter()),
            ),
        ],
      ),
    );
  }

  Future<void> _pickRange(BuildContext context) async {
    final choice = await _pick<RangePreset>(
      context,
      title: 'Rentang tanggal',
      options: [
        for (final preset in RangePreset.values) (preset, preset.label),
      ],
      current: filter.range,
    );
    if (choice == null || !context.mounted) return;
    final preset = choice.value;
    if (preset != RangePreset.custom) {
      onChanged(filter.copyWith(range: preset));
      return;
    }
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: DateTimeRange(start: range.start, end: range.end),
      helpText: 'Pilih rentang tanggal',
      saveText: 'Terapkan',
    );
    if (picked == null) return;
    onChanged(
      filter.copyWith(
        range: RangePreset.custom,
        customRange: DateRange(picked.start, picked.end),
      ),
    );
  }

  Future<void> _pickCategory(BuildContext context) async {
    // Hidden categories after the active ones, each group by name.
    final sorted = [...categories]
      ..sort((a, b) {
        final byHidden = (isHiddenCategory(a) ? 1 : 0).compareTo(
          isHiddenCategory(b) ? 1 : 0,
        );
        return byHidden != 0
            ? byHidden
            : '${a['name']}'.compareTo('${b['name']}');
      });
    final choice = await _pick<String?>(
      context,
      title: 'Kategori',
      options: [
        (null, 'Semua kategori'),
        for (final row in sorted)
          (row['id'] as String?, categoryPickerLabel(row)),
      ],
      current: filter.categoryId,
    );
    if (choice == null) return;
    onChanged(filter.copyWith(categoryId: () => choice.value));
  }

  Future<void> _pickWallet(BuildContext context) async {
    final choice = await _pick<String?>(
      context,
      title: 'Dompet',
      options: [
        (null, 'Semua dompet'),
        for (final row in wallets) (row['id'] as String?, '${row['name']}'),
      ],
      current: filter.walletId,
    );
    if (choice == null) return;
    onChanged(filter.copyWith(walletId: () => choice.value));
  }

  Future<void> _pickScope(BuildContext context) async {
    final choice = await _pick<ScopeFilter>(
      context,
      title: 'Cakupan',
      options: [for (final scope in ScopeFilter.values) (scope, scope.label)],
      current: filter.scope,
    );
    if (choice == null) return;
    onChanged(filter.copyWith(scope: choice.value));
  }

  Future<void> _pickWalletType(BuildContext context) async {
    final choice = await _pick<WalletTypeFilter>(
      context,
      title: 'Jenis dompet',
      options: [
        (WalletTypeFilter.all, 'Semua'),
        (WalletTypeFilter.cash, 'Tunai'),
        (WalletTypeFilter.nonCash, 'Non-tunai'),
      ],
      current: filter.walletType,
    );
    if (choice == null) return;
    onChanged(filter.copyWith(walletType: choice.value));
  }
}

/// A picked value (which may itself be null, e.g. "Semua kategori").
class _Choice<T> {
  const _Choice(this.value);
  final T value;
}

Future<_Choice<T>?> _pick<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required T current,
}) => BekaraSheet.show<_Choice<T>>(
  context,
  title: title,
  builder: (context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (value, label) in options)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label),
            trailing: value == current
                ? Icon(Icons.check, color: p.accentInk)
                : null,
            selected: value == current,
            onTap: () => Navigator.of(context).pop(_Choice<T>(value)),
          ),
      ],
    );
  },
);

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.dropdown = true,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool dropdown;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = BorderRadius.circular(p.radiusPill);
    final color = selected ? p.accentInk : p.ink;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? p.soft : p.card,
            borderRadius: r,
            border: selected ? Border.all(color: p.accent, width: 1.5) : null,
            boxShadow: selected ? null : p.shadowCard,
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: r,
            child: InkWell(
              borderRadius: r,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 18, color: color),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      if (dropdown)
                        Icon(Icons.arrow_drop_down, size: 18, color: color),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
