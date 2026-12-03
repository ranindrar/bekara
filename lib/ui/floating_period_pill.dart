import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Pil gelap melayang di atas navigasi bawah: periode aktif + "Ganti".
class FloatingPeriodPill extends StatelessWidget {
  const FloatingPeriodPill({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.actionLabel = 'Ganti',
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Periode $title. $subtitle. $actionLabel periode',
      excludeSemantics: true,
      child: Material(
        color: p.ink,
        borderRadius: BorderRadius.circular(p.radiusPill),
        elevation: 6,
        shadowColor: Colors.black54,
        child: InkWell(
          borderRadius: BorderRadius.circular(p.radiusPill),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_month, size: 20, color: p.card),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: p.card,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: p.card.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    actionLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.card,
                    ),
                  ),
                  Icon(Icons.unfold_more, size: 18, color: p.card),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
