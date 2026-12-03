import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'tiles.dart';

/// Kelompok baris pengaturan: judul kecil kapital + kartu berisi [children].
class GroupedSection extends StatelessWidget {
  const GroupedSection({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(height: 1, thickness: 1, indent: 66, color: p.track));
      }
      rows.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: p.muted,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(p.radiusCard),
              boxShadow: p.shadowCard,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(p.radiusCard),
              child: Column(children: rows),
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris di [GroupedSection]: chip ikon, judul, subjudul, trailing.
class GroupedRow extends StatelessWidget {
  const GroupedRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.tone = ChipTone.accent,
    this.danger = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Mengganti chevron bawaan (mis. [Pill]).
  final Widget? trailing;
  final ChipTone tone;

  /// Varian "Keluar": chip dan judul bernada bahaya, tanpa chevron.
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = danger ? ChipTone.danger : tone;
    final titleColor = danger ? p.tone(ChipTone.danger).foreground : p.ink;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              IconTile(icon, tone: t, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: TextStyle(fontSize: 12, color: p.muted),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ] else if (!danger && onTap != null)
                Icon(Icons.chevron_right, color: p.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu tanpa judul berisi baris-baris (mis. saklar) dengan pemisah tipis.
/// Latar kartu memakai [Material] transparan agar riak `ListTile` tetap terlihat.
class GroupedCard extends StatelessWidget {
  const GroupedCard({
    super.key,
    required this.children,
    this.margin = const EdgeInsets.fromLTRB(16, 6, 16, 6),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Divider(height: 1, thickness: 1, color: p.track));
      rows.add(children[i]);
    }
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(p.radiusCard),
        boxShadow: p.shadowCard,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(p.radiusCard),
        child: Material(
          type: MaterialType.transparency,
          child: Column(children: rows),
        ),
      ),
    );
  }
}
