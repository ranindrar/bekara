import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme_preferences.dart';
import '../domain/notification_schedule.dart';

/// Recurring bill occurrences of each user, as last fetched from Cash Flow.
///
/// Cash Flow still reads the server, so the reminders of recurring bills use
/// this copy; before the first fetch there are none.
class RecurringOccurrenceCache {
  RecurringOccurrenceCache(this._preferences);

  final ThemePreferences _preferences;
  final _changes = StreamController<String>.broadcast();

  /// The user id whenever that user's copy is replaced.
  Stream<String> get changes => _changes.stream;

  static String _key(String userId) => 'notif.recurring.$userId';

  /// Replaces [userId]'s copy with the `list_recurring_obligations` rows.
  Future<void> save(String userId, List<Map<String, dynamic>> rows) async {
    final kept = [
      for (final row in rows)
        if (_parse(row) case final item?)
          {
            'occurrenceId': item.occurrenceId,
            'name': item.name,
            'dueDate': '${row['dueDate']}',
            'estimatedAmount': '${row['estimatedAmount']}',
            'status': item.status,
          },
    ];
    await _preferences.write(_key(userId), jsonEncode(kept));
    if (!_changes.isClosed) _changes.add(userId);
  }

  Future<List<RecurringDue>> read(String userId) async {
    final raw = await _preferences.read(_key(userId));
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final row in list)
          if (row is Map) ?_parse(Map<String, dynamic>.from(row)),
      ];
    } on FormatException {
      return const [];
    }
  }

  static RecurringDue? _parse(Map<String, dynamic> row) {
    final id = row['occurrenceId'];
    final name = row['name'];
    final due = DateTime.tryParse('${row['dueDate']}');
    final status = row['status'];
    if (id is! String || name is! String || due == null || status is! String) {
      return null;
    }
    return RecurringDue(
      occurrenceId: id,
      name: name,
      dueDate: DateTime(due.year, due.month, due.day),
      estimatedAmount: num.tryParse('${row['estimatedAmount']}') ?? 0,
      status: status,
    );
  }

  void dispose() => _changes.close();
}

final recurringOccurrenceCacheProvider = Provider<RecurringOccurrenceCache>((
  ref,
) {
  final cache = RecurringOccurrenceCache(ref.watch(themePreferencesProvider));
  ref.onDispose(cache.dispose);
  return cache;
});
