import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backup/backup_service.dart';
import '../../../core/providers/core_providers.dart';
import '../../../ui/ui.dart';
import '../../cash_flow/presentation/cash_flow_page.dart';
import '../../finance/domain/finance_validation.dart';

/// Lembar "Backup dan export": salin CSV transaksi atau backup JSON.
/// Dibuka dari Pengaturan → Backup/CSV.
Future<void> showBackupSheet(BuildContext context, WidgetRef ref) async {
  final String json;
  final String csv;
  try {
    final remote = await ref.read(cashFlowServiceProvider).exportRemoteData();
    final backup = BackupService(ref.read(appDatabaseProvider));
    json = await backup.createBackup(remote);
    csv = backup.transactionsCsv(remote);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FinanceValidation.friendlyError(error))),
      );
    }
    return;
  }
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  void copied(String text) =>
      messenger.showSnackBar(SnackBar(content: Text(text)));
  await BekaraSheet.show<void>(
    context,
    title: 'Backup dan export',
    cancelLabel: 'Tutup',
    builder: (_) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HintBox(
          'Backup JSON memiliki checksum dan dapat direstore secara idempotent. CSV tidak menyertakan deskripsi transaksi private.',
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: csv));
                  copied('CSV disalin.');
                },
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text('Salin CSV'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: json));
                  copied('Backup JSON disalin.');
                },
                icon: const Icon(Icons.data_object),
                label: const Text('Salin JSON'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
