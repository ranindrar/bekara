import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';
import '../domain/range_summary.dart';
import '../domain/transaction_filter.dart';
import '../domain/transaction_folding.dart';
import 'transactions_tab.dart';

IconData walletIcon(String walletType) => switch (walletType) {
  'BANK_ACCOUNT' => Icons.account_balance,
  'CASH' => Icons.payments,
  'E_WALLET' => Icons.phone_iphone,
  'SAVING' => Icons.savings,
  _ => Icons.account_balance_wallet,
};

/// Rentang yang bisa dipilih di Beranda.
const homeRanges = [
  RangePreset.thisPeriod,
  RangePreset.lastPeriod,
  RangePreset.last3Months,
  RangePreset.thisYear,
];

String _rangeName(RangePreset r) => switch (r) {
  RangePreset.last3Months => '3 bulan',
  _ => r.label,
};

class DashboardTab extends StatefulWidget {
  const DashboardTab({
    super.key,
    required this.displayName,
    required this.householdName,
    required this.dashboard,
    required this.wallets,
    required this.onRecord,
    required this.onTransfer,
    required this.onBills,
    this.onAddWallet,
    this.onWallets,
    this.onSeeAllTransactions,
    this.onTransactionTap,
    this.onTransactionLongPress,
    this.transactions,
    this.householdStartDay = 1,
    this.personalStartDay,
    this.today,
    this.currentUserId,
    this.header,
  });

  final String displayName;
  final String householdName;
  final Map<String, dynamic> dashboard;
  final List<Map<String, dynamic>> wallets;
  final VoidCallback onRecord;
  final VoidCallback onTransfer;
  final VoidCallback onBills;

  /// Membuka sheet "Tambah dompet"; null menyembunyikan tombol dan kartu.
  final VoidCallback? onAddWallet;

  /// Tautan "Lihat semua" dompet.
  final VoidCallback? onWallets;
  final VoidCallback? onSeeAllTransactions;
  final ValueChanged<DisplayTransaction>? onTransactionTap;
  final ValueChanged<DisplayTransaction>? onTransactionLongPress;

  /// Transaksi lokal (sudah dilipat). Null/kosong: angka Keluar/Masuk memakai
  /// ringkasan server.
  final List<DisplayTransaction>? transactions;
  final int householdStartDay;
  final int? personalStartDay;

  /// Untuk tes; bawaan `DateTime.now()`.
  final DateTime? today;
  final String? currentUserId;

  /// Shown at the top (sync status).
  final Widget? header;

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  RangePreset _range = RangePreset.thisPeriod;

  String _walletLabel(Map<String, dynamic> w) {
    if (w['isShared'] == true) return 'Bersama';
    // Same wording as the Dompet tab.
    if (w['ownerId'] != widget.currentUserId) return 'Milik pasangan';
    return 'Pribadi';
  }

  DateRange _resolve(RangePreset preset) => resolveFilterRange(
    TransactionFilter(range: preset),
    today: widget.today ?? DateTime.now(),
    householdStartDay: widget.householdStartDay,
    personalStartDay: widget.personalStartDay ?? widget.householdStartDay,
  );

  Widget? _delta(BigInt now, BigInt before, {required bool upIsBad}) {
    if (before <= BigInt.zero) return null;
    final pct = ((now - before).toDouble() / before.toDouble() * 100).round();
    final bad = upIsBad ? pct > 0 : pct < 0;
    return Pill(
      '${pct > 0 ? '+' : ''}$pct% vs periode lalu',
      kind: pct == 0
          ? PillKind.neutral
          : bad
          ? PillKind.bad
          : PillKind.good,
      icon: pct == 0
          ? null
          : pct > 0
          ? Icons.arrow_upward
          : Icons.arrow_downward,
    );
  }

  BigInt _serverAmount(Object? value) =>
      BigInt.tryParse('$value'.split('.').first) ?? BigInt.zero;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final local = widget.transactions;
    final hasLocal = local != null && local.isNotEmpty;
    final summary = hasLocal
        ? summarizeRange(local, _resolve(_range))
        : RangeSummary(
            expense: _serverAmount(widget.dashboard['monthlyExpense']),
            income: _serverAmount(widget.dashboard['monthlyIncome']),
          );
    final previous = hasLocal && _range == RangePreset.thisPeriod
        ? summarizeRange(local, _resolve(RangePreset.lastPeriod))
        : null;
    final net = summary.net;
    final recent = (local ?? const <DisplayTransaction>[]).take(5).toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ?widget.header,
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Halo, ${widget.displayName}!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              if (widget.householdName.isNotEmpty)
                Text(
                  widget.householdName,
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
            ],
          ),
        ),
        HeroCard(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          title: 'Total saldo',
          amount: widget.dashboard['totalBalance'],
          pill: Pill(
            '${formatRupiah(net.abs().toString(), compact: true)} selisih'
            ' · ${_rangeName(_range).toLowerCase()}',
            kind: net >= BigInt.zero ? PillKind.good : PillKind.bad,
            icon: net >= BigInt.zero
                ? Icons.arrow_upward
                : Icons.arrow_downward,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedPills<RangePreset>(
            value: _range,
            options: [for (final r in homeRanges) PillOption(r, _rangeName(r))],
            onChanged: (r) => setState(() => _range = r),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: StatPair(
            expense: summary.expense.toString(),
            income: summary.income.toString(),
            expenseDelta: previous == null
                ? null
                : _delta(summary.expense, previous.expense, upIsBad: true),
            incomeDelta: previous == null
                ? null
                : _delta(summary.income, previous.income, upIsBad: false),
          ),
        ),
        ActionTiles(
          actions: [
            QuickAction(
              icon: Icons.add_circle_outline,
              label: 'Catat',
              onTap: widget.onRecord,
            ),
            QuickAction(
              icon: Icons.swap_horiz,
              label: 'Transfer',
              onTap: widget.onTransfer,
            ),
            QuickAction(
              icon: Icons.event_repeat,
              label: 'Tagihan',
              onTap: widget.onBills,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Dompet kita',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
              ),
              Flexible(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    if (widget.onAddWallet != null)
                      TextButton.icon(
                        onPressed: widget.onAddWallet,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Tambah'),
                      ),
                    if (widget.onWallets != null)
                      TextButton(
                        onPressed: widget.onWallets,
                        child: const Text('Lihat semua'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 128,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final w in widget.wallets) ...[
                WalletCard(
                  name: '${w['name']}',
                  type: '${w['walletType']}',
                  balance: w['balance'],
                  icon: walletIcon('${w['walletType']}'),
                  subtitle: _walletLabel(w),
                  onTap: widget.onWallets,
                ),
                const SizedBox(width: 12),
              ],
              if (widget.onAddWallet != null)
                WalletCard.add(onTap: widget.onAddWallet),
            ],
          ),
        ),
        if (local != null) ...[
          SectionHeader(
            'Transaksi terakhir',
            action: widget.onSeeAllTransactions == null
                ? null
                : TextButton(
                    onPressed: widget.onSeeAllTransactions,
                    child: const Text('Lihat semua'),
                  ),
          ),
          if (recent.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Belum ada transaksi.',
                style: TextStyle(color: p.muted, fontSize: 13),
              ),
            ),
          for (final item in recent)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TransactionRow(
                item: item,
                onTap: widget.onTransactionTap == null
                    ? null
                    : () => widget.onTransactionTap!(item),
                onLongPress: widget.onTransactionLongPress == null
                    ? null
                    : () => widget.onTransactionLongPress!(item),
              ),
            ),
        ],
      ],
    );
  }
}
