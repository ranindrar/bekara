import 'package:flutter/material.dart';

import '../domain/description_hints.dart';

/// One-tap suggestion under the description field. Nothing changes in the
/// form until the user taps it.
class HintSuggestionChip extends StatelessWidget {
  const HintSuggestionChip({
    required this.suggestion,
    required this.onApply,
    super.key,
  });

  final HintSuggestion suggestion;
  final VoidCallback onApply;

  static String label(HintSuggestion suggestion) => [
    'Saran: ${suggestion.categoryName}',
    if (suggestion.walletName != null) suggestion.walletName!,
    suggestion.scope == 'PRIVATE' ? 'Pribadi' : 'Keluarga',
  ].join(' · ');

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: ActionChip(
      key: const ValueKey('hint-suggestion'),
      avatar: const Icon(Icons.auto_awesome, size: 18),
      label: Text(label(suggestion), overflow: TextOverflow.ellipsis),
      onPressed: onApply,
    ),
  );
}
