import 'package:timezone/timezone.dart' as tz;

import '../../../ui/money.dart';

/// Ids below this are fixed ids; ids of bills are hashed above it.
const reservedNotificationIds = 1000;

/// "Kirim contoh notifikasi".
const sampleNotificationId = 2;

/// Reminders are scheduled this far ahead; each sync or app start moves the
/// window forward.
const scheduleHorizon = Duration(days: 30);

/// Bills are reminded at this hour (WIB).
const billReminderHour = 8;

/// Where a tap on the notification leads.
enum NotificationTarget {
  credit('kredit'),
  cashFlow('cashflow'),
  record('catat');

  const NotificationTarget(this.payload);

  final String payload;

  static NotificationTarget? fromPayload(String? payload) {
    for (final target in values) {
      if (target.payload == payload) return target;
    }
    return null;
  }
}

class NotificationPrefs {
  const NotificationPrefs({
    this.creditBills = true,
    this.recurringBills = true,
    this.dailyReminder = true,
    this.dailyHour = 20,
    this.dailyMinute = 0,
  });

  final bool creditBills;
  final bool recurringBills;
  final bool dailyReminder;
  final int dailyHour;
  final int dailyMinute;

  NotificationPrefs copyWith({
    bool? creditBills,
    bool? recurringBills,
    bool? dailyReminder,
    int? dailyHour,
    int? dailyMinute,
  }) => NotificationPrefs(
    creditBills: creditBills ?? this.creditBills,
    recurringBills: recurringBills ?? this.recurringBills,
    dailyReminder: dailyReminder ?? this.dailyReminder,
    dailyHour: dailyHour ?? this.dailyHour,
    dailyMinute: dailyMinute ?? this.dailyMinute,
  );

  /// "20:00".
  String get timeLabel =>
      '${dailyHour.toString().padLeft(2, '0')}:'
      '${dailyMinute.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is NotificationPrefs &&
      other.creditBills == creditBills &&
      other.recurringBills == recurringBills &&
      other.dailyReminder == dailyReminder &&
      other.dailyHour == dailyHour &&
      other.dailyMinute == dailyMinute;

  @override
  int get hashCode => Object.hash(
    creditBills,
    recurringBills,
    dailyReminder,
    dailyHour,
    dailyMinute,
  );
}

/// A credit card / PayLater bill from the local cache.
class CreditBillDue {
  const CreditBillDue({
    required this.billId,
    required this.accountName,
    required this.dueDate,
    required this.outstanding,
    required this.status,
  });

  final String billId;
  final String accountName;

  /// Calendar date (time ignored).
  final DateTime dueDate;
  final num outstanding;

  /// `billing_period_status`.
  final String status;
}

/// A recurring bill occurrence from Cash Flow.
class RecurringDue {
  const RecurringDue({
    required this.occurrenceId,
    required this.name,
    required this.dueDate,
    required this.estimatedAmount,
    required this.status,
  });

  final String occurrenceId;
  final String name;

  /// Calendar date (time ignored).
  final DateTime dueDate;
  final num estimatedAmount;

  /// `PENDING`, `PAID`, `SKIPPED`, ...
  final String status;
}

class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.target,
  });

  final int id;
  final tz.TZDateTime at;
  final String title;
  final String body;
  final NotificationTarget target;

  @override
  String toString() => 'PlannedNotification($id, $at, $title)';
}

const _settledBillStatuses = {'PAID', 'CANCELLED'};

/// A notification id derived from [key] (FNV-1a), stable across runs and
/// never one of the fixed ids.
int stableNotificationId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  const range = 0x7fffffff - reservedNotificationIds;
  return reservedNotificationIds + hash % range;
}

