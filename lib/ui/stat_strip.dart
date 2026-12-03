import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'bekara_card.dart';
import 'money.dart';

/// Strip tiga kolom (Keluar | Masuk | Selisih) dengan pemisah tipis.
class StatStrip extends StatelessWidget {
  const StatStrip({
    super.key,
    required this.expense,
    required this.income,
    required this.net,
    this.margin = const EdgeInsets.fromLTRB(16, 8, 16, 0),
  });

  final Object? expense;
  final Object? income;

  /// Selisih (Masuk - Keluar); negatif tampil merah.
  final BigInt net;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget cell(String label, Widget value) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: value,
            ),
          ],
        ),
      ),
    );
    final divider = Container(width: 1, color: p.track);
    return BekaraCard(
      margin: margin,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cell(
              'Keluar',
              MoneyText(
                expense,
                compact: true,
                tone: MoneyTone.expense,
                style: const TextStyle(fontSize: 14),
              ),
            ),
            divider,
            cell(
              'Masuk',
              MoneyText(
                income,
                compact: true,
                tone: MoneyTone.income,
                style: const TextStyle(fontSize: 14),
              ),
            ),
            divider,
            cell(
              'Selisih',
              MoneyText(
                net.toString(),
                compact: true,
                tone: net < BigInt.zero ? MoneyTone.expense : MoneyTone.income,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
