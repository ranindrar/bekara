import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme_preferences.dart';
import '../domain/notification_schedule.dart';

const _creditKey = 'notif.creditBills';
const _recurringKey = 'notif.recurringBills';
const _dailyKey = 'notif.dailyReminder';
const _timeKey = 'notif.dailyTime';

/// "Pengaturan → Notifikasi", saved on this phone. Everything is on by
/// default; the daily reminder is at 20:00.
final notificationSettingsProvider =
    AsyncNotifierProvider<NotificationSettingsController, NotificationPrefs>(
      NotificationSettingsController.new,
    );

class NotificationSettingsController extends AsyncNotifier<NotificationPrefs> {
  ThemePreferences get _prefs => ref.read(themePreferencesProvider);

  @override
  Future<NotificationPrefs> build() async {
    final prefs = ref.watch(themePreferencesProvider);
    const defaults = NotificationPrefs();
    bool flag(String? value, bool fallback) =>
        value == null ? fallback : value == 'true';
    final (credit, recurring, daily, time) = await (
      prefs.read(_creditKey),
      prefs.read(_recurringKey),
      prefs.read(_dailyKey),
      prefs.read(_timeKey),
    ).wait;
    final (hour, minute) =
        _parseTime(time) ?? (defaults.dailyHour, defaults.dailyMinute);
    return NotificationPrefs(
      creditBills: flag(credit, defaults.creditBills),
      recurringBills: flag(recurring, defaults.recurringBills),
      dailyReminder: flag(daily, defaults.dailyReminder),
      dailyHour: hour,
      dailyMinute: minute,
    );
  }

  Future<NotificationPrefs> _current() async =>
      state.valueOrNull ?? await future;

  Future<void> setCreditBills(bool on) async {
    state = AsyncData((await _current()).copyWith(creditBills: on));
    await _prefs.write(_creditKey, '$on');
  }

  Future<void> setRecurringBills(bool on) async {
    state = AsyncData((await _current()).copyWith(recurringBills: on));
    await _prefs.write(_recurringKey, '$on');
  }

  Future<void> setDailyReminder(bool on) async {
    state = AsyncData((await _current()).copyWith(dailyReminder: on));
    await _prefs.write(_dailyKey, '$on');
  }

  Future<void> setDailyTime(int hour, int minute) async {
    final next = (await _current()).copyWith(
      dailyHour: hour,
      dailyMinute: minute,
    );
    state = AsyncData(next);
    await _prefs.write(_timeKey, next.timeLabel);
  }
}

(int, int)? _parseTime(String? value) {
  final parts = value?.split(':');
  if (parts == null || parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return (hour, minute);
}
