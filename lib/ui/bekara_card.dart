import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Kartu radius 20 dengan bayangan lembut; pengganti `Card` mentah.
class BekaraCard extends StatelessWidget {
  const BekaraCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.onLongPress,
    this.radius,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double? radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = BorderRadius.circular(radius ?? p.radiusCard);
    final content = Padding(padding: padding, child: child);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: r,
        boxShadow: p.shadowCard,
      ),
      child: onTap == null && onLongPress == null
          ? ClipRRect(
              borderRadius: r,
              child: Material(type: MaterialType.transparency, child: content),
            )
          : Material(
              type: MaterialType.transparency,
              borderRadius: r,
              child: InkWell(
                borderRadius: r,
                onTap: onTap,
                onLongPress: onLongPress,
                child: content,
              ),
            ),
    );
  }
}