/// The reminders to schedule from local data.
///
/// Credit bills that are not settled and still have something to pay are
/// reminded the day before the due date at 08:00; `PENDING` recurring bill
/// occurrences on the due date at 08:00; the daily reminder at the chosen time
/// of every day, except today when something was already recorded today.
/// The daily reminder is one notification per day (not a repeating one) so
/// that today can be skipped. Times are in [location] (Asia/Jakarta in the
/// app; defaults to the location of [now]). Times not after [now] or beyond
/// [horizon] are left out.
List<PlannedNotification> buildSchedule({
  required tz.TZDateTime now,
  required NotificationPrefs prefs,
  required List<CreditBillDue> bills,
  required List<RecurringDue> occurrences,
  required bool recordedToday,
  tz.Location? location,
  Duration horizon = scheduleHorizon,
}) {
  final zone = location ?? now.location;
  final current = tz.TZDateTime.from(now, zone);
  final end = current.add(horizon);
  bool inWindow(tz.TZDateTime at) => at.isAfter(current) && !at.isAfter(end);
  tz.TZDateTime at(DateTime day, int hour, [int minute = 0]) =>
      tz.TZDateTime(zone, day.year, day.month, day.day, hour, minute);

  final result = <(int, PlannedNotification)>[];
  if (prefs.creditBills) {
    for (final bill in bills) {
      if (_settledBillStatuses.contains(bill.status)) continue;
      if (bill.outstanding <= 0) continue;
      final day = DateTime(
        bill.dueDate.year,
        bill.dueDate.month,
        bill.dueDate.day - 1,
      );
      final time = at(day, billReminderHour);
      if (!inWindow(time)) continue;
      result.add((
        0,
        PlannedNotification(
          id: stableNotificationId('credit:${bill.billId}'),
          at: time,
          title:
              'Tagihan ${bill.accountName} jatuh tempo besok · '
              '${formatRupiah(bill.outstanding)}',
          body: 'Ketuk untuk membuka Kredit.',
          target: NotificationTarget.credit,
        ),
      ));
    }
  }
  if (prefs.recurringBills) {
    for (final item in occurrences) {
      if (item.status != 'PENDING') continue;
      final time = at(item.dueDate, billReminderHour);
      if (!inWindow(time)) continue;
      result.add((
        1,
        PlannedNotification(
          id: stableNotificationId('recurring:${item.occurrenceId}'),
          at: time,
          title:
              '${item.name} jatuh tempo hari ini · perkiraan '
              '${formatRupiah(item.estimatedAmount)}',
          body: 'Ketuk untuk membuka Cash Flow.',
          target: NotificationTarget.cashFlow,
        ),
      ));
    }
  }
  if (prefs.dailyReminder) {
    for (var day = recordedToday ? 1 : 0; ; day++) {
      final date = DateTime(current.year, current.month, current.day + day);
      final time = at(date, prefs.dailyHour, prefs.dailyMinute);
      if (time.isAfter(end)) break;
      if (!inWindow(time)) continue;
      result.add((
        2,
        PlannedNotification(
          id: stableNotificationId('daily:${_dateKey(date)}'),
          at: time,
          title: dailyReminderTitle,
          body: 'Ketuk untuk mencatat.',
          target: NotificationTarget.record,
        ),
      ));
    }
  }
  result.sort((left, right) {
    final byTime = left.$2.at.compareTo(right.$2.at);
    if (byTime != 0) return byTime;
    final byKind = left.$1.compareTo(right.$1);
    if (byKind != 0) return byKind;
    return left.$2.id.compareTo(right.$2.id);
  });
  return [for (final item in result) item.$2];
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

const dailyReminderTitle = 'Sudah catat pengeluaran hari ini?';

/// "Kirim contoh notifikasi" (shown at once; a tap opens the Catat form).
PlannedNotification sampleNotification(
  tz.TZDateTime now,
  NotificationPrefs prefs,
) => PlannedNotification(
  id: sampleNotificationId,
  at: now,
  title: dailyReminderTitle,
  body: 'Ketuk untuk mencatat. Pengingat harian ${prefs.timeLabel}.',
  target: NotificationTarget.record,
);
