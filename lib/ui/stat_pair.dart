import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'bekara_card.dart';
import 'money.dart';
import 'tiles.dart';

/// Dua kartu berdampingan: Keluar dan Masuk, dengan pil delta opsional.
class StatPair extends StatelessWidget {
  const StatPair({
    super.key,
    required this.expense,
    required this.income,
    this.expenseDelta,
    this.incomeDelta,
  });

  final Object? expense;
  final Object? income;
  final Widget? expenseDelta;
  final Widget? incomeDelta;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Stat(
              label: 'Keluar',
              icon: Icons.arrow_upward,
              tone: ChipTone.danger,
              amount: expense,
              moneyTone: MoneyTone.expense,
              delta: expenseDelta,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Stat(
              label: 'Masuk',
              icon: Icons.arrow_downward,
              tone: ChipTone.income,
              amount: income,
              moneyTone: MoneyTone.income,
              delta: incomeDelta,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.icon,
    required this.tone,
    required this.amount,
    required this.moneyTone,
    this.delta,
  });

  final String label;
  final IconData icon;
  final ChipTone tone;
  final Object? amount;
  final MoneyTone moneyTone;
  final Widget? delta;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BekaraCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(icon, tone: tone, size: 26),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(
              amount,
              compact: true,
              tone: moneyTone,
              style: const TextStyle(fontSize: 19),
            ),
          ),
          if (delta != null) ...[const SizedBox(height: 6), delta!],
        ],
      ),
    );
  }
}
