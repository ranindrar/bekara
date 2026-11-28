import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/security/app_lock_controller.dart';
import '../../../ui/ui.dart';

class SecuritySettingsPage extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final lock = ref.watch(appLockControllerProvider);
    final controller = ref.read(appLockControllerProvider.notifier);
    // An enabled lock must always be switchable off, even when the device
    // check could not tell whether a screen lock exists.
    final canToggle = lock.available || lock.enabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Keamanan')),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const IconTile(Icons.lock_outline),
            title: const Text('Kunci aplikasi'),
            subtitle: const Text(
              'Pakai sidik jari, wajah, atau kunci layar HP',
            ),
            value: lock.enabled,
            onChanged: canToggle ? controller.setEnabled : null,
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
                options: _timeouts,
                value: lock.timeout,
                onChanged: controller.setTimeout,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
