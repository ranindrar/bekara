import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/features/notifications/data/notification_settings.dart';
import 'package:bekara/features/notifications/data/recurring_occurrence_cache.dart';
import 'package:bekara/features/notifications/domain/notification_schedule.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationSettingsController', () {
    late InMemoryThemePreferences prefs;
    late ProviderContainer container;

    setUp(() {
      prefs = InMemoryThemePreferences();
      container = ProviderContainer(
        overrides: [themePreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
    });

    test('bawaan: tiga sakelar aktif, jam 20:00', () async {
      final value = await container.read(notificationSettingsProvider.future);
      expect(value, const NotificationPrefs());
      expect(value.creditBills && value.recurringBills, isTrue);
      expect(value.dailyReminder, isTrue);
      expect(value.timeLabel, '20:00');
    });

    test('perubahan disimpan dan dimuat ulang', () async {
      await container.read(notificationSettingsProvider.future);
      final controller = container.read(notificationSettingsProvider.notifier);
      await controller.setCreditBills(false);
      await controller.setRecurringBills(false);
      await controller.setDailyReminder(false);
      await controller.setDailyTime(6, 5);
      expect(
        container.read(notificationSettingsProvider).value,
        const NotificationPrefs(
          creditBills: false,
          recurringBills: false,
          dailyReminder: false,
          dailyHour: 6,
          dailyMinute: 5,
        ),
      );

      final fresh = ProviderContainer(
        overrides: [themePreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(fresh.dispose);
      final loaded = await fresh.read(notificationSettingsProvider.future);
      expect(loaded.creditBills, isFalse);
      expect(loaded.timeLabel, '06:05');
    });

    test('jam rusak kembali ke 20:00', () async {
      await prefs.write('notif.dailyTime', '99:x');
      final value = await container.read(notificationSettingsProvider.future);
      expect(value.timeLabel, '20:00');
    });
  });

  group('RecurringOccurrenceCache', () {
    test('per user, baris rusak diabaikan, memberi tahu perubahan', () async {
      final cache = RecurringOccurrenceCache(InMemoryThemePreferences());
      final changes = <String>[];
      final sub = cache.changes.listen(changes.add);
      addTearDown(sub.cancel);

      await cache.save('u1', [
        {
          'occurrenceId': 'o1',
          'name': 'Listrik',
          'dueDate': '2026-12-05',
          'estimatedAmount': '350000.00',
          'status': 'PENDING',
          'wallet': 'BCA',
        },
        {'occurrenceId': 'bad', 'name': 'Tanpa tanggal', 'status': 'PENDING'},
      ]);
      await Future<void>.delayed(Duration.zero);

      final rows = await cache.read('u1');
      expect(rows, hasLength(1));
      expect(rows.single.occurrenceId, 'o1');
      expect(rows.single.name, 'Listrik');
      expect(rows.single.dueDate, DateTime(2026, 12, 5));
      expect(rows.single.estimatedAmount, 350000);
      expect(rows.single.status, 'PENDING');
      expect(await cache.read('u2'), isEmpty);
      expect(changes, ['u1']);
    });

    test('isi rusak dibaca sebagai kosong', () async {
      final prefs = InMemoryThemePreferences();
      await prefs.write('notif.recurring.u1', 'bukan json');
      expect(await RecurringOccurrenceCache(prefs).read('u1'), isEmpty);
    });
  });
}
