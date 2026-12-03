import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'hero_balance_card.dart';
import 'tiles.dart';

/// Ubin aksi cepat berupa kartu putih dengan chip ikon (pengganti
/// [QuickActionChips]).
class ActionTiles extends StatelessWidget {
  const ActionTiles({super.key, required this.actions, this.padding});

  final List<QuickAction> actions;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final children = <Widget>[];
    for (final a in actions) {
      if (children.isNotEmpty) children.add(const SizedBox(width: 10));
      children.add(
        Expanded(
          child: Semantics(
            button: true,
            label: a.label,
            excludeSemantics: true,
            child: Container(
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(p.radiusCard),
                boxShadow: p.shadowCard,
              ),
              child: Material(
                type: MaterialType.transparency,
                borderRadius: BorderRadius.circular(p.radiusCard),
                child: InkWell(
                  borderRadius: BorderRadius.circular(p.radiusCard),
                  onTap: a.onTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 4,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconTile(a.icon, size: 36),
                          const SizedBox(height: 6),
                          Text(
                            a.label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: p.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
