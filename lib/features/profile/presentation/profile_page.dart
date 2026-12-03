import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../household/domain/household_context.dart';
import '../../household/presentation/household_gate.dart';
import 'profile_avatar.dart';
import '../../settings/presentation/period_settings_page.dart';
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
        GroupedSection(
          title: 'Akun',
          children: [
            GroupedRow(
              icon: Icons.person_outline,
              title: 'Nama',
              subtitle: '$name · tampil di Beranda dan untuk pasangan',
              onTap: () => showEditNameSheet(context, ref, name),
            ),
            GroupedRow(
              icon: Icons.mail_outline,
              title: 'Email',
              subtitle: '$email · dipakai untuk masuk',
            ),
            GroupedRow(
              icon: Icons.lock_outline,
              title: 'Ganti kata sandi',
              subtitle: 'Minimal 8 karakter',
              onTap: () => showChangePasswordSheet(context, ref),
            ),
          ],
        ),
        if (data.hasHousehold) ...[
          GroupedSection(
            title: 'Keluarga',
            children: [
              GroupedRow(
                icon: Icons.family_restroom_outlined,
                title: data.householdName ?? 'Keluarga',
                subtitle: 'Peran: ${data.roleLabel}',
              ),
              ..._members(context, ref),
              if (day != null)
                GroupedRow(
                  icon: Icons.calendar_month_outlined,
                  title: 'Periode & tanggal gajian',
                  subtitle: _periodSubtitle(data, day),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PeriodSettingsPage(),
                    ),
                  ),
                ),
              if (ref.watch(householdMembersProvider).valueOrNull?.canLeave ==
                  true)
                GroupedRow(
                  icon: Icons.logout,
                  title: 'Tinggalkan keluarga ini',
                  subtitle: 'Bisa selama belum ada transaksi',
                  onTap: () => confirmLeaveHousehold(context, ref),
                ),
            ],
          ),
        ],
      ],
    );
  }

  static String _date(DateTime? at) =>
      at == null ? '' : DateFormat('d MMM yyyy', 'id_ID').format(at.toLocal());

  /// Who is in the household and who has not accepted their invite yet.
  static List<Widget> _members(BuildContext context, WidgetRef ref) {
    final members = ref.watch(householdMembersProvider);
    if (members.hasError && !members.hasValue) {
      return [
        GroupedRow(
          icon: Icons.group_outlined,
          title: 'Anggota tidak bisa dimuat',
          subtitle: 'Ketuk untuk coba lagi',
          onTap: () => ref.invalidate(householdMembersProvider),
        ),
      ];
    }
    final data = members.valueOrNull;
    if (data == null) return const [];
    return [
      for (final m in data.members)
        GroupedRow(
          icon: m.isOwner ? Icons.star_outline : Icons.person_outline,
          title: m.isMe ? '${m.displayName} (kamu)' : m.displayName,
          subtitle: '${m.roleLabel} · sejak ${_date(m.joinedAt)}',
        ),
      for (final i in data.invitations)
        GroupedRow(
          icon: Icons.schedule_send_outlined,
          title: i.email,
          subtitle: 'Undangan menunggu · berlaku s/d ${_date(i.expiresAt)}',
        ),
    ];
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
