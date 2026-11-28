import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/data/description_hint_store.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DescriptionHintStore store;
  late InMemoryThemePreferences preferences;
  late DateTime now;
  late int fetches;
  late bool failFetch;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    store = DescriptionHintStore(database);
    preferences = InMemoryThemePreferences();
    now = DateTime(2026, 11, 29, 8);
    fetches = 0;
    failFetch = false;
  });

  tearDown(() => database.close());

  DescriptionHintSeeder seeder() => DescriptionHintSeeder(
    store: store,
    preferences: preferences,
    clock: () => now,
    fetch: () async {
      fetches++;
      if (failFetch) throw Exception('offline');
      return [
        {
          'description': 'Indomaret',
          'kind': 'EXPENSE',
          'categoryId': 'c1',
          'walletId': 'w1',
          'scope': 'HOUSEHOLD',
          'privacy': 'HOUSEHOLD_VISIBLE',
          'useCount': 4,
          'lastUsed': '2026-11-20',
        },
      ];
    },
  );

  test('seeds when never seeded and records the time', () async {
    expect(await seeder().seedIfDue('a'), isTrue);
    expect((await store.forOwner('a')).single.useCount, 4);
    expect(
      await preferences.read(DescriptionHintSeeder.keyFor('a')),
      now.toIso8601String(),
    );
  });

  test('skips within 24 hours', () async {
    final instance = seeder();
    await instance.seedIfDue('a');
    now = now.add(const Duration(hours: 23));
    expect(await instance.seedIfDue('a'), isFalse);
    expect(fetches, 1);
    now = now.add(const Duration(hours: 2));
    expect(await instance.seedIfDue('a'), isTrue);
    expect(fetches, 2);
  });

  test('seed runs for a second user on the same day', () async {
    final instance = seeder();
    expect(await instance.seedIfDue('a'), isTrue);
    expect(await instance.seedIfDue('b'), isTrue);
    expect(fetches, 2);
  });

  test('fetch failure leaves seed due', () async {
    final instance = seeder();
    failFetch = true;
    expect(await instance.seedIfDue('a'), isFalse);
    expect(await preferences.read(DescriptionHintSeeder.keyFor('a')), isNull);
    failFetch = false;
    expect(await instance.seedIfDue('a'), isTrue);
    expect(fetches, 2);
  });

  test(
    'returning to an account whose hints were cleared reseeds the same day',
    () async {
      final instance = seeder();
      expect(await instance.seedIfDue('a'), isTrue);
      expect(await instance.seedIfDue('b'), isTrue);
      // Account switch back to A wipes the local cache (claimLocalData).
      await database.clearUserScopedData();
      now = now.add(const Duration(hours: 1));
      expect(await instance.seedIfDue('a'), isTrue);
      expect(await store.forOwner('a'), hasLength(1));
    },
  );
}
