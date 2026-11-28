import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_controller.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/features/settings/presentation/theme_settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ThemeSettingsPage switches theme and dark mode', (t) async {
    final container = ProviderContainer(
      overrides: [
        themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
      ],
    );
    addTearDown(container.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
          home: const ThemeSettingsPage(),
        ),
      ),
    );

    await t.tap(find.text('Biru Laut'));
    await t.pump();
    expect(container.read(themeControllerProvider).themeId, BekaraThemeId.laut);

    await t.tap(find.widgetWithText(SwitchListTile, 'Mode gelap'));
    await t.pump();
    expect(container.read(themeControllerProvider).themeMode, ThemeMode.dark);

    await t.tap(find.widgetWithText(SwitchListTile, 'Ikuti pengaturan HP'));
    await t.pump();
    expect(container.read(themeControllerProvider).themeMode, ThemeMode.system);
  });

  testWidgets('Mode gelap is disabled while following the phone', (t) async {
    final container = ProviderContainer(
      overrides: [
        themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
      ],
    );
    addTearDown(container.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
          home: const ThemeSettingsPage(),
        ),
      ),
    );
    SwitchListTile dark() =>
        t.widget(find.widgetWithText(SwitchListTile, 'Mode gelap'));
    expect(dark().onChanged, isNotNull);

    await t.tap(find.widgetWithText(SwitchListTile, 'Ikuti pengaturan HP'));
    await t.pump();
    expect(dark().onChanged, isNull);

    await t.tap(find.widgetWithText(SwitchListTile, 'Ikuti pengaturan HP'));
    await t.pump();
    expect(dark().onChanged, isNotNull);
  });
}
