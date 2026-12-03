import 'package:flutter/material.dart';

import '../app/theme.dart';

class PillOption<T> {
  const PillOption(this.value, this.label);

  final T value;
  final String label;
}

/// Kontrol segmen bentuk kapsul.
class SegmentedPills<T> extends StatelessWidget {
  const SegmentedPills({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.expand = true,
  });

  final List<PillOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// true: segmen berbagi lebar rata; false: lebar mengikuti isi.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget item(PillOption<T> o) {
      final selected = o.value == value;
      final child = Semantics(
        button: true,
        selected: selected,
        label: o.label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(o.value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Container(
              alignment: Alignment.center,
              margin: const EdgeInsets.all(2),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? p.card : Colors.transparent,
                borderRadius: BorderRadius.circular(p.radiusPill),
                boxShadow: selected ? p.shadowCard : null,
              ),
              child: Text(
                o.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: selected ? p.ink : p.muted,
                ),
              ),
            ),
          ),
        ),
      );
      return expand ? Expanded(child: child) : child;
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: p.track,
        borderRadius: BorderRadius.circular(p.radiusPill),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [for (final o in options) item(o)],
      ),
    );
  }
}
