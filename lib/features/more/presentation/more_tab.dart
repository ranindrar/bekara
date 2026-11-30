import 'package:flutter/material.dart';

import '../../../ui/ui.dart';

class MoreTab extends StatelessWidget {
  const MoreTab({
    required this.onCashFlow,
    required this.onReport,
    required this.onCategory,
    required this.onTheme,
    required this.onSecurity,
    required this.onAbout,
    required this.onLogout,
    this.onInvitePartner,
    super.key,
  });

  final VoidCallback onCashFlow;
  final VoidCallback onReport;
  final VoidCallback onCategory;
  final VoidCallback onTheme;
  final VoidCallback onSecurity;
  final VoidCallback onAbout;
  final VoidCallback onLogout;

  /// Shown only when non-null (the household owner).
  final VoidCallback? onInvitePartner;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        _entry(Icons.insights_outlined, 'Cash Flow', onCashFlow),
        _entry(Icons.pie_chart_outline, 'Laporan', onReport),
        _entry(Icons.category_outlined, 'Kategori', onCategory),
        if (onInvitePartner case final invite?)
          _entry(Icons.person_add_alt_1, 'Undang pasangan', invite),
        _entry(Icons.palette_outlined, 'Tema tampilan', onTheme),
        _entry(Icons.lock_outline, 'Keamanan', onSecurity),
        _entry(Icons.system_update_outlined, 'Tentang & pembaruan', onAbout),
        _entry(Icons.logout, 'Keluar', onLogout),
      ],
    );
  }

  Widget _entry(IconData icon, String title, VoidCallback onTap) => ListTile(
    leading: IconTile(icon),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
