import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../../core/database/local_data_owner.dart';
import '../../../core/providers/core_providers.dart';
import '../../../ui/ui.dart';
import '../../auth/domain/auth_errors.dart';
import '../../auth/domain/password_rules.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../cash_flow/presentation/cash_flow_page.dart';
import '../../household/presentation/household_gate.dart';
import '../domain/profile_rules.dart';

String _saveErrorMessage(Object error) =>
    isNetworkError(error) ? noConnectionMessage : 'Gagal menyimpan, coba lagi';

void _snack(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// "Ubah nama": 2–80 characters, saved with `update_my_profile`.
Future<void> showEditNameSheet(
  BuildContext context,
  WidgetRef ref,
  String currentName,
) async {
  final name = TextEditingController(text: currentName);
  final error = SheetError();
  final saved = await BekaraSheet.show<bool>(
    context,
    title: 'Ubah nama',
    subtitle: 'Nama tampil di Beranda dan terlihat oleh pasangan.',
    primaryLabel: 'Simpan',
    onPrimary: () async {
      final invalid = validateDisplayName(name.text);
      if (invalid != null) {
        error.show(invalid);
        return null;
      }
      try {
        await ref
            .read(householdServiceProvider)
            .updateMyProfile(name.text.trim());
      } catch (e) {
        error.show(_saveErrorMessage(e));
        return null;
      }
      // Reloads get_my_context: Beranda greeting and this page follow.
      ref.invalidate(householdContextProvider);
      return true;
    },
    builder: (_) => DisposeWith(
      controllers: [name],
      child: StatefulBuilder(
        builder: (context, setSheetState) {
          error.bind(context, setSheetState);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                maxLength: maxDisplayNameLength,
                decoration: const InputDecoration(labelText: 'Nama'),
              ),
              SheetErrorText(error.message),
            ],
          );
        },
      ),
    ),
  );
  if (saved == true && context.mounted) _snack(context, 'Nama disimpan.');
}

/// "Ganti kata sandi": checks the current password by signing in again, then
/// sets the new one. The user stays signed in.
Future<void> showChangePasswordSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final current = TextEditingController();
  final next = TextEditingController();
  final repeat = TextEditingController();
  final error = SheetError();
  final changed = await BekaraSheet.show<bool>(
    context,
    title: 'Ganti kata sandi',
    subtitle: 'Kamu tetap masuk di HP ini setelah kata sandi diganti.',
    primaryLabel: 'Ganti kata sandi',
    onPrimary: () async {
      final invalid = validateNewPassword(
        next.text,
        repeat.text,
        current: current.text,
      );
      if (invalid != null) {
        error.show(invalid);
        return null;
      }
      final auth = ref.read(authServiceProvider);
      final email = auth?.currentEmail;
      if (auth == null || email == null) {
        error.show(genericErrorMessage);
        return null;
      }
      try {
        await auth.reauthenticate(email, current.text);
      } catch (e) {
        error.show(
          e is AuthException && e.code == 'invalid_credentials'
              ? 'Kata sandi saat ini salah'
              : authErrorMessage(e),
        );
        return null;
      }
      try {
        await auth.updatePassword(next.text);
      } catch (e) {
        error.show(authErrorMessage(e));
        return null;
      }
      return true;
    },
    builder: (_) => DisposeWith(
      controllers: [current, next, repeat],
      child: StatefulBuilder(
        builder: (context, setSheetState) {
          error.bind(context, setSheetState);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: current,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Kata sandi saat ini',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: next,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Kata sandi baru',
                  helperText: 'Minimal $minPasswordLength karakter',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: repeat,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Ulangi kata sandi baru',
                ),
              ),
              SheetErrorText(error.message),
            ],
          );
        },
      ),
    ),
  );
  if (changed == true && context.mounted) {
    _snack(context, 'Kata sandi diganti.');
  }
}

/// "Awal periode keluarga": editable by every active member; applies from the
/// next period.
Future<void> showHouseholdPeriodSheet(
  BuildContext context,
  WidgetRef ref,
  int currentDay,
) async {
  var day = currentDay;
  final error = SheetError();
  final saved = await BekaraSheet.show<int>(
    context,
    title: 'Awal periode keluarga',
    subtitle: 'Bisa diubah oleh kamu atau pasangan.',
    primaryLabel: 'Simpan',
    onPrimary: () async {
      try {
        await ref
            .read(householdServiceProvider)
            .setHouseholdPeriodStartDay(day);
      } catch (e) {
        error.show(_saveErrorMessage(e));
        return null;
      }
      ref.invalidate(householdContextProvider);
      // Cash Flow caches its periods; they changed.
      ref.read(cashFlowRefreshProvider.notifier).state++;
      return day;
    },
    builder: (_) => StatefulBuilder(
      builder: (context, setSheetState) {
        error.bind(context, setSheetState);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<int>(
              key: const Key('household-period-day'),
              initialValue: day,
              decoration: const InputDecoration(labelText: 'Tanggal mulai'),
              items: [
                for (var value = 1; value <= 31; value++)
                  DropdownMenuItem(value: value, child: Text('Tanggal $value')),
              ],
              onChanged: (value) =>
                  setSheetState(() => day = value ?? currentDay),
            ),
            const SizedBox(height: 12),
            const HintBox(
              'Berlaku mulai periode berikutnya. Periode yang sedang berjalan '
              'tetap sampai tanggal akhirnya.',
            ),
            const SizedBox(height: 8),
            Text(
              'Periode pribadi yang sudah kamu atur sendiri di Cash Flow '
              'tidak ikut berubah.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            SheetErrorText(error.message),
          ],
        );
      },
    ),
  );
  if (saved != null && context.mounted) {
    _snack(
      context,
      'Awal periode keluarga: tanggal $saved, berlaku periode berikutnya.',
    );
  }
}

/// "Tinggalkan keluarga ini": only offered while the household has no
/// transactions (e.g. a partner who made their own household by mistake and
/// wants to enter the invite code instead).
Future<void> confirmLeaveHousehold(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Tinggalkan keluarga?'),
      content: const Text(
        'Kamu keluar dari keluarga ini dan bisa membuat keluarga baru atau '
        'memasukkan kode undangan. Dompet dan kategori di keluarga ini '
        'tidak ikut pindah.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Tinggalkan'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final database = ref.read(appDatabaseProvider);
  final userId = ref.read(authServiceProvider)?.currentUserId;
  final unsent = userId == null ? 0 : await unsentCountFor(database, userId);
  if (!context.mounted) return;
  if (unsent > 0) {
    _snack(
      context,
      'Ada $unsent transaksi belum terkirim. Sambungkan internet dulu, lalu '
      'coba lagi.',
    );
    return;
  }

  try {
    await ref.read(householdServiceProvider).leaveHousehold();
  } catch (e) {
    if (!context.mounted) return;
    _snack(
      context,
      e.toString().contains('household not empty')
          ? 'Keluarga ini sudah punya transaksi, jadi tidak bisa ditinggalkan.'
          : isNetworkError(e)
          ? noConnectionMessage
          : 'Gagal meninggalkan keluarga, coba lagi',
    );
    return;
  }
  // The cache holds the old household; another account's unsent changes
  // stay for when it signs in again.
  await database.clearUserScopedData(keepPendingMutations: true);
  ref.invalidate(householdContextProvider);
  if (context.mounted) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
