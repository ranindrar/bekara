import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../app/theme/theme_preferences.dart';
import '../../../core/database/app_database.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../cash_flow/data/cash_flow_service.dart';
import '../../credit/data/credit_service.dart';
import '../data/notification_scheduler.dart';
import '../data/notification_settings.dart';
import '../data/recurring_occurrence_cache.dart';
import '../domain/notification_schedule.dart';

const _permissionAskedKey = 'notif.permissionAsked';

/// Server copies (recurring bills, credit bills) are refreshed after a sync
/// at most this often.
const remoteRefreshInterval = Duration(minutes: 30);

final notificationClockProvider = Provider<DateTime Function()>(
  (_) => DateTime.now,
);

/// What the schedule is built from.
class NotificationInputs {
  const NotificationInputs({
    this.bills = const [],
    this.occurrences = const [],
    this.recordedToday = false,
  });

  final List<CreditBillDue> bills;
  final List<RecurringDue> occurrences;
  final bool recordedToday;
}

/// Reads the local copies: credit bills of [householdId] (with the account
/// names), [userId]'s recurring bill occurrences, and whether [userId]
/// recorded a transaction dated [today].
Future<NotificationInputs> loadNotificationInputs({
  required AppDatabase db,
  required RecurringOccurrenceCache cache,
  required String userId,
  required String householdId,
  required DateTime today,
}) async {
  final accounts = await (db.select(
    db.localCreditAccounts,
  )..where((row) => row.householdId.equals(householdId))).get();
  final names = <String, String>{};
  for (final account in accounts) {
    try {
      final payload = jsonDecode(account.payloadJson) as Map;
      names[account.id] = '${payload['accountName'] ?? ''}';
    } on Object {
      // A broken row keeps the generic name below.
    }
  }
  final billRows = await (db.select(
    db.localCreditBills,
  )..where((row) => row.householdId.equals(householdId))).get();
  final bills = <CreditBillDue>[];
  for (final row in billRows) {
    final due = row.dueDate;
    if (due == null) continue;
    num outstanding = 0;
    try {
      final payload = jsonDecode(row.payloadJson) as Map;
      outstanding = num.tryParse('${payload['outstanding']}') ?? 0;
    } on Object {
      continue;
    }
    final name = names[row.creditAccountId];
    bills.add(
      CreditBillDue(
        billId: row.id,
        accountName: name == null || name.isEmpty ? 'kartu kredit' : name,
        dueDate: due,
        outstanding: outstanding,
        status: row.status,
      ),
    );
  }
  final start = DateTime(today.year, today.month, today.day);
  final end = DateTime(today.year, today.month, today.day + 1);
  final recorded =
      await (db.selectOnly(db.localTransactions)
            ..addColumns([db.localTransactions.localId])
            ..where(
              db.localTransactions.ownerUserId.equals(userId) &
                  db.localTransactions.transactionDate.isBiggerOrEqualValue(
                    start,
                  ) &
                  db.localTransactions.transactionDate.isSmallerThanValue(end),
            )
            ..limit(1))
          .get();
  return NotificationInputs(
    bills: bills,
    occurrences: await cache.read(userId),
    recordedToday: recorded.isNotEmpty,
  );
}

/// Rebuilds the phone's schedule. Calls are coalesced: while one runs, any
/// number of requests lead to exactly one more run.
class NotificationRescheduler {
  NotificationRescheduler({
    required this.scheduler,
    required this.loadPrefs,
    required this.loadInputs,
    required this.clock,
    this.refreshRemote,
  });

  final NotificationScheduler scheduler;
  final Future<NotificationPrefs> Function() loadPrefs;
  final Future<NotificationInputs> Function(DateTime today) loadInputs;
  final DateTime Function() clock;

  /// Refetches the server copies (recurring and credit bills); null offline
  /// or without a server.
  final Future<void> Function()? refreshRemote;

  Future<void>? _running;
  bool _again = false;
  bool _disposed = false;
  DateTime? _lastRemoteRefresh;

  /// Rebuilds the schedule now, or once more after the run in progress.
  Future<void> request() {
    if (_disposed) return Future.value();
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final next = _loop();
    _running = next;
    return next;
  }

  /// After a successful sync: refresh the server copies (at most every
  /// [remoteRefreshInterval]) and rebuild.
  Future<void> afterSync() async {
    final refresh = refreshRemote;
    final now = clock();
    final last = _lastRemoteRefresh;
    if (refresh != null &&
        (last == null || now.difference(last) >= remoteRefreshInterval)) {
      _lastRemoteRefresh = now;
      try {
        await refresh();
      } on Object catch (error) {
        // Offline or refused: the reminders use the copies already here.
        AppLogger.info(
          'Reminder data refresh failed: $error',
          name: 'bekara.notif',
        );
      }
    }
    await request();
  }

  Future<void> _loop() async {
    try {
      do {
        _again = false;
        await _runOnce();
      } while (_again && !_disposed);
    } finally {
      _running = null;
    }
  }

  Future<void> _runOnce() async {
    try {
      final now = tz.TZDateTime.from(clock(), scheduler.location);
      final prefs = await loadPrefs();
      final inputs = await loadInputs(DateTime(now.year, now.month, now.day));
      if (_disposed) return;
      await scheduler.replacePending(
        buildSchedule(
          now: now,
          prefs: prefs,
          bills: inputs.bills,
          occurrences: inputs.occurrences,
          recordedToday: inputs.recordedToday,
        ),
      );
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Reminders could not be scheduled',
        error,
        stackTrace,
        name: 'bekara.notif',
      );
    }
  }

  void dispose() => _disposed = true;
}

