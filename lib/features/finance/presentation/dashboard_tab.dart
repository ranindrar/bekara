import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';

IconData walletIcon(String walletType) => switch (walletType) {
  'BANK_ACCOUNT' => Icons.account_balance,
  'CASH' => Icons.payments,
  'E_WALLET' => Icons.phone_iphone,
  'SAVING' => Icons.savings,
  _ => Icons.account_balance_wallet,
};

class DashboardTab extends StatelessWidget {
  const DashboardTab({
    super.key,
    required this.displayName,
    required this.householdName,
    required this.dashboard,
    required this.wallets,
    required this.onRecord,
    required this.onTransfer,
    required this.onBills,
    this.currentUserId,
    this.header,
  });

  final String displayName;
  final String householdName;
  final Map<String, dynamic> dashboard;
  final List<Map<String, dynamic>> wallets;
  final VoidCallback onRecord;
  final VoidCallback onTransfer;
  final VoidCallback onBills;
  final String? currentUserId;

  /// Shown at the top (sync status).
  final Widget? header;

  String _walletLabel(Map<String, dynamic> w) {
    if (w['isShared'] == true) return 'Bersama';
    // Same wording as the Dompet tab.
    if (w['ownerId'] != currentUserId) return 'Milik pasangan';
    return 'Pribadi';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final income = formatRupiah(dashboard['monthlyIncome'], compact: true);
    final expense = formatRupiah(dashboard['monthlyExpense'], compact: true);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ?header,
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Halo, $displayName!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              if (householdName.isNotEmpty)
                Text(
                  householdName,
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
            ],
          ),
        ),
        HeroBalanceCard(
          title: 'Bekal keluarga saat ini',
          amount: dashboard['totalBalance'],
          caption: 'Masuk $income · Keluar $expense bulan ini',
        ),
        QuickActionChips(
          actions: [
            QuickAction(
              icon: Icons.add_circle_outline,
              label: 'Catat',
              onTap: onRecord,
            ),
            QuickAction(
              icon: Icons.swap_horiz,
              label: 'Transfer',
              onTap: onTransfer,
            ),
            QuickAction(
              icon: Icons.event_repeat,
              label: 'Tagihan',
              onTap: onBills,
            ),
          ],
        ),
        const SectionHeader('Dompet kita'),
        for (final w in wallets)
          Card(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconTile(walletIcon('${w['walletType']}')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${w['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: p.ink,
                          ),
                        ),
                        Text(
                          _walletLabel(w),
                          style: TextStyle(fontSize: 11, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: MoneyText(
                      w['balance'],
                      compact: true,
                      tone: MoneyTone.number,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
