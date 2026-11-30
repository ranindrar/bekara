import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/features/finance/data/personal_period_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late PersonalPeriodStore store;
  setUp(() => store = PersonalPeriodStore(InMemoryThemePreferences()));

  test('remembers the day of the period start, per user', () async {
    expect(await store.read('me'), isNull);
    expect(
      await store.rememberFromPeriodStart('me', DateTime(2026, 11, 25)),
      25,
    );
    expect(await store.read('me'), 25);
    expect(await store.read('partner'), isNull);
  });

  test('keeps a day that was clamped in a short month', () async {
    await store.rememberFromPeriodStart('me', DateTime(2026, 1, 31));
    expect(
      await store.rememberFromPeriodStart('me', DateTime(2026, 2, 28)),
      31,
    );
    expect(await store.read('me'), 31);
  });

  test('a different start replaces the stored day', () async {
    await store.rememberFromPeriodStart('me', DateTime(2026, 1, 31));
    expect(await store.rememberFromPeriodStart('me', DateTime(2026, 3, 1)), 1);
    expect(await store.read('me'), 1);
  });
}
