import 'package:bekara/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('jingga palette matches approved mockup', () {
    final p = paletteFor(BekaraThemeId.jingga);
    expect(p.background, const Color(0xFFFFF8EF));
    expect(p.accent, const Color(0xFFE07A3F));
    expect(p.number, const Color(0xFF2D6A5F));
  });

  test('ink text meets AA contrast on every palette', () {
    for (final p in [...BekaraThemeId.values.map(paletteFor), malamHangat]) {
      expect(contrastRatio(p.ink, p.background), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.ink, p.card), greaterThanOrEqualTo(4.5));
    }
  });

  test('semantic colors meet contrast on every palette', () {
    for (final p in [...BekaraThemeId.values.map(paletteFor), malamHangat]) {
      for (final c in [p.income, p.expense, p.error]) {
        expect(contrastRatio(c, p.card), greaterThanOrEqualTo(3.0));
      }
    }
  });

  test('theme labels are Indonesian names', () {
    expect(BekaraThemeId.jingga.label, 'Jingga Senja');
    expect(BekaraThemeId.daun.label, 'Hijau Daun');
    expect(BekaraThemeId.laut.label, 'Biru Laut');
    expect(BekaraThemeId.berry.label, 'Merah Berry');
  });

  test('buildAppTheme exposes palette and font', () {
    final t = buildAppTheme(paletteFor(BekaraThemeId.laut));
    expect(t.extension<BekaraPalette>()!.accent, const Color(0xFF2F6FB0));
    expect(t.textTheme.bodyMedium!.fontFamily, 'PlusJakartaSans');
    expect(t.useMaterial3, isTrue);
  });
  test('buttons have normal min width and 52 height', () {
    final t = buildAppTheme(paletteFor(BekaraThemeId.jingga));
    expect(t.filledButtonTheme.style!.minimumSize!.resolve({}), const Size(64, 52));
    expect(t.elevatedButtonTheme.style!.minimumSize!.resolve({}), const Size(64, 52));
  });

  test('selected nav label uses accentInk', () {
    final p = paletteFor(BekaraThemeId.jingga);
    final t = buildAppTheme(p);
    final style = t.navigationBarTheme.labelTextStyle!.resolve({WidgetState.selected});
    expect(style!.color, p.accentInk);
  });
}
