import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../app/theme/theme_preferences.dart';
import '../../../ui/ui.dart';
import '../application/notification_providers.dart';
import '../data/notification_scheduler.dart';
import '../data/notification_settings.dart';
import '../domain/notification_schedule.dart';

/// Pengaturan → Notifikasi: the three reminders, the daily time, a sample,
/// and what to do when Android notifications are not allowed.
class NotificationSettingsPage extends ConsumerStatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  ConsumerState<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState
    extends ConsumerState<NotificationSettingsPage>
    with WidgetsBindingObserver {
  /// Null until known; only shown when the phone can show notifications.
  bool? _granted;

  NotificationScheduler get _scheduler =>
      ref.read(notificationSchedulerProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _askOnce());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the phone settings, where notifications may now be allowed.
    if (state == AppLifecycleState.resumed) _refreshPermission();
  }

  Future<void> _askOnce() async {
    if (!_scheduler.enabled) return;
    final granted = await askNotificationPermissionOnce(
      _scheduler,
      ref.read(themePreferencesProvider),
    );
    if (mounted) setState(() => _granted = granted);
  }

  Future<void> _refreshPermission() async {
    if (!_scheduler.enabled) return;
    final granted = await _scheduler.permissionGranted();
    if (mounted) setState(() => _granted = granted);
  }

  Future<void> _save(Future<void> Function() action) async {
    try {
      await action();
    } on Object {
      _snack('Pengaturan notifikasi gagal disimpan.');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickTime(NotificationPrefs prefs) async {
    final picked = await showTimePicker(
      context: context,
      helpText: 'Jam pengingat',
      initialTime: TimeOfDay(hour: prefs.dailyHour, minute: prefs.dailyMinute),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    await _save(
      () => ref
          .read(notificationSettingsProvider.notifier)
          .setDailyTime(picked.hour, picked.minute),
    );
  }

  Future<void> _sendSample(NotificationPrefs prefs) async {
    final scheduler = _scheduler;
    if (!await scheduler.permissionGranted()) {
      await _refreshPermission();
      _snack('Izinkan notifikasi Bekara di pengaturan HP dulu.');
      return;
    }
    try {
      await scheduler.show(
        sampleNotification(
          tz.TZDateTime.from(
            ref.read(notificationClockProvider)(),
            scheduler.location,
          ),
          prefs,
        ),
      );
      _snack('Contoh notifikasi dikirim.');
    } on Object {
      _snack('Contoh notifikasi gagal dikirim.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(notificationSettingsProvider);
    final controller = ref.read(notificationSettingsProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: switch (settings) {
        AsyncData(:final value) => ListView(
          children: [
            if (_scheduler.enabled && _granted == false)
              _PermissionDeniedCard(
                onOpenSettings: () => _scheduler.openSystemSettings(),
              ),
            const SectionHeader('Pengingat'),
            GroupedCard(
              children: [
                SwitchListTile(
                  secondary: const IconTile(
                    Icons.notifications_active_outlined,
                  ),
                  title: const Text('Tagihan kredit H-1 · 08:00'),
                  subtitle: const Text(
                    'Sehari sebelum jatuh tempo kartu kredit / PayLater',
                  ),
                  value: value.creditBills,
                  onChanged: (on) => _save(() => controller.setCreditBills(on)),
                ),
                SwitchListTile(
                  secondary: const IconTile(
                    Icons.notifications_active_outlined,
                  ),
                  title: const Text('Tagihan rutin jatuh tempo · 08:00'),
                  subtitle: const Text('Pada hari tagihan rutin jatuh tempo'),
                  value: value.recurringBills,
                  onChanged: (on) =>
                      _save(() => controller.setRecurringBills(on)),
                ),
                SwitchListTile(
                  secondary: const IconTile(
                    Icons.notifications_active_outlined,
                  ),
                  title: const Text('Pengingat catat harian'),
                  subtitle: const Text(
                    'Kalau hari itu belum ada transaksi tercatat',
                  ),
                  value: value.dailyReminder,
                  onChanged: (on) =>
                      _save(() => controller.setDailyReminder(on)),
                ),
                if (value.dailyReminder)
                  ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(72, 0, 24, 0),
                    title: const Text('Jam pengingat'),
                    trailing: Text(
                      value.timeLabel,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    onTap: () => _pickTime(value),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.tonalIcon(
                onPressed: () => _sendSample(value),
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Kirim contoh notifikasi'),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: HintBox(
                'Notifikasi dijadwalkan oleh HP ini dari data terakhir yang '
                'tersinkron, jadi tetap muncul walau sedang offline.',
              ),
            ),
          ],
        ),
        AsyncError() => const Center(
          child: Text('Pengaturan notifikasi gagal dimuat.'),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _PermissionDeniedCard extends StatelessWidget {
  const _PermissionDeniedCard({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.notifications_off_outlined),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Notifikasi Bekara belum diizinkan',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Tanpa izin ini, pengingat tagihan dan pengingat catat tidak '
              'akan muncul. Buka pengaturan HP, lalu izinkan notifikasi '
              'untuk Bekara.',
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onOpenSettings,
                child: const Text('Buka pengaturan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
