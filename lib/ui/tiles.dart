import 'package:flutter/material.dart';

import '../app/theme.dart';

class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.size = 34,
    this.tone = ChipTone.accent,
  });

  final IconData icon;
  final double size;
  final ChipTone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.palette.tone(tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: t.background,
        borderRadius: BorderRadius.circular(
          (size * 0.37).clamp(0.0, kRadiusChip),
        ),
      ),
      child: Icon(icon, size: size * 0.55, color: t.foreground),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconTile(icon, size: 64),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
