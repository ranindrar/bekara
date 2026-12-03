import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../ui/ui.dart';

class ThemeSettingsPage extends ConsumerWidget {
  const ThemeSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(themeControllerProvider);
    final controller = ref.read(themeControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Tema tampilan')),
      body: ListView(
        children: [
          const SectionHeader('Warna tema'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.2,
              children: [
                for (final id in BekaraThemeId.values)
                  _ThemeCard(
                    id: id,
                    selected: id == settings.themeId,
                    onTap: () => controller.setTheme(id),
                  ),
              ],
            ),
          ),
          const SectionHeader('Mode'),
          GroupedCard(
            children: [
              SwitchListTile(
                title: const Text('Mode gelap'),
                value: settings.darkMode,
                // The phone decides while "Ikuti pengaturan HP" is on.
                onChanged: settings.followSystem
                    ? null
                    : controller.setDarkMode,
              ),
              SwitchListTile(
                title: const Text('Ikuti pengaturan HP'),
                value: settings.followSystem,
                onChanged: controller.setFollowSystem,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.id,
    required this.selected,
    required this.onTap,
  });

  final BekaraThemeId id;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final swatch = paletteFor(id);
    return InkWell(
      borderRadius: BorderRadius.circular(p.radiusCard),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(p.radiusCard),
          border: Border.all(
            color: selected ? p.accent : p.track,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (final color in [swatch.accent, swatch.soft, swatch.number])
                  Container(
                    width: 16,
                    height: 16,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.track),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(id.label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
