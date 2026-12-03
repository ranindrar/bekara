import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/features/notifications/application/notification_providers.dart';
import 'package:bekara/features/notifications/data/notification_scheduler.dart';
import 'package:bekara/features/notifications/data/notification_settings.dart';
import 'package:bekara/features/notifications/domain/notification_schedule.dart';
import 'package:bekara/features/notifications/presentation/notification_settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'fake_notification_scheduler.dart';

void main() {
  late FakeScheduler scheduler;
  late InMemoryThemePreferences prefs;

  setUpAll(tzdata.initializeTimeZones);

  setUp(() {
    scheduler = FakeScheduler(tz.getLocation('Asia/Jakarta'));
    prefs = InMemoryThemePreferences();
  });

  Future<ProviderContainer> pump(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        themePreferencesProvider.overrideWithValue(prefs),
        notificationSchedulerProvider.overrideWithValue(scheduler),
        notificationClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 1, 3),
        ),
      ],
    );
    addTearDown(container.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
          home: const NotificationSettingsPage(),
        ),
      ),
    );
    await t.pumpAndSettle();
    return container;
  }

  bool switchValue(WidgetTester t, String title) => t
      .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title))
      .value;

  testWidgets('tiga sakelar aktif bawaan dan jam 20:00', (t) async {
    scheduler.granted = true;
    await pump(t);
    expect(find.text('Notifikasi'), findsOneWidget);
    for (final title in [
      'Tagihan kredit H-1 · 08:00',
      'Tagihan rutin jatuh tempo · 08:00',
      'Pengingat catat harian',
    ]) {
      expect(switchValue(t, title), isTrue, reason: title);
    }
    expect(find.text('Jam pengingat'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
    expect(find.text('Notifikasi Bekara belum diizinkan'), findsNothing);
    // Already allowed: not asked again.
    expect(scheduler.permissionRequests, 0);
  });

  testWidgets('sakelar disimpan; jam disembunyikan saat harian mati', (
    t,
  ) async {
    scheduler.granted = true;
    final container = await pump(t);
    await t.tap(find.text('Tagihan kredit H-1 · 08:00'));
    await t.tap(find.text('Pengingat catat harian'));
    await t.pumpAndSettle();
    expect(switchValue(t, 'Tagihan kredit H-1 · 08:00'), isFalse);
    expect(find.text('Jam pengingat'), findsNothing);
    final value = container.read(notificationSettingsProvider).value!;
    expect(value.creditBills, isFalse);
    expect(value.dailyReminder, isFalse);
    expect(value.recurringBills, isTrue);
    expect(await prefs.read('notif.creditBills'), 'false');
  });

  testWidgets('ganti jam pengingat lewat pemilih jam', (t) async {
    scheduler.granted = true;
    final container = await pump(t);
    await t.tap(find.text('Jam pengingat'));
    await t.pumpAndSettle();
    // Switch the dial to text input and type 21:30.
    await t.tap(find.byIcon(Icons.keyboard_outlined));
    await t.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), '21');
    await t.enterText(fields.at(1), '30');
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(find.text('21:30'), findsOneWidget);
    expect(
      container.read(notificationSettingsProvider).value!.timeLabel,
      '21:30',
    );
  });

  testWidgets('kirim contoh notifikasi', (t) async {
    scheduler.granted = true;
    await pump(t);
    await t.tap(find.text('Kirim contoh notifikasi'));
    await t.pumpAndSettle();
    final sample = scheduler.shown.single;
    expect(sample.id, sampleNotificationId);
    expect(sample.title, 'Sudah catat pengeluaran hari ini?');
    expect(sample.body, 'Ketuk untuk mencatat. Pengingat harian 20:00.');
    expect(sample.target, NotificationTarget.record);
    expect(find.text('Contoh notifikasi dikirim.'), findsOneWidget);
  });

  testWidgets('izin diminta saat pertama dibuka; ditolak → penjelasan', (
    t,
  ) async {
    scheduler.grantOnRequest = false;
    await pump(t);
    expect(scheduler.permissionRequests, 1);
    expect(find.text('Notifikasi Bekara belum diizinkan'), findsOneWidget);
    await t.tap(find.text('Buka pengaturan'));
    expect(scheduler.openedSettings, 1);

    await t.scrollUntilVisible(find.text('Kirim contoh notifikasi'), 200);
    await t.pumpAndSettle();
    await t.tap(find.text('Kirim contoh notifikasi'));
    await t.pumpAndSettle();
    expect(scheduler.shown, isEmpty);
    expect(
      find.text('Izinkan notifikasi Bekara di pengaturan HP dulu.'),
      findsOneWidget,
    );
  });

  testWidgets('izin diberikan dari pengaturan HP: penjelasan hilang', (
    t,
  ) async {
    scheduler.grantOnRequest = false;
    await pump(t);
    expect(find.text('Notifikasi Bekara belum diizinkan'), findsOneWidget);
    scheduler.granted = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('Notifikasi Bekara belum diizinkan'), findsNothing);
  });

  testWidgets('sudah pernah ditanya: tidak diminta lagi', (t) async {
    await prefs.write('notif.permissionAsked', 'true');
    await pump(t);
    expect(scheduler.permissionRequests, 0);
    expect(find.text('Notifikasi Bekara belum diizinkan'), findsOneWidget);
  });
}
