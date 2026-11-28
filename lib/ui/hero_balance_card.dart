import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'money.dart';

class HeroBalanceCard extends StatelessWidget {
  const HeroBalanceCard({
    super.key,
    required this.title,
    required this.amount,
    this.caption,
    this.progress,
    this.progressLabel,
    this.progressTrailing,
  });

  final String title;
  final Object? amount;
  final String? caption;
  final double? progress;
  final String? progressLabel;
  final String? progressTrailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 12, color: p.muted)),
            const SizedBox(height: 4),
            MoneyText(
              amount,
              tone: MoneyTone.number,
              style: const TextStyle(fontSize: 26, letterSpacing: -0.5),
            ),
            if (caption != null) ...[
              const SizedBox(height: 6),
              Text(caption!, style: TextStyle(fontSize: 11, color: p.muted)),
            ],
            if (progress != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Stack(
                  children: [
                    Container(height: 7, color: p.track),
                    FractionallySizedBox(
                      widthFactor: progress!.clamp(0.0, 1.0),
                      child: Container(
                        height: 7,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [p.accent2, p.accent],
                          ),
                        ),
                      ),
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
                      Text(
                        progressLabel ?? '',
                        style: TextStyle(fontSize: 11, color: p.muted),
                      ),
                      Text(
                        progressTrailing ?? '',
                        style: TextStyle(fontSize: 11, color: p.muted),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class QuickAction {
  const QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class QuickActionChips extends StatelessWidget {
  const QuickActionChips({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final children = <Widget>[];
    for (final a in actions) {
      if (children.isNotEmpty) children.add(const SizedBox(width: 8));
      children.add(
        Expanded(
          child: Material(
            color: p.soft,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: a.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(a.icon, size: 22, color: p.accentInk),
                    const SizedBox(height: 3),
                    Text(
                      a.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: p.accentInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Row(children: children),
    );
  }
}
