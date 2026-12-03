import 'package:bekara/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final all = [...BekaraThemeId.values.map(paletteFor), malamHangat];

  test('tone text >= 4.5 on tone background for every palette', () {
    for (final p in all) {
      for (final t in ChipTone.values) {
        final c = p.tone(t);
        expect(
          contrastRatio(c.foreground, c.background),
          greaterThanOrEqualTo(4.5),
          reason: '$t on ${p.accent}',
        );
      }
    }
  });

  test('white on both hero gradient ends >= 3.0 for every palette', () {
    for (final p in all) {
      final g = p.heroGradient;
      expect(g.colors, hasLength(2));
      for (final c in g.colors) {
        expect(
          contrastRatio(Colors.white, c),
          greaterThanOrEqualTo(3.0),
          reason: 'hero ${p.accent}',
        );
      }
    }
  });

  test('hero gradient stays close to accent in light themes', () {
    final p = paletteFor(BekaraThemeId.laut);
    expect(p.heroGradient.colors.first, p.accent);
  });

  test('radii and shadows follow spec', () {
    final p = paletteFor(BekaraThemeId.jingga);
    expect(p.radiusCard, 20);
    expect(p.radiusHero, 26);
    expect(p.radiusWallet, 22);
    expect(p.radiusChip, 14);
    expect(p.radiusPill, 99);
    expect(p.shadowCard.single.blurRadius, 10);
    expect(malamHangat.shadowCard.single.color.a, closeTo(0.40, 0.01));
  });
}
