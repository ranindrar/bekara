import 'package:flutter/material.dart';

import '../../../ui/ui.dart';
import '../domain/transaction_folding.dart';

enum TransactionAction { edit, attachments, history, delete }

/// Whether Ubah/Hapus are offered for [item]: a counted Pemasukan or
/// Pengeluaran that this user may change (their own, or a household one),
/// with no refused change waiting to be discarded. Its wallet must be one of
/// [walletIds] (the cached `list_wallets`): credit card/paylater purchases
/// sit on wallets that list leaves out, and they have installments and
/// bills that an edit would not follow.
bool canEditTransaction(
  DisplayTransaction item, {
  required Set<String> walletIds,
}) {
  final row = item.row;
  return item.state != DisplayState.cancelled &&
      walletIds.contains(row.walletId) &&
      item.failedChange == null &&
      row.status == 'POSTED' &&
      const {'INCOME', 'EXPENSE'}.contains(row.kind) &&
      (row.isOwner || row.scope == 'HOUSEHOLD');
}

/// Menu for a tap on an editable transaction: Ubah, Lampiran, Lihat riwayat
/// (only for a changed one), Hapus transaksi. Returns null when closed.
Future<TransactionAction?> showTransactionActionsSheet(
  BuildContext context,
  DisplayTransaction item,
) => BekaraSheet.show<TransactionAction>(
  context,
  title: item.row.description ?? item.row.categoryName ?? 'Transaksi',
  cancelLabel: 'Tutup',
  builder: (context) {
    Widget action(TransactionAction value, IconData icon, String label) =>
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(label),
          onTap: () => Navigator.of(context).pop(value),
        );
    final danger = Theme.of(context).colorScheme.error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        action(TransactionAction.edit, Icons.edit_outlined, 'Ubah'),
        action(TransactionAction.attachments, Icons.attach_file, 'Lampiran'),
        if (item.state == DisplayState.corrected)
          action(TransactionAction.history, Icons.history, 'Lihat riwayat'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.delete_outline, color: danger),
          title: Text('Hapus transaksi', style: TextStyle(color: danger)),
          onTap: () => Navigator.of(context).pop(TransactionAction.delete),
        ),
      ],
    );
  },
);

/// "Hapus transaksi?" with an optional reason. Returns null when cancelled,
/// otherwise the reason (possibly empty).
Future<String?> confirmDeleteTransaction(BuildContext context) async {
  final reason = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => DisposeWith(
      controllers: [reason],
      child: AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Transaksi tetap terlihat dicoret dan tidak dihitung lagi.',
            ),
            TextField(
              controller: reason,
              decoration: const InputDecoration(labelText: 'Alasan (opsional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(reason.text),
            child: const Text('Hapus'),
          ),
        ],
      ),
    ),
  );
}
