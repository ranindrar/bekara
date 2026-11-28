import 'package:flutter/material.dart';

import '../app/theme.dart';

class ChoiceOption<T> {
  const ChoiceOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final T value;
  final String label;
  final IconData icon;
}

class ChoiceCards<T> extends StatelessWidget {
  const ChoiceCards({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<ChoiceOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final children = <Widget>[];
    for (final o in options) {
      final on = o.value == value;
      if (children.isNotEmpty) children.add(const SizedBox(width: 8));
      children.add(
        Expanded(
          child: Semantics(
            selected: on,
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onChanged(o.value),
              child: Container(
                key: ValueKey('choice-${o.value}'),
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                decoration: BoxDecoration(
                  color: on ? p.soft : p.card,
                  border: Border.all(color: on ? p.accent : p.track, width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(o.icon, size: 20, color: on ? p.accent : p.muted),
                    const SizedBox(height: 2),
                    Text(
                      o.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: on ? p.accentInk : p.ink,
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
    // IntrinsicHeight: kartu sama tinggi tanpa memaksa tinggi tak hingga
    // saat berada di dalam scroll view (mis. BekaraSheet).
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
