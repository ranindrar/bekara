import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('selecting an option reports its value', (tester) async {
    String value = 'a';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, set) => SegmentedPills<String>(
              value: value,
              options: const [
                PillOption('a', 'Keluarga'),
                PillOption('b', 'Pribadi'),
              ],
              onChanged: (v) => set(() => value = v),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pribadi'));
    await tester.pump();
    expect(value, 'b');
  });
}
