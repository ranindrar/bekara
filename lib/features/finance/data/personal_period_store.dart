import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme_preferences.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';

/// The personal period start day of each user on this phone.
///
/// `sync_pull` does not carry `member_period_settings`, so the day is taken
/// from the user's current PERSONAL period whenever Cash Flow loads it, and
/// "Periode ini" with Cakupan Pribadi falls back to the household day until
/// then.
class PersonalPeriodStore {
  const PersonalPeriodStore(this._preferences);

  final ThemePreferences _preferences;

  static String _key(String userId) => 'personal_period_start_day.$userId';

  Future<int?> read(String userId) async {
    final value = int.tryParse(await _preferences.read(_key(userId)) ?? '');
    return value != null && value >= 1 && value <= 31 ? value : null;
  }

  /// Stores the start day of a period starting on [start]. A stored day that
  /// was clamped to [start] (31 → 28 Feb) is kept.
  Future<int> rememberFromPeriodStart(String userId, DateTime start) async {
    final stored = await read(userId);
    if (stored != null) {
      final clamped = CashFlowRules.clampedDate(
        start.year,
        start.month,
        stored,
      );
      if (clamped.year == start.year &&
          clamped.month == start.month &&
          clamped.day == start.day) {
        return stored;
      }
    }
    await _preferences.write(_key(userId), '${start.day}');
    return start.day;
  }
}

final personalPeriodStoreProvider = Provider<PersonalPeriodStore>(
  (ref) => PersonalPeriodStore(ref.watch(themePreferencesProvider)),
);
