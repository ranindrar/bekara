import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders title uppercase, rows, taps and danger row', (
    tester,
  ) async {
    var tapped = 0;
    var out = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: Scaffold(
          body: GroupedSection(
            title: 'Keuangan',
            children: [
              GroupedRow(
                icon: Icons.category,
                title: 'Kategori',
                subtitle: 'sub',
                onTap: () => tapped++,
              ),
              GroupedRow(
                icon: Icons.logout,
                title: 'Keluar',
                danger: true,
                onTap: () => out++,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('KEUANGAN'), findsOneWidget);
    expect(find.text('sub'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await tester.tap(find.text('Kategori'));
    await tester.tap(find.text('Keluar'));
    expect(tapped, 1);
    expect(out, 1);
  });
}
