import 'dart:async';
import 'dart:convert';

import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/core/sync/sync_providers.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/notifications/application/notification_providers.dart';
import 'package:bekara/features/notifications/data/notification_scheduler.dart';
import 'package:bekara/features/notifications/data/notification_settings.dart';
import 'package:bekara/features/notifications/data/recurring_occurrence_cache.dart';
import 'package:bekara/features/notifications/domain/notification_schedule.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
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

class TestUserId extends CurrentUserIdNotifier {
  @override
  String? build() => 'me';

  void set(String? id) => state = id;
}

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late tz.Location jakarta;

  setUpAll(() {
    tzdata.initializeTimeZones();
    jakarta = tz.getLocation('Asia/Jakarta');
  });

  late AppDatabase db;
  late FakeScheduler scheduler;
  late InMemoryThemePreferences prefs;
  late StreamController<SyncStatus> sync;
  late ProviderContainer container;
  late int remoteRefreshes;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    scheduler = FakeScheduler(jakarta);
    prefs = InMemoryThemePreferences();
    sync = StreamController<SyncStatus>.broadcast();
    remoteRefreshes = 0;
    await db
        .into(db.localCreditAccounts)
        .insert(
          LocalCreditAccountsCompanion.insert(
            id: 'acc',
            householdId: 'hh',
            payloadJson: jsonEncode({'id': 'acc', 'accountName': 'BCA'}),
            updatedAt: DateTime(2026, 12, 1),
          ),
        );
    await db
        .into(db.localCreditBills)
        .insert(
          LocalCreditBillsCompanion.insert(
            id: 'bill',
            creditAccountId: 'acc',
            householdId: 'hh',
            payloadJson: jsonEncode({'outstanding': '500000.00'}),
            dueDate: Value(DateTime(2026, 12, 10)),
            status: 'OPEN',
            updatedAt: DateTime(2026, 12, 1),
          ),
        );
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        themePreferencesProvider.overrideWithValue(prefs),
        notificationSchedulerProvider.overrideWithValue(scheduler),
        currentUserIdProvider.overrideWith(TestUserId.new),
        syncStatusProvider.overrideWith((ref) => sync.stream),
        notificationClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 1, 3), // 10:00 WIB
        ),
        notificationRemoteRefreshProvider.overrideWithValue(
          (userId, householdId) async => remoteRefreshes++,
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await sync.close();
    await db.close();
  });

  ProviderSubscription<NotificationRescheduler?> start() {
    final sub = container.listen(
      notificationSchedulingProvider('hh'),
      (_, _) {},
    );
    return sub;
  }

  test('jadwal awal dari cache lokal, izin diminta sekali', () async {
    start();
    await settle();
    expect(scheduler.permissionRequests, 1);
    final items = scheduler.schedules.last;
    expect(items.map((i) => i.title), [
      'Sudah catat pengeluaran hari ini?',
      'Tagihan BCA jatuh tempo besok · Rp 500.000',
    ]);
    expect(items.last.at, tz.TZDateTime(jakarta, 2026, 12, 9, 8));
    expect(await prefs.read('notif.permissionAsked'), 'true');
  });

  test('izin yang pernah ditolak tidak diminta lagi', () async {
    await prefs.write('notif.permissionAsked', 'true');
    start();
    await settle();
    expect(scheduler.permissionRequests, 0);
    expect(scheduler.schedules, isNotEmpty);
  });

  test('sinkron sukses: segarkan data server lalu jadwalkan ulang', () async {
    start();
    await settle();
    sync.add(SyncStatus(lastSuccessAt: DateTime(2026, 12, 1, 9)));
    await settle();
    // The first status is the app start.
    expect(remoteRefreshes, 0);
    final before = scheduler.schedules.length;

    sync.add(SyncStatus(lastSuccessAt: DateTime(2026, 12, 1, 9, 30)));
    await settle();
    expect(remoteRefreshes, 1);
    expect(scheduler.schedules.length, greaterThan(before));

    // Same lastSuccessAt (e.g. queue count change): nothing.
    final count = scheduler.schedules.length;
    sync.add(
      SyncStatus(lastSuccessAt: DateTime(2026, 12, 1, 9, 30), pendingCount: 1),
    );
    await settle();
    expect(scheduler.schedules.length, count);
  });

  test('sakelar diubah: jadwal ulang tanpa jenis yang dimatikan', () async {
    start();
    await settle();
    await container
        .read(notificationSettingsProvider.notifier)
        .setCreditBills(false);
    await settle();
    expect(scheduler.schedules.last.map((i) => i.target), [
      NotificationTarget.record,
    ]);
  });

  test('cache tagihan rutin berubah: ikut dijadwalkan', () async {
    start();
    await settle();
    await container.read(recurringOccurrenceCacheProvider).save('me', [
      {
        'occurrenceId': 'o1',
        'name': 'Internet',
        'dueDate': '2026-12-03',
        'estimatedAmount': '300000',
        'status': 'PENDING',
      },
    ]);
    await settle();
    expect(
      scheduler.schedules.last.map((i) => i.title),
      contains('Internet jatuh tempo hari ini · perkiraan Rp 300.000'),
    );
  });

  test('tagihan kredit lunas di cache: tidak dijadwalkan lagi', () async {
    start();
    await settle();
    await (db.update(db.localCreditBills)..where((r) => r.id.equals('bill')))
        .write(const LocalCreditBillsCompanion(status: Value('PAID')));
    await settle();
    expect(scheduler.schedules.last.map((i) => i.target), [
      NotificationTarget.record,
    ]);
  });

  test('sudah mencatat hari ini: pengingat harian mulai besok', () async {
    start();
    await settle();
    await db
        .into(db.localTransactions)
        .insert(
          LocalTransactionsCompanion.insert(
            localId: 't1',
            ownerUserId: 'me',
            kind: 'EXPENSE',
            status: 'POSTED',
            scope: 'HOUSEHOLD',
            privacy: 'SHARED',
            isOwner: true,
            transactionDate: DateTime(2026, 12, 1),
            amount: '10000',
            syncState: 'SYNCED',
            updatedAt: DateTime(2026, 12, 1),
          ),
        );
    await settle();
    final daily = scheduler.schedules.last.firstWhere(
      (i) => i.id == dailyReminderId,
    );
    expect(daily.at, tz.TZDateTime(jakarta, 2026, 12, 2, 20));
  });

  test('keluar akun: semua dibatalkan', () async {
    container.listen(notificationSignOutProvider, (_, _) {});
    start();
    await settle();
    (container.read(currentUserIdProvider.notifier) as TestUserId).set(null);
    await settle();
    expect(scheduler.cancelAllCount, 1);
  });

  test('ketukan notifikasi: peluncuran lalu ketukan berikutnya', () async {
    scheduler.launchTarget = NotificationTarget.credit;
    final taps = <NotificationTarget?>[];
    container.listen(
      pendingNotificationTapProvider,
      (_, next) => taps.add(next),
      fireImmediately: true,
    );
    expect(taps, [NotificationTarget.credit]);
    expect(
      container.read(pendingNotificationTapProvider.notifier).consume(),
      NotificationTarget.credit,
    );
    scheduler.tapController.add(NotificationTarget.cashFlow);
    await settle();
    expect(taps.last, NotificationTarget.cashFlow);
  });

  test('tanpa plugin: tidak menjadwalkan apa pun', () async {
    final noop = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        currentUserIdProvider.overrideWith(TestUserId.new),
      ],
    );
    addTearDown(noop.dispose);
    expect(
      noop.read(notificationSchedulingProvider('hh')),
      isNull,
    );
  });
}
