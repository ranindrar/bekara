import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../profile/presentation/profile_avatar.dart';

/// What the profile card at the top of the tab shows.
class ProfileSummary {
  const ProfileSummary({
    required this.name,
    required this.email,
    required this.householdLabel,
  });

  final String name;
  final String email;

  /// "Keluarga Zayyan · Pemilik".
  final String householdLabel;
}

/// Tab "Pengaturan": kartu profil lalu entri pengaturan berkelompok.
class SettingsTab extends StatelessWidget {
  const SettingsTab({
    required this.profile,
    required this.onProfile,
    required this.onWallets,
    required this.onCategory,
    required this.onPeriod,
    required this.onTheme,
    required this.onSecurity,
    required this.onNotifications,
    required this.onBackup,
    required this.onAbout,
    required this.onLogout,
    this.onInvitePartner,
    this.periodSummary,
    super.key,
  });

  final ProfileSummary profile;
  final VoidCallback onProfile;
  final VoidCallback onWallets;
  final VoidCallback onCategory;
  final VoidCallback onPeriod;
  final VoidCallback onTheme;
  final VoidCallback onSecurity;
  final VoidCallback onNotifications;
  final VoidCallback onBackup;
  final VoidCallback onAbout;
  final VoidCallback onLogout;

  /// Shown only when non-null (the household owner).
  final VoidCallback? onInvitePartner;

  /// Subjudul "Periode & tanggal gajian"; hanya bila datanya ada.
  final String? periodSummary;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        _ProfileCard(profile: profile, onTap: onProfile),
        GroupedSection(
          title: 'Keuangan',
          children: [
            GroupedRow(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Dompet',
              subtitle: 'Tambah dompet dan cocokkan saldo',
              onTap: onWallets,
            ),
            GroupedRow(
              icon: Icons.category_outlined,
              title: 'Kategori',
              tone: ChipTone.plan,
              onTap: onCategory,
            ),
            GroupedRow(
              icon: Icons.event_repeat,
              title: 'Periode & tanggal gajian',
              subtitle: periodSummary,
              tone: ChipTone.income,
              trailing: const Pill('Baru', kind: PillKind.good),
              onTap: onPeriod,
            ),
            GroupedRow(
              icon: Icons.notifications_active_outlined,
              title: 'Notifikasi',
              subtitle: 'Tagihan kredit, tagihan rutin, pengingat catat',
              tone: ChipTone.rose,
              onTap: onNotifications,
            ),
          ],
        ),
        if (onInvitePartner case final invite?)
          GroupedSection(
            title: 'Keluarga',
            children: [
              GroupedRow(
                icon: Icons.person_add_alt_1,
                title: 'Undang pasangan',
                tone: ChipTone.rose,
                onTap: invite,
              ),
            ],
          ),
        GroupedSection(
          title: 'Tampilan & keamanan',
          children: [
            GroupedRow(
              icon: Icons.palette_outlined,
              title: 'Tema tampilan',
              tone: ChipTone.plan,
              onTap: onTheme,
            ),
            GroupedRow(
              icon: Icons.lock_outline,
              title: 'Keamanan',
              tone: ChipTone.neutral,
              onTap: onSecurity,
            ),
          ],
        ),
        GroupedSection(
          title: 'Data',
          children: [
            GroupedRow(
              icon: Icons.backup_outlined,
              title: 'Backup/CSV',
              tone: ChipTone.income,
              onTap: onBackup,
            ),
          ],
        ),
        GroupedSection(
          title: 'Lainnya',
          children: [
            GroupedRow(
              icon: Icons.system_update_outlined,
              title: 'Tentang & pembaruan',
              tone: ChipTone.neutral,
              onTap: onAbout,
            ),
            GroupedRow(
              icon: Icons.logout,
              title: 'Keluar',
              danger: true,
              onTap: onLogout,
            ),
          ],
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, required this.onTap});

  final ProfileSummary profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    final r = BorderRadius.circular(24);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.soft, p.card],
          ),
          boxShadow: p.shadowCard,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: r,
          child: InkWell(
            borderRadius: r,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  ProfileAvatar(profile.name, size: 58),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: p.ink,
                          ),
                        ),
                        if (profile.email.isNotEmpty)
                          Text(
                            profile.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: p.muted,
                            ),
                          ),
                        Text(
                          profile.householdLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: p.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
