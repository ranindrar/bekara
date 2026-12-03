import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final themes = [...BekaraThemeId.values.map(paletteFor), malamHangat];
  for (final p in themes) {
    testWidgets('HeroCard and wrapper render on ${p.accent}', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(p),
          home: const Scaffold(
            body: Column(
              children: [
                HeroCard(
                  title: 'Total saldo',
                  amount: 12345678,
                  caption: 'caption',
                  progress: 0.5,
                  progressLabel: 'a',
                  progressTrailing: 'b',
                  pill: Pill('+8%', kind: PillKind.good),
                ),
                HeroBalanceCard(title: 'Lama', amount: 100, caption: 'c'),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Total saldo'), findsOneWidget);
      expect(find.text('Lama'), findsOneWidget);
    });
  }
}
