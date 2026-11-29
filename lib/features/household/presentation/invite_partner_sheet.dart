import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../ui/ui.dart';
import 'household_gate.dart';

/// Lets the household owner create a one-time invitation code for a partner.
Future<void> showInvitePartnerSheet(BuildContext context, WidgetRef ref) async {
  final email = TextEditingController();
  final error = SheetError();
  final invitation = await BekaraSheet.show<Map<String, dynamic>>(
    context,
    title: 'Undang pasangan',
    subtitle: 'Pasangan bergabung dengan kode undangan.',
    primaryLabel: 'Buat undangan',
    onPrimary: () async {
      try {
        return await ref
            .read(householdServiceProvider)
            .createInvitation(email.text);
      } catch (_) {
        const message = 'Undangan gagal dibuat.';
        if (!error.show(message) && context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text(message)));
        }
        return null;
      }
    },
    builder: (_) => DisposeWith(
      controllers: [email],
      child: StatefulBuilder(
        builder: (context, setSheetState) {
          error.bind(context, setSheetState);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email pasangan'),
              ),
              SheetErrorText(error.message),
            ],
          );
        },
      ),
    ),
  );
  if (invitation == null || !context.mounted) return;
  await BekaraSheet.show<bool>(
    context,
    title: 'Kode undangan dibuat',
    cancelLabel: 'Selesai',
    builder: (_) => SelectableText(
      'Bagikan kode berikut kepada ${invitation['email']}:\n\n${invitation['token']}\n\nKode berlaku selama 7 hari.',
    ),
  );
}
