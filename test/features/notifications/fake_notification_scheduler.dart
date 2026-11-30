import 'dart:async';

import 'package:bekara/features/notifications/data/notification_scheduler.dart';
import 'package:bekara/features/notifications/domain/notification_schedule.dart';
import 'package:timezone/timezone.dart' as tz;

class FakeScheduler implements NotificationScheduler {
  FakeScheduler(this.location);

  final schedules = <List<PlannedNotification>>[];
  final shown = <PlannedNotification>[];
  var cancelAllCount = 0;
  var permissionRequests = 0;
  var openedSettings = 0;
  bool granted = false;
  bool grantOnRequest = true;
  final tapController = StreamController<NotificationTarget>.broadcast();
  NotificationTarget? launchTarget;

  @override
  bool get enabled => true;

  @override
  final tz.Location location;

  @override
  Stream<NotificationTarget> get taps => tapController.stream;

  @override
  NotificationTarget? takeLaunchTarget() {
    final target = launchTarget;
    launchTarget = null;
    return target;
  }

  @override
  Future<bool> permissionGranted() async => granted;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    granted = grantOnRequest;
    return granted;
  }

  @override
  Future<void> replacePending(List<PlannedNotification> items) async {
    schedules.add(items);
  }

  @override
  Future<void> cancelAll() async => cancelAllCount++;

  @override
  Future<void> show(PlannedNotification item) async => shown.add(item);

  @override
  Future<void> openSystemSettings() async => openedSettings++;
}
