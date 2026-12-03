import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/security/app_lock_controller.dart';
import '../../../ui/ui.dart';

class SecuritySettingsPage extends ConsumerStatefulWidget {
  const SecuritySettingsPage({super.key});

  static const _timeouts = [
    ChoiceOption(value: Duration.zero, label: 'Langsung', icon: Icons.bolt),
    ChoiceOption(
      value: Duration(minutes: 1),
      label: '1 menit',
      icon: Icons.timer_outlined,
    ),
    ChoiceOption(
      value: Duration(minutes: 5),
      label: '5 menit',
      icon: Icons.hourglass_bottom,
    ),
  ];

  @override
  ConsumerState<SecuritySettingsPage> createState() =>
      _SecuritySettingsPageState();
}

class _SecuritySettingsPageState extends ConsumerState<SecuritySettingsPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The user may have set a screen lock since the app started.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from Android settings, where a screen lock may now be set.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    ref.read(appLockControllerProvider.notifier).refreshAvailability();
  }

  Future<void> _save(Future<void> Function() action) async {
    try {
      await action();
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengaturan kunci gagal disimpan.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockControllerProvider);
    final controller = ref.read(appLockControllerProvider.notifier);
    // An enabled lock must always be switchable off, even when the device
    // check could not tell whether a screen lock exists.
    final canToggle = lock.available || lock.enabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Keamanan')),
      body: ListView(
        children: [
          GroupedCard(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            children: [
              SwitchListTile(
                secondary: const IconTile(Icons.lock_outline),
                title: const Text('Kunci aplikasi'),
                subtitle: const Text(
                  'Pakai sidik jari, wajah, atau kunci layar HP',
                ),
                value: lock.enabled,
                onChanged: canToggle
                    ? (on) => _save(() => controller.setEnabled(on))
                    : null,
              ),
            ],
          ),
          if (!lock.available && !lock.enabled)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: HintBox('Atur kunci layar HP terlebih dahulu'),
            ),
          if (lock.enabled) ...[
            const SectionHeader('Kunci setelah'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ChoiceCards<Duration>(
                options: SecuritySettingsPage._timeouts,
                value: lock.timeout,
                onChanged: (d) => _save(() => controller.setTimeout(d)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