/// Refetches the recurring bill occurrences and the credit bills of every
/// account into their local copies. Null without a server.
final notificationRemoteRefreshProvider =
    Provider<Future<void> Function(String userId, String householdId)?>((ref) {
      final client = ref.watch(supabaseClientProvider);
      if (client == null) return null;
      final db = ref.watch(appDatabaseProvider);
      final cache = ref.watch(recurringOccurrenceCacheProvider);
      return (userId, householdId) async {
        if (ref.read(currentUserIdProvider) != userId) return;
        await cache.save(userId, await CashFlowService(client).obligations());
        final credit = CreditService(
          client,
          db,
          currentUserId: () => ref.read(currentUserIdProvider),
        );
        final dashboard = await credit.dashboard(householdId);
        if (dashboard['offline'] == true) return;
        for (final account in dashboard['accounts'] as List? ?? const []) {
          final id = (account as Map)['id'];
          if (id is String) await credit.bills(id, householdId);
        }
      };
    });

/// Keeps the reminders of the signed-in user in [householdId] scheduled:
/// on start, after each successful sync, and whenever the settings, the
/// recurring bill copy, the credit bill cache or today's transactions
/// change. The first time, Android 13+ is asked for the notification
/// permission. Does nothing without a working notification plugin.
final notificationSchedulingProvider = Provider.autoDispose
    .family<NotificationRescheduler?, String>((ref, householdId) {
      final scheduler = ref.watch(notificationSchedulerProvider);
      if (!scheduler.enabled) return null;
      final userId = ref.watch(currentUserIdProvider);
      if (userId == null) return null;
      final db = ref.watch(appDatabaseProvider);
      final cache = ref.watch(recurringOccurrenceCacheProvider);
      final remote = ref.watch(notificationRemoteRefreshProvider);
      final preferences = ref.watch(themePreferencesProvider);
      final rescheduler = NotificationRescheduler(
        scheduler: scheduler,
        clock: ref.watch(notificationClockProvider),
        // The current state, not `.future`: a settings listener runs before
        // `.future` has the new value.
        loadPrefs: () async =>
            ref.read(notificationSettingsProvider).valueOrNull ??
            await ref.read(notificationSettingsProvider.future),
        loadInputs: (today) => loadNotificationInputs(
          db: db,
          cache: cache,
          userId: userId,
          householdId: householdId,
          today: today,
        ),
        refreshRemote: remote == null
            ? null
            : () => remote(userId, householdId),
      );
      ref.onDispose(rescheduler.dispose);

      ref.listen(syncStatusProvider, (previous, next) {
        final before = previous?.valueOrNull?.lastSuccessAt;
        final after = next.valueOrNull?.lastSuccessAt;
        // The first status is the app start, already handled below.
        if (previous?.valueOrNull == null || after == null) return;
        if (after != before) unawaited(rescheduler.afterSync());
      });
      ref.listen(notificationSettingsProvider, (previous, next) {
        final value = next.valueOrNull;
        if (value != null && previous?.valueOrNull != value) {
          unawaited(rescheduler.request());
        }
      });
      final subscriptions = [
        cache.changes
            .where((id) => id == userId)
            .listen((_) => rescheduler.request()),
        db
            .tableUpdates(
              TableUpdateQuery.onAllTables([
                db.localCreditBills,
                db.localCreditAccounts,
                db.localTransactions,
              ]),
            )
            .listen((_) => rescheduler.request()),
      ];
      ref.onDispose(() {
        for (final subscription in subscriptions) {
          subscription.cancel();
        }
      });

      unawaited(() async {
        await askNotificationPermissionOnce(scheduler, preferences);
        await rescheduler.request();
      }());
      return rescheduler;
    });

/// Asks for the notification permission the first time (after the first
/// sign-in on this phone, or on the first visit of the Notifikasi page).
/// Returns whether notifications are allowed.
Future<bool> askNotificationPermissionOnce(
  NotificationScheduler scheduler,
  ThemePreferences preferences,
) async {
  try {
    if (await scheduler.permissionGranted()) return true;
    if (await preferences.read(_permissionAskedKey) == 'true') return false;
    await preferences.write(_permissionAskedKey, 'true');
    return await scheduler.requestPermission();
  } on Object catch (error, stackTrace) {
    AppLogger.error(
      'Notification permission request failed',
      error,
      stackTrace,
      name: 'bekara.notif',
    );
    return false;
  }
}

/// Cancels every reminder when the user signs out (any way: Keluar, the
/// lock screen, an expired session). Watched by the app root.
final notificationSignOutProvider = Provider<void>((ref) {
  final scheduler = ref.watch(notificationSchedulerProvider);
  if (!scheduler.enabled) return;
  ref.listen(currentUserIdProvider, (previous, next) {
    if (previous != null && next != previous) {
      unawaited(
        scheduler.cancelAll().catchError((Object error) {
          AppLogger.info(
            'Reminders could not be cancelled: $error',
            name: 'bekara.notif',
          );
        }),
      );
    }
  });
});

/// The notification tap still to be handled (the one that launched the app,
/// then each tap while it runs). The home page routes it and calls
/// [PendingNotificationTap.consume].
final pendingNotificationTapProvider =
    NotifierProvider<PendingNotificationTap, NotificationTarget?>(
      PendingNotificationTap.new,
    );

class PendingNotificationTap extends Notifier<NotificationTarget?> {
  @override
  NotificationTarget? build() {
    final scheduler = ref.watch(notificationSchedulerProvider);
    final subscription = scheduler.taps.listen((target) => state = target);
    ref.onDispose(subscription.cancel);
    return scheduler.takeLaunchTarget();
  }

  /// Returns the pending tap and clears it.
  NotificationTarget? consume() {
    final target = state;
    state = null;
    return target;
  }
}
