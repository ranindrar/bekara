import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/logging/app_logger.dart';
import '../domain/notification_schedule.dart';

/// The time zone of every reminder (Bekara is for WIB households).
const notificationTimeZone = 'Asia/Jakarta';

/// Phone notifications, behind an interface so tests can fake them.
abstract class NotificationScheduler {
  /// False when the phone cannot show notifications (tests, non-Android):
  /// automatic scheduling then does nothing.
  bool get enabled;

  /// The location reminders are scheduled in.
  tz.Location get location;

  /// Taps on a notification while the app runs.
  Stream<NotificationTarget> get taps;

  /// The tap that launched the app, once.
  NotificationTarget? takeLaunchTarget();

  Future<bool> permissionGranted();

  /// Asks for `POST_NOTIFICATIONS` (Android 13+). True when granted.
  Future<bool> requestPermission();

  /// Cancels every scheduled (not yet shown) notification and schedules
  /// [items]. Notifications already in the tray stay.
  Future<void> replacePending(List<PlannedNotification> items);

  /// Cancels everything, shown or scheduled (sign-out).
  Future<void> cancelAll();

  /// Shows [item] now.
  Future<void> show(PlannedNotification item);

  /// Opens the app's notification settings of the phone.
  Future<void> openSystemSettings();
}

class NoopNotificationScheduler implements NotificationScheduler {
  NoopNotificationScheduler() : location = tz.UTC;

  @override
  bool get enabled => false;

  @override
  final tz.Location location;

  @override
  Stream<NotificationTarget> get taps => const Stream.empty();

  @override
  NotificationTarget? takeLaunchTarget() => null;

  @override
  Future<bool> permissionGranted() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> replacePending(List<PlannedNotification> items) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> show(PlannedNotification item) async {}

  @override
  Future<void> openSystemSettings() async {}
}

final notificationSchedulerProvider = Provider<NotificationScheduler>(
  (_) => NoopNotificationScheduler(),
);

const _channelId = 'bekara_reminders';
const _channelName = 'Pengingat';
const _channelDescription =
    'Tagihan kredit, tagihan rutin, dan pengingat catat';

/// `flutter_local_notifications` on Android. Alarms are inexact
/// (`inexactAllowWhileIdle`), so no exact-alarm permission is needed; a few
/// minutes late is fine for these reminders.
class PluginNotificationScheduler implements NotificationScheduler {
  PluginNotificationScheduler._(this._plugin, this.location);

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<NotificationTarget>.broadcast();
  NotificationTarget? _launchTarget;

  @override
  final tz.Location location;

  /// Loads the time zones and initializes the plugin; reads the tap that
  /// launched the app.
  static Future<PluginNotificationScheduler> create() async {
    tzdata.initializeTimeZones();
    final location = tz.getLocation(notificationTimeZone);
    tz.setLocalLocation(location);
    final plugin = FlutterLocalNotificationsPlugin();
    final scheduler = PluginNotificationScheduler._(plugin, location);
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_launcher_monochrome'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final target = NotificationTarget.fromPayload(response.payload);
        if (target != null) scheduler._taps.add(target);
      },
    );
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      scheduler._launchTarget = NotificationTarget.fromPayload(
        launch?.notificationResponse?.payload,
      );
    }
    return scheduler;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  bool get enabled => true;

  @override
  Stream<NotificationTarget> get taps => _taps.stream;

  @override
  NotificationTarget? takeLaunchTarget() {
    final target = _launchTarget;
    _launchTarget = null;
    return target;
  }

  @override
  Future<bool> permissionGranted() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<void> replacePending(List<PlannedNotification> items) async {
    await _plugin.cancelAllPendingNotifications();
    for (final item in items) {
      try {
        await _plugin.zonedSchedule(
          id: item.id,
          scheduledDate: item.at,
          notificationDetails: _details(item),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: item.title,
          body: item.body,
          payload: item.target.payload,
          matchDateTimeComponents: item.repeatsDaily
              ? DateTimeComponents.time
              : null,
        );
      } on Object catch (error, stackTrace) {
        // One bad item (e.g. a time that just passed) must not drop the rest.
        AppLogger.error(
          'Notification could not be scheduled',
          error,
          stackTrace,
          name: 'bekara.notif',
        );
      }
    }
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<void> show(PlannedNotification item) => _plugin.show(
    id: item.id,
    title: item.title,
    body: item.body,
    notificationDetails: _details(item),
    payload: item.target.payload,
  );

  @override
  Future<void> openSystemSettings() async {
    await _plugin.openAppNotificationSettings();
  }

  NotificationDetails _details(PlannedNotification item) => NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(
        item.body,
        contentTitle: item.title,
      ),
    ),
  );
}
