import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../household/domain/household_context.dart';
import '../../household/presentation/household_gate.dart';
import 'profile_avatar.dart';
import 'profile_sheets.dart';

/// Profil: name, email (read only), password, household and its period
/// start day.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contextData = ref.watch(householdContextProvider);
    final email = ref.watch(authServiceProvider)?.currentEmail ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: contextData.when(
        data: (data) => _ProfileBody(data: data, email: email),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton(
            onPressed: () => ref.invalidate(householdContextProvider),
            child: const Text('Coba lagi'),
          ),
        ),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.data, required this.email});

  final HouseholdContext data;
  final String email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final theme = Theme.of(context);
    final name = data.displayName;
    final day = data.reportingStartDay;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Column(
            children: [
              ProfileAvatar(name, size: 72),
              const SizedBox(height: 8),
              Text(
                name,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              Text(email, style: TextStyle(color: p.muted)),
            ],
          ),
        ),
        const _SectionLabel('Akun'),
        _Row(
          icon: Icons.person_outline,
          title: 'Nama',
          subtitle: '$name · tampil di Beranda dan untuk pasangan',
          onTap: () => showEditNameSheet(context, ref, name),
        ),
        _Row(
          icon: Icons.mail_outline,
          title: 'Email',
          subtitle: '$email · dipakai untuk masuk',
        ),
        _Row(
          icon: Icons.lock_outline,
          title: 'Ganti kata sandi',
          subtitle: 'Minimal 8 karakter',
          onTap: () => showChangePasswordSheet(context, ref),
        ),
        if (data.hasHousehold) ...[
          const _SectionLabel('Keluarga'),
          _Row(
            icon: Icons.family_restroom_outlined,
            title: data.householdName ?? 'Keluarga',
            subtitle: 'Peran: ${data.roleLabel}',
          ),
          if (day != null)
            _Row(
              icon: Icons.calendar_month_outlined,
              title: 'Awal periode keluarga',
              subtitle: _periodSubtitle(data, day),
              onTap: () => showHouseholdPeriodSheet(context, ref, day),
            ),
        ],
      ],
    );
  }

  static String _periodSubtitle(HouseholdContext data, int day) {
    final by = data.periodStartDayChangedBy;
    final at = data.periodStartDayChangedAt;
    if (by == null || at == null) {
      return 'Tanggal $day · diatur saat keluarga dibuat';
    }
    final date = DateFormat('d MMM yyyy', 'id_ID').format(at.toLocal());
    return 'Tanggal $day · terakhir diubah oleh $by, $date';
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: context.palette.muted,
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: IconTile(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: onTap == null ? null : const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
