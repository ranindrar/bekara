import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  for (final v in [0.0, 0.62, 1.0, 1.7, -1.0, double.nan]) {
    testWidgets('renders value $v with semantics', (tester) async {
      await tester.pumpWidget(
        _wrap(
          RingProgress(
            value: v,
            color: Colors.orange,
            label: '62%',
            semanticLabel: 'Budget Makan 62 persen',
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('62%'), findsOneWidget);
      expect(find.bySemanticsLabel('Budget Makan 62 persen'), findsOneWidget);
    });
  }
}
