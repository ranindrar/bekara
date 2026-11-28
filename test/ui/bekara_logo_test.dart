import 'package:bekara/app/bootstrap_error_app.dart';
import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/bekara_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {BekaraPalette? palette}) => MaterialApp(
      theme: buildAppTheme(palette ?? paletteFor(BekaraThemeId.jingga)),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  testWidgets('mark only: asset image, no wordmark, semantic label',
      (t) async {
    await t.pumpWidget(_host(const BekaraLogo()));
    expect(find.image(const AssetImage(kBekaraMarkAsset)), findsOneWidget);
    expect(find.text('Bekara'), findsNothing);
    expect(find.bySemanticsLabel('Logo Bekara'), findsOneWidget);
    expect(t.getSize(find.byType(Image)), const Size(72, 72));
  });

  testWidgets('wordmark uses palette ink and w800 in light and dark',
      (t) async {
    for (final p in [paletteFor(BekaraThemeId.jingga), malamHangat]) {
      await t.pumpWidget(
        _host(const BekaraLogo(showWordmark: true), palette: p),
      );
      // MaterialApp animates between themes; read the settled style.
      await t.pumpAndSettle();
      final style = t.widget<Text>(find.text('Bekara')).style!;
      expect(style.color, p.ink);
      expect(style.fontWeight, FontWeight.w800);
    }
  });

  testWidgets('works without BekaraPalette (plain MaterialApp)', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: Center(child: BekaraLogo(showWordmark: true))),
    );
    expect(t.takeException(), isNull);
    expect(find.text('Bekara'), findsOneWidget);
  });

  testWidgets('no overflow at text scale 2.0 in a 360px column', (t) async {
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: _host(
          const SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [BekaraLogo(showWordmark: true)],
            ),
          ),
        ),
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('BootstrapErrorApp shows the logo above its message', (t) async {
    await t.pumpWidget(const BootstrapErrorApp());
    expect(find.byType(BekaraLogo), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    expect(find.text('Bekara tidak dapat dimulai'), findsOneWidget);
  });
}
