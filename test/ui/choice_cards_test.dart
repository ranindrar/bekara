import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/choice_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tapping option reports its value and marks it selected', (
    t,
  ) async {
    final palette = paletteFor(BekaraThemeId.jingga);
    var value = 'a';
    await t.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(palette),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ChoiceCards<String>(
              value: value,
              onChanged: (v) => setState(() => value = v),
              options: const [
                ChoiceOption(value: 'a', label: 'Satu', icon: Icons.add),
                ChoiceOption(value: 'b', label: 'Dua', icon: Icons.remove),
              ],
            ),
          ),
        ),
      ),
    );
    Color borderOf(String v) {
      final c = t.widget<Container>(find.byKey(ValueKey('choice-$v')));
      return ((c.decoration as BoxDecoration).border as Border).top.color;
    }

    expect(borderOf('a'), palette.accent);
    expect(borderOf('b'), palette.track);
    await t.tap(find.text('Dua'));
    await t.pump();
    expect(value, 'b');
    expect(borderOf('b'), palette.accent);
    expect(borderOf('a'), palette.track);
  });
}
