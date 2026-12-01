import 'package:flutter/material.dart';

import '../../../core/database/app_database.dart';
import '../domain/transaction_folding.dart';
import '../../../ui/ui.dart';

enum FailedTransactionAction { edit, discard }

/// Whether the Catat form can edit [row] again (new transactions and
/// transfers; corrections and cancellations can only be discarded).
bool canResubmit(LocalTransaction row, {required Set<String> walletIds}) =>
    row.correctionOfId == null &&
    const {'INCOME', 'EXPENSE', 'TRANSFER'}.contains(row.kind) &&
    (row.kind == 'TRANSFER' || walletIds.contains(row.walletId));

/// Sheet for a change the server refused: why, then **Ubah** or **Buang**.
/// Buang asks for confirmation first. For a refused correction or
/// cancellation ([row] is its marker) only Buang is offered; the original
/// stays as it is. Returns the chosen action (null when
/// closed).
Future<FailedTransactionAction?> showFailedTransactionSheet(
  BuildContext context,
  LocalTransaction row, {
  required Set<String> walletIds,
}) async {
  final change = markerTarget(row) != null;
  final action = await BekaraSheet.show<FailedTransactionAction>(
    context,
    title: change ? 'Perubahan gagal dikirim' : 'Transaksi gagal dikirim',
    cancelLabel: 'Tutup',
    primaryLabel: canResubmit(row, walletIds: walletIds) ? 'Ubah' : null,
    onPrimary: () => FailedTransactionAction.edit,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Gagal: ${row.errorMessage ?? 'Gagal disimpan server'}'),
        const SizedBox(height: 8),
        HintBox(
          canResubmit(row, walletIds: walletIds)
              ? 'Transaksi ini belum tersimpan di server. Ubah lalu simpan '
                    'lagi, atau buang.'
              : 'Perubahan ini belum tersimpan di server. Buang lalu ulangi '
                    'dari daftar transaksi bila masih perlu.',
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(context).pop(FailedTransactionAction.discard),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Buang'),
          ),
        ),
      ],
    ),
  );
  if (action != FailedTransactionAction.discard || !context.mounted) {
    return action;
  }
  final confirmed = change
      ? await confirmDiscard(
          context,
          title: 'Buang perubahan ini?',
          message: 'Transaksi aslinya tetap seperti sekarang.',
        )
      : await confirmDiscard(context);
  return confirmed ? FailedTransactionAction.discard : null;
}

/// "Buang transaksi ini? Belum tersimpan di server."
Future<bool> confirmDiscard(
  BuildContext context, {
  String title = 'Buang transaksi ini?',
  String message = 'Belum tersimpan di server.',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Buang'),
          ),
        ],
      ),
    ) ==
    true;
