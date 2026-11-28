import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/data/description_hint_store.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DescriptionHintStore store;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    store = DescriptionHintStore(database);
  });

  tearDown(() => database.close());

  Future<void> record(
    String owner,
    String description, {
    String kind = 'EXPENSE',
    DateTime? at,
  }) => store.record(
    ownerId: owner,
    kind: kind,
    description: description,
    categoryId: 'c1',
    walletId: 'w1',
    scope: 'HOUSEHOLD',
    privacyMode: 'HOUSEHOLD_VISIBLE',
    at: at ?? DateTime(2026, 11, 20),
  );

  Map<String, dynamic> seed(String description, int count, String lastUsed) => {
    'description': description,
    'kind': 'EXPENSE',
    'categoryId': 'c1',
    'walletId': 'w1',
    'scope': 'HOUSEHOLD',
    'privacy': 'HOUSEHOLD_VISIBLE',
    'useCount': count,
    'lastUsed': lastUsed,
  };

  test('record inserts then increments the same combination', () async {
    await record('a', 'Indomaret 12/11', at: DateTime(2026, 11, 1));
    await record('a', 'INDOMARET', at: DateTime(2026, 11, 5));
    final hints = await store.forOwner('a');
    expect(hints, hasLength(1));
    expect(hints.single.descriptionKey, 'indomaret');
    expect(hints.single.useCount, 2);
    expect(hints.single.lastUsedAt, DateTime(2026, 11, 5));
  });

  test('record ignores descriptions without letters and transfers', () async {
    await record('a', '12345');
    await record('a', 'Pindah dana', kind: 'TRANSFER');
    expect(await store.forOwner('a'), isEmpty);
  });

  test('keys shorter than three letters are not stored', () async {
    await record('a', 'Ab 12');
    await store.mergeSeed('a', [seed('e', 4, '2026-11-02')]);
    expect(await store.forOwner('a'), isEmpty);
  });

  test("forOwner returns only that owner's hints", () async {
    await record('a', 'Indomaret');
    await record('b', 'Alfamart');
    final hints = await store.forOwner('a');
    expect(hints.map((h) => h.descriptionKey), ['indomaret']);
  });

  test('mergeSeed keeps the larger count and later date', () async {
    for (var i = 0; i < 3; i++) {
      await record('a', 'Indomaret', at: DateTime(2026, 11, 20));
    }
    await store.mergeSeed('a', [seed('Indomaret', 2, '2026-11-25')]);
    final hint = (await store.forOwner('a')).single;
    expect(hint.useCount, 3);
    expect(hint.lastUsedAt, DateTime(2026, 11, 25));
  });

  test('mergeSeed sums raw descriptions that normalize to one key', () async {
    await store.mergeSeed('a', [
      seed('Indomaret 01', 2, '2026-11-02'),
      seed('INDOMARET', 3, '2026-11-03'),
    ]);
    final hint = (await store.forOwner('a')).single;
    expect(hint.useCount, 5);
    expect(hint.lastUsedAt, DateTime(2026, 11, 3));
  });

  test('clearUserScopedData removes hints', () async {
    await record('a', 'Indomaret');
    await database.clearUserScopedData();
    expect(await store.forOwner('a'), isEmpty);
  });

  test('schema version is 4', () {
    expect(database.schemaVersion, 4);
  });
}
