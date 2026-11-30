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

  final allPalettes = [...BekaraThemeId.values.map(paletteFor), malamHangat];

  test('tonal containers meet AA text contrast on every palette', () {
    for (final p in allPalettes) {
      final s = buildAppTheme(p).colorScheme;
      expect(
        contrastRatio(s.onSecondaryContainer, s.secondaryContainer),
        greaterThanOrEqualTo(4.5),
        reason: '${p.accent} secondaryContainer',
      );
      expect(
        contrastRatio(s.onTertiaryContainer, s.tertiaryContainer),
        greaterThanOrEqualTo(4.5),
        reason: '${p.accent} tertiaryContainer',
      );
      expect(
        contrastRatio(s.onPrimaryContainer, s.primaryContainer),
        greaterThanOrEqualTo(4.5),
        reason: '${p.accent} primaryContainer',
      );
    }
  });

  test('filled button, FAB and primary labels meet AA on every palette', () {
    for (final p in allPalettes) {
      final t = buildAppTheme(p);
      final filled = t.filledButtonTheme.style!;
      final elevated = t.elevatedButtonTheme.style!;
      final fab = t.floatingActionButtonTheme;
      for (final (bg, fg) in [
        (
          filled.backgroundColor!.resolve({})!,
          filled.foregroundColor!.resolve({})!,
        ),
        (
          elevated.backgroundColor!.resolve({})!,
          elevated.foregroundColor!.resolve({})!,
        ),
        (fab.backgroundColor!, fab.foregroundColor!),
        (t.colorScheme.primary, t.colorScheme.onPrimary),
      ]) {
        expect(
          contrastRatio(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: '${p.accent} button',
        );
      }
    }
  });

  test('filled background keeps the accent hue, only darker', () {
    for (final p in allPalettes) {
      final bg = buildAppTheme(
        p,
      ).filledButtonTheme.style!.backgroundColor!.resolve({})!;
      final a = HSLColor.fromColor(p.accent);
      final b = HSLColor.fromColor(bg);
      expect((a.hue - b.hue).abs(), lessThan(3));
      expect(b.lightness, lessThanOrEqualTo(a.lightness + 0.001));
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
    expect(
      t.filledButtonTheme.style!.minimumSize!.resolve({}),
      const Size(64, 52),
    );
    expect(
      t.elevatedButtonTheme.style!.minimumSize!.resolve({}),
      const Size(64, 52),
    );
  });

  test('selected nav label uses accentInk', () {
    final p = paletteFor(BekaraThemeId.jingga);
    final t = buildAppTheme(p);
    final style = t.navigationBarTheme.labelTextStyle!.resolve({
      WidgetState.selected,
    });
    expect(style!.color, p.accentInk);
  });

  test(
    'every palette has six distinct chart colours plus Lainnya/pasangan',
    () {
      for (final p in allPalettes) {
        expect(p.series, hasLength(6));
        final all = {...p.series, p.seriesOther, p.seriesPartner};
        expect(all, hasLength(8), reason: '${p.accent}');
      }
    },
  );
}
