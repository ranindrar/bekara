import 'package:bekara/features/finance/domain/description_hints.dart';
import 'package:bekara/features/importer/domain/csv_import_parser.dart';
import 'package:flutter_test/flutter_test.dart';

DescriptionHint hint(
  String key, {
  String kind = 'EXPENSE',
  String category = 'c-rumah',
  String wallet = 'w-bca',
  String scope = 'HOUSEHOLD',
  String privacy = 'HOUSEHOLD_VISIBLE',
  int count = 1,
  DateTime? last,
}) => DescriptionHint(
  kind: kind,
  descriptionKey: key,
  categoryId: category,
  walletId: wallet,
  scope: scope,
  privacyMode: privacy,
  useCount: count,
  lastUsedAt: last ?? DateTime(2026, 11, 1),
);

CsvImportRow row(int number, String kind, String description) => CsvImportRow(
  rowNumber: number,
  date: DateTime(2026, 11, 1),
  kind: kind,
  amount: '1000',
  description: description,
);

void main() {
  final now = DateTime(2026, 11, 29);
  final categories = <Map<String, dynamic>>[
    {
      'id': 'c-rumah',
      'name': 'Belanja Rumah',
      'direction': 'EXPENSE',
      'scope': 'HOUSEHOLD',
      'active': true,
    },
    {
      'id': 'c-skin',
      'name': 'Perawatan',
      'direction': 'EXPENSE',
      'scope': 'PRIVATE',
      'active': true,
    },
    {
      'id': 'c-old',
      'name': 'Lama',
      'direction': 'EXPENSE',
      'scope': 'HOUSEHOLD',
      'active': false,
    },
    {
      'id': 'c-gaji',
      'name': 'Gaji',
      'direction': 'INCOME',
      'scope': 'HOUSEHOLD',
      'active': true,
    },
  ];
  final wallets = <Map<String, dynamic>>[
    {
      'id': 'w-bca',
      'name': 'BCA',
      'ownerId': 'me',
      'isShared': false,
      'active': true,
    },
    {
      'id': 'w-istri',
      'name': 'Dana Istri',
      'ownerId': 'partner',
      'isShared': false,
      'active': true,
    },
  ];

  HintSuggestion? suggest(List<DescriptionHint> hints, String text) =>
      DescriptionHints.suggest(
        hints: hints,
        text: text,
        kind: 'EXPENSE',
        categories: categories,
        wallets: wallets,
        userId: 'me',
        now: now,
      );

  test('normalize strips digits and punctuation', () {
    expect(
      DescriptionHints.normalize('Indomaret 12/11 Susu!'),
      'indomaret susu',
    );
    expect(DescriptionHints.normalize('  GO-JEK  '), 'go jek');
    expect(DescriptionHints.normalize('12345'), '');
    expect(DescriptionHints.normalize('-'), '');
  });

  test(
    'rank orders exact, then prefix, then first word, then useCount, then recency',
    () {
      final ranked = DescriptionHints.rank(
        [
          hint('indomaret susu'),
          hint('indomaret'),
          hint('indomaret point', count: 5),
          hint('alfamart'),
        ],
        'indomaret',
        kind: 'EXPENSE',
        now: now,
      );
      expect(ranked.map((h) => h.descriptionKey), [
        'indomaret',
        'indomaret point',
        'indomaret susu',
      ]);
    },
  );

  test('rank matches when typed text extends the stored key', () {
    final ranked = DescriptionHints.rank(
      [hint('indomaret')],
      'indomaret 12/11 susu',
      kind: 'EXPENSE',
      now: now,
    );
    expect(ranked.single.descriptionKey, 'indomaret');
  });

  test('typed text extends a stored key only at a word boundary', () {
    expect(
      DescriptionHints.rank(
        [hint('air')],
        'airasia',
        kind: 'EXPENSE',
        now: now,
      ),
      isEmpty,
    );
    expect(
      DescriptionHints.rank(
        [hint('air')],
        'air pdam',
        kind: 'EXPENSE',
        now: now,
      ),
      hasLength(1),
    );
  });

  test('rank filters by kind', () {
    expect(
      DescriptionHints.rank([hint('gaji')], 'gaji', kind: 'INCOME', now: now),
      isEmpty,
    );
  });

  test('rank drops single-use hints older than 365 days', () {
    final old = DateTime(2025, 11, 1);
    expect(
      DescriptionHints.rank(
        [hint('indomaret', last: old)],
        'indomaret',
        kind: 'EXPENSE',
        now: now,
      ),
      isEmpty,
    );
    expect(
      DescriptionHints.rank(
        [hint('indomaret', last: old, count: 2)],
        'indomaret',
        kind: 'EXPENSE',
        now: now,
      ),
      hasLength(1),
    );
  });

  test('suggest needs three letters', () {
    expect(suggest([hint('indomaret')], 'in'), isNull);
    expect(suggest([hint('indomaret')], 'ind'), isNotNull);
  });

  test('suggest returns category, wallet and household privacy', () {
    final suggestion = suggest([hint('indomaret')], 'Indomaret')!;
    expect(suggestion.categoryId, 'c-rumah');
    expect(suggestion.categoryName, 'Belanja Rumah');
    expect(suggestion.walletId, 'w-bca');
    expect(suggestion.walletName, 'BCA');
    expect(suggestion.scope, 'HOUSEHOLD');
    expect(suggestion.privacyMode, 'HOUSEHOLD_VISIBLE');
  });

  test(
    'suggest skips archived or scope-mismatched categories and falls through',
    () {
      final suggestion = suggest([
        hint('indomaret', category: 'c-old', count: 9),
        hint('indomaret', category: 'c-rumah'),
      ], 'indomaret');
      expect(suggestion!.categoryId, 'c-rumah');
      expect(
        suggest([hint('indomaret', category: 'c-skin')], 'indomaret'),
        isNull,
      );
    },
  );

  test('suggest omits a wallet the user may not use', () {
    final suggestion = suggest([
      hint('indomaret', wallet: 'w-istri'),
    ], 'indomaret')!;
    expect(suggestion.walletId, isNull);
    expect(suggestion.walletName, isNull);
    expect(suggestion.categoryId, 'c-rumah');
  });

  test('suggest keeps private privacy mode', () {
    final summary = suggest([
      hint(
        'skincare',
        category: 'c-skin',
        scope: 'PRIVATE',
        privacy: 'PRIVATE_SUMMARY',
      ),
    ], 'skincare')!;
    expect(summary.privacyMode, 'PRIVATE_SUMMARY');
    final invalid = suggest([
      hint('skincare', category: 'c-skin', scope: 'PRIVATE', privacy: 'X'),
    ], 'skincare')!;
    expect(invalid.privacyMode, 'PRIVATE_FULL');
    final visible = suggest([
      hint(
        'skincare',
        category: 'c-skin',
        scope: 'PRIVATE',
        privacy: 'HOUSEHOLD_VISIBLE',
      ),
    ], 'skincare')!;
    expect(visible.privacyMode, 'HOUSEHOLD_VISIBLE');
  });

  test('importCategories assigns only matching rows within batch scope', () {
    final assigned = DescriptionHints.importCategories(
      rows: [
        row(1, 'EXPENSE', 'INDOMARET 0112 JKT'),
        row(2, 'INCOME', 'Transfer masuk'),
        row(3, 'EXPENSE', 'Netflix'),
      ],
      hints: [
        hint('indomaret'),
        hint(
          'netflix',
          category: 'c-skin',
          scope: 'PRIVATE',
          privacy: 'PRIVATE_FULL',
        ),
      ],
      categories: categories,
      scope: 'HOUSEHOLD',
      now: now,
    );
    expect(assigned, {1: 'c-rumah'});
  });
}
