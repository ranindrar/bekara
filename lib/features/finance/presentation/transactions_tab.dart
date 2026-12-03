import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/database/app_database.dart';
import '../../../ui/ui.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';
import '../domain/category_tone.dart';
import '../domain/range_summary.dart';
import '../domain/transaction_folding.dart';
import '../domain/transaction_grouping.dart';

IconData kindIcon(String? kind) => switch (kind) {
  'INCOME' => Icons.south_west,
  'TRANSFER' => Icons.swap_horiz,
  'REVERSAL' => Icons.undo,
  'BILL_PAYMENT' => Icons.credit_score,
  _ => Icons.north_east,
};

/// A local row in the map shape the title/subtitle/tone helpers read.
Map<String, dynamic> transactionMapOf(LocalTransaction row) => {
  'id': transactionKey(row),
  'transaction_date': _day(row.transactionDate),
  'kind': row.kind,
  'scope': row.scope,
  'status': row.status,
  'description': row.description,
  'category_name': row.categoryName,
  'amount': row.amount,
  'direction': row.direction,
  'wallet_name': row.walletName,
  'counterpart_name': row.counterpartName,
  'counterpart_wallet_name': row.counterpartWalletName,
  'is_owner': row.isOwner,
};

String _day(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

/// Tab Transaksi: folded local rows grouped by day.
class TransactionsTab extends StatelessWidget {
  const TransactionsTab({
    required this.items,
    required this.onTap,
    required this.onLongPress,
    required this.onRefresh,
    this.header,
    this.emptyMessage = 'Belum ada transaksi.',
    super.key,
  });

  final List<DisplayTransaction> items;
  final ValueChanged<DisplayTransaction> onTap;
  final ValueChanged<DisplayTransaction> onLongPress;
  final Future<void> Function() onRefresh;

  /// Shown above the list (sync status, banners).
  final Widget? header;

  /// Shown when [items] is empty.
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final days = groupByDay(items, (item) => item.row.transactionDate);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ?header,
          if (items.isEmpty)
            EmptyState(icon: Icons.receipt_long, message: emptyMessage),
          for (final day in days) ...[
            _DayHeader(
              label: day.label,
              net: summarizeRange(day.items, DateRange(day.date, day.date)).net,
            ),
            for (final item in day.items)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TransactionRow(
                  item: item,
                  onTap: () => onTap(item),
                  onLongPress: () => onLongPress(item),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Header hari: tanggal di kiri, total hari (Masuk - Keluar) di kanan.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.net});

  final String label;
  final BigInt net;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: p.muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (net != BigInt.zero)
            Text(
              '${net > BigInt.zero ? '+' : '-'}'
              '${formatRupiah(net.abs().toString(), compact: true)}',
              style: TextStyle(
                color: p.muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class TransactionRow extends StatelessWidget {
  const TransactionRow({
    required this.item,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final DisplayTransaction item;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = item.row;
    final map = transactionMapOf(row);
    final cancelled = item.state == DisplayState.cancelled;
    final corrected = item.state == DisplayState.corrected;
    final tone = cancelled
        ? MoneyTone.neutral
        : switch (transactionTone(map)) {
            TransactionTone.income => MoneyTone.income,
            TransactionTone.expense => MoneyTone.expense,
            TransactionTone.neutral => MoneyTone.neutral,
          };
    final chipTone = cancelled || row.kind == 'TRANSFER'
        ? ChipTone.neutral
        : toneForCategory(row.categoryName ?? transactionTitle(map));
    final wallet = transactionSubtitle(map);
    final subtitle = [
      ?wallet,
      if (corrected || cancelled) 'lihat riwayat',
    ].join(' · ');
    final strike = cancelled
        ? const TextStyle(decoration: TextDecoration.lineThrough)
        : const TextStyle();
    return BekaraCard(
      radius: 18,
      padding: EdgeInsets.zero,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconTile(kindIcon(row.kind), tone: chipTone, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              transactionTitle(map),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: strike.copyWith(
                                fontWeight: FontWeight.w800,
                                color: cancelled ? p.muted : p.ink,
                              ),
                            ),
                          ),
                          if (corrected)
                            const _Tag('Dikoreksi', kind: PillKind.accent),
                          if (cancelled)
                            const _Tag('Dibatalkan', kind: PillKind.bad),
                        ],
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.muted, fontSize: 12),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                MoneyText(
                  row.amount,
                  tone: tone,
                  style: cancelled
                      ? TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: p.muted,
                        )
                      : null,
                ),
              ],
            ),
            if (row.syncState == 'PENDING')
              _SyncNote(
                icon: Icons.hourglass_bottom,
                text: 'Belum terkirim',
                color: p.muted,
              ),
            if (row.syncState == 'FAILED')
              _SyncNote(
                icon: Icons.warning_amber,
                text: 'Gagal: ${row.errorMessage ?? 'Gagal disimpan server'}',
                color: p.expense,
              ),
            if (item.failedChange case final change?)
              _SyncNote(
                icon: Icons.warning_amber,
                text:
                    '${change.kind == 'REVERSAL' ? 'Pembatalan' : 'Koreksi'} '
                    'gagal: ${change.errorMessage ?? 'Gagal disimpan server'}',
                color: p.expense,
              ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, {required this.kind});
  final String label;
  final PillKind kind;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Pill(label, kind: kind),
  );
}

class _SyncNote extends StatelessWidget {
  const _SyncNote({
    required this.icon,
    required this.text,
    required this.color,
  });
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, left: 52),
    child: Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Riwayat of a corrected or cancelled transaction: the current value, then
/// each older value with the reason it was changed.
Future<void> showTransactionHistorySheet(
  BuildContext context,
  DisplayTransaction item, {
  VoidCallback? onAttachments,
}) {
  final row = item.row;
  final cancelled = item.state == DisplayState.cancelled;
  String values(LocalTransaction value) => [
    formatRupiah(value.amount),
    if (value.description case final text? when text.trim().isNotEmpty) text,
  ].join(' · ');
  String? reasonFor(LocalTransaction value) =>
      item.reversals[transactionKey(value)]?.description;

  return BekaraSheet.show<void>(
    context,
    title: 'Riwayat transaksi',
    cancelLabel: 'Tutup',
    builder: (context) {
      final p = context.palette;
      Widget step(String title, List<String> lines, {Color? dot}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 5, right: 10),
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: dot ?? p.accent,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w800, color: p.ink),
                  ),
                  for (final line in lines)
                    Text(line, style: TextStyle(fontSize: 12, color: p.muted)),
                ],
              ),
            ),
          ],
        ),
      );

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TransactionRow(item: item),
          const SizedBox(height: 12),
          if (cancelled)
            step('Dibatalkan', [
              'Nilai: ${values(row)}',
              if (reasonFor(row) case final reason?) 'Alasan: $reason',
            ], dot: p.expense)
          else
            step(item.history.isEmpty ? 'Nilai sekarang' : 'Nilai terbaru', [
              values(row),
              if (row.syncState != 'SYNCED') 'Belum terkirim',
            ]),
          for (final older in item.history)
            step('Nilai lama', [
              values(older),
              if (reasonFor(older) case final reason?) 'Alasan: $reason',
            ], dot: p.muted),
          const HintBox(
            'Transaksi asli tidak dihapus. Daftar transaksi hanya menampilkan '
            'nilai terbaru; riwayat lengkap ada di sini.',
          ),
          if (onAttachments != null && row.serverId != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  onAttachments();
                },
                icon: const Icon(Icons.attach_file),
                label: const Text('Lampiran'),
              ),
            ),
        ],
      );
    },
  );
}
