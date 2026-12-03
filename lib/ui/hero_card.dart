import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'money.dart';

/// Kartu hero bergradien dengan dua lingkaran dekoratif.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.title,
    required this.amount,
    this.caption,
    this.pill,
    this.progress,
    this.progressLabel,
    this.progressTrailing,
    this.margin,
  });

  final String title;
  final Object? amount;
  final String? caption;

  /// Pil kecil di kanan judul (mis. delta); sudah berwarna sendiri.
  final Widget? pill;
  final double? progress;
  final String? progressLabel;
  final String? progressTrailing;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ink = p.heroInk;
    final soft = ink.withValues(alpha: 0.85);
    final r = BorderRadius.circular(p.radiusHero);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: p.heroGradient,
        boxShadow: p.shadowLift,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -50,
              child: _Circle(140, ink.withValues(alpha: 0.10)),
            ),
            Positioned(
              right: 30,
              bottom: -60,
              child: _Circle(110, ink.withValues(alpha: 0.08)),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: soft,
                          ),
                        ),
                      ),
                      if (pill != null) Flexible(child: pill!),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: MoneyText(
                      amount,
                      style: TextStyle(
                        fontSize: 32,
                        letterSpacing: -0.8,
                        color: ink,
                        shadows: const [
                          Shadow(
                            color: Color(0x33000000),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (caption != null) ...[
                    const SizedBox(height: 6),
                    Text(caption!, style: TextStyle(fontSize: 12, color: soft)),
                  ],
                  if (progress != null) ...[
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Stack(
                        children: [
                          Container(
                            height: 7,
                            color: ink.withValues(alpha: 0.25),
                          ),
                          FractionallySizedBox(
                            widthFactor: progress!.isNaN
                                ? 0
                                : progress!.clamp(0.0, 1.0),
                            child: Container(height: 7, color: ink),
                          ),
                        ],
                      ),
                    ),
                    if (progressLabel != null || progressTrailing != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                progressLabel ?? '',
                                style: TextStyle(fontSize: 11, color: soft),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                progressTrailing ?? '',
                                textAlign: TextAlign.end,
                                style: TextStyle(fontSize: 11, color: soft),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle(this.size, this.color);

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}
