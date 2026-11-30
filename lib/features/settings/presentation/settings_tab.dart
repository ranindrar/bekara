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

/// Tab "Pengaturan": kartu profil lalu entri pengaturan.
class SettingsTab extends StatelessWidget {
  const SettingsTab({
    required this.profile,
    required this.onProfile,
    required this.onWallets,
    required this.onCategory,
    required this.onTheme,
    required this.onSecurity,
    required this.onNotifications,
    required this.onBackup,
    required this.onAbout,
    required this.onLogout,
    this.onInvitePartner,
    super.key,
  });

  final ProfileSummary profile;
  final VoidCallback onProfile;
  final VoidCallback onWallets;
  final VoidCallback onCategory;
  final VoidCallback onTheme;
  final VoidCallback onSecurity;
  final VoidCallback onNotifications;
  final VoidCallback onBackup;
  final VoidCallback onAbout;
  final VoidCallback onLogout;

  /// Shown only when non-null (the household owner).
  final VoidCallback? onInvitePartner;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        _ProfileCard(profile: profile, onTap: onProfile),
        _entry(
          Icons.account_balance_wallet_outlined,
          'Dompet',
          onWallets,
          subtitle: 'Tambah, rekonsiliasi, visibilitas untuk pasangan',
        ),
        _entry(Icons.category_outlined, 'Kategori', onCategory),
        if (onInvitePartner case final invite?)
          _entry(Icons.person_add_alt_1, 'Undang pasangan', invite),
        _entry(Icons.palette_outlined, 'Tema tampilan', onTheme),
        _entry(Icons.lock_outline, 'Keamanan', onSecurity),
        _entry(
          Icons.notifications_active_outlined,
          'Notifikasi',
          onNotifications,
          subtitle: 'Tagihan kredit, tagihan rutin, pengingat catat',
        ),
        _entry(Icons.backup_outlined, 'Backup/CSV', onBackup),
        _entry(Icons.system_update_outlined, 'Tentang & pembaruan', onAbout),
        _entry(Icons.logout, 'Keluar', onLogout),
      ],
    );
  }

  Widget _entry(
    IconData icon,
    String title,
    VoidCallback onTap, {
    String? subtitle,
  }) => ListTile(
    leading: IconTile(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, required this.onTap});

  final ProfileSummary profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Material(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ProfileAvatar(profile.name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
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
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
