import 'package:flutter/material.dart';

import '../app/theme.dart';

enum PillKind { good, bad, accent, neutral }

/// Pil kecil berwarna: "Lunas", "Terlambat", "Hari ke-N dari M", delta persen.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.kind = PillKind.neutral, this.icon});

  final String text;
  final PillKind kind;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.palette.tone(switch (kind) {
      PillKind.good => ChipTone.income,
      PillKind.bad => ChipTone.danger,
      PillKind.accent => ChipTone.accent,
      PillKind.neutral => ChipTone.neutral,
    });
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: t.background,
        borderRadius: BorderRadius.circular(kRadiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: t.foreground),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: t.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
