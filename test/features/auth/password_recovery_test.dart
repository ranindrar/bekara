import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/features/auth/application/password_recovery.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('begin persists flag and end clears it', () async {
    final prefs = InMemoryThemePreferences();
    final container = ProviderContainer(
      overrides: [themePreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(passwordRecoveryProvider), isFalse);
    await container.read(passwordRecoveryProvider.notifier).begin();
    expect(container.read(passwordRecoveryProvider), isTrue);
    expect(await prefs.read(recoveryPendingKey), '1');

    await container.read(passwordRecoveryProvider.notifier).end();
    expect(container.read(passwordRecoveryProvider), isFalse);
    expect(await prefs.read(recoveryPendingKey), '0');
  });

  test('initial state comes from the start-up flag', () {
    final container = ProviderContainer(
      overrides: [
        themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
        initialPasswordRecoveryProvider.overrideWithValue(true),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(passwordRecoveryProvider), isTrue);
  });

  test('flag with a session keeps recovery pending', () async {
    final prefs = InMemoryThemePreferences();
    await prefs.write(recoveryPendingKey, '1');

    expect(await loadRecoveryPending(prefs, hasSession: () => true), isTrue);
    expect(await prefs.read(recoveryPendingKey), '1');
  });

  test('flag without a session is cleared', () async {
    final prefs = InMemoryThemePreferences();
    await prefs.write(recoveryPendingKey, '1');

    expect(await loadRecoveryPending(prefs, hasSession: () => false), isFalse);
    expect(await prefs.read(recoveryPendingKey), '0');
  });

  test('no flag => not pending', () async {
    final prefs = InMemoryThemePreferences();
    expect(await loadRecoveryPending(prefs, hasSession: () => true), isFalse);
    await prefs.write(recoveryPendingKey, '0');
    expect(await loadRecoveryPending(prefs, hasSession: () => true), isFalse);
  });

  test('unreadable flag => not pending', () async {
    expect(
      await loadRecoveryPending(
        _UnreadablePreferences(),
        hasSession: () => true,
      ),
      isFalse,
    );
  });
}

class _UnreadablePreferences extends InMemoryThemePreferences {
  @override
  Future<String?> read(String key) async => throw StateError('broken');
}
