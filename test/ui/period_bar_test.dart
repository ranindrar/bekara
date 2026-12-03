import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2026, 11, 25);
  final end = DateTime(2026, 12, 24);

  group('PeriodBarMath', () {
    test('mid period lies inside range', () {
      final m = PeriodBarMath.markerPosition(
        start,
        end,
        DateTime(2026, 12, 9),
      )!;
      expect(m, greaterThan(0.4));
      expect(m, lessThan(0.6));
    });
    test('clamped to 8-92%', () {
      expect(PeriodBarMath.markerPosition(start, end, start), 0.08);
      expect(PeriodBarMath.markerPosition(start, end, end), 0.92);
    });
    test('null when today is outside the range', () {
      expect(
        PeriodBarMath.markerPosition(start, end, DateTime(2026, 12, 25)),
        isNull,
      );
      expect(
        PeriodBarMath.markerPosition(start, end, DateTime(2026, 11, 24)),
        isNull,
      );
    });
    test('time of day is ignored', () {
      expect(
        PeriodBarMath.todayFraction(start, end, DateTime(2026, 12, 24, 23, 59)),
        isNotNull,
      );
    });
  });

  Widget wrap(DateTime today) => MaterialApp(
    theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: PeriodBar(start: start, end: end, today: today, fill: 0.62),
      ),
    ),
  );

  testWidgets('shows marker label and date labels', (tester) async {
    await tester.pumpWidget(wrap(DateTime(2026, 12, 3)));
    expect(find.text('Hari ini'), findsOneWidget);
    expect(find.text('25 Nov'), findsOneWidget);
    expect(find.text('24 Des'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides marker when today outside range', (tester) async {
    await tester.pumpWidget(wrap(DateTime(2027, 1, 5)));
    expect(find.text('Hari ini'), findsNothing);
  });
}
