import '../../importer/domain/csv_import_parser.dart';
import 'transaction_selection.dart';

/// One remembered combination of a description and the choices made for it.
class DescriptionHint {
  const DescriptionHint({
    required this.kind,
    required this.descriptionKey,
    required this.categoryId,
    required this.walletId,
    required this.scope,
    required this.privacyMode,
    required this.useCount,
    required this.lastUsedAt,
  });

  final String kind;
  final String descriptionKey;
  final String categoryId;
  final String walletId;
  final String scope;
  final String privacyMode;
  final int useCount;
  final DateTime lastUsedAt;
}

/// A validated suggestion the transaction form can offer.
class HintSuggestion {
  const HintSuggestion({
    required this.categoryId,
    required this.categoryName,
    required this.walletId,
    required this.walletName,
    required this.scope,
    required this.privacyMode,
  });

  final String categoryId;
  final String categoryName;

  /// Null when the remembered wallet is not usable by this user anymore.
  final String? walletId;
  final String? walletName;
  final String scope;
  final String privacyMode;
}

abstract final class DescriptionHints {
  static const minLetters = 3;
  static const _staleAfter = Duration(days: 365);
  static final _nonLetters = RegExp(r'[^\p{L}]+', unicode: true);

  static String normalize(String text) =>
      text.toLowerCase().replaceAll(_nonLetters, ' ').trim();

  static List<DescriptionHint> rank(
    Iterable<DescriptionHint> hints,
    String text, {
    required String kind,
    required DateTime now,
  }) {
    final typed = normalize(text);
    if (typed.isEmpty) return const [];
    final typedFirst = typed.split(' ').first;
    final scored = <(int, DescriptionHint)>[];
    for (final hint in hints) {
      if (hint.kind != kind || _isStale(hint, now)) continue;
      final key = hint.descriptionKey;
      final score = key == typed
          ? 3
          : key.startsWith(typed) || typed.startsWith('$key ')
          ? 2
          : key.split(' ').first == typedFirst
          ? 1
          : 0;
      if (score > 0) scored.add((score, hint));
    }
    scored.sort((a, b) {
      final byScore = b.$1.compareTo(a.$1);
      if (byScore != 0) return byScore;
      final byCount = b.$2.useCount.compareTo(a.$2.useCount);
      if (byCount != 0) return byCount;
      return b.$2.lastUsedAt.compareTo(a.$2.lastUsedAt);
    });
    return [for (final entry in scored) entry.$2];
  }

  static HintSuggestion? suggest({
    required Iterable<DescriptionHint> hints,
    required String text,
    required String kind,
    required List<Map<String, dynamic>> categories,
    required List<Map<String, dynamic>> wallets,
    required String userId,
    required DateTime now,
  }) {
    if (normalize(text).replaceAll(' ', '').length < minLetters) return null;
    final usableWallets = TransactionSelection.transactionWallets(
      wallets,
      userId,
    );
    for (final hint in rank(hints, text, kind: kind, now: now)) {
      final category = _validCategory(categories, kind, hint);
      if (category == null) continue;
      final wallet = usableWallets
          .where((w) => w['id'] == hint.walletId)
          .firstOrNull;
      return HintSuggestion(
        categoryId: hint.categoryId,
        categoryName: category['name'] as String,
        walletId: wallet?['id'] as String?,
        walletName: wallet?['name'] as String?,
        scope: hint.scope,
        privacyMode: _privacy(hint),
      );
    }
    return null;
  }

  static Map<int, String> importCategories({
    required List<CsvImportRow> rows,
    required Iterable<DescriptionHint> hints,
    required List<Map<String, dynamic>> categories,
    required String scope,
    required DateTime now,
  }) {
    final inScope = hints.where((hint) => hint.scope == scope).toList();
    final assigned = <int, String>{};
    for (final row in rows) {
      for (final hint in rank(
        inScope,
        row.description,
        kind: row.kind,
        now: now,
      )) {
        if (_validCategory(categories, row.kind, hint) != null) {
          assigned[row.rowNumber] = hint.categoryId;
          break;
        }
      }
    }
    return assigned;
  }

  static bool _isStale(DescriptionHint hint, DateTime now) =>
      hint.useCount <= 1 && now.difference(hint.lastUsedAt) > _staleAfter;

  static Map<String, dynamic>? _validCategory(
    List<Map<String, dynamic>> categories,
    String kind,
    DescriptionHint hint,
  ) {
    if (hint.scope != 'HOUSEHOLD' && hint.scope != 'PRIVATE') return null;
    return TransactionSelection.categories(
      categories,
      kind,
      hint.scope,
    ).where((c) => c['id'] == hint.categoryId).firstOrNull;
  }

  static String _privacy(DescriptionHint hint) {
    if (hint.scope == 'HOUSEHOLD') return 'HOUSEHOLD_VISIBLE';
    const private = {'PRIVATE_FULL', 'PRIVATE_SUMMARY', 'HOUSEHOLD_VISIBLE'};
    return private.contains(hint.privacyMode)
        ? hint.privacyMode
        : 'PRIVATE_FULL';
  }
}
