import 'package:flutter/material.dart';

import 'bekara_palette.dart';

/// Nada chip/pil. Dipetakan ke pasangan (latar, teks) lewat [BekaraTokens.tone].
enum ChipTone { accent, income, plan, rose, neutral, danger }

/// Pasangan warna satu nada.
@immutable
class ToneColors {
  const ToneColors(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

const double kRadiusCard = 20;
const double kRadiusHero = 26;
const double kRadiusWallet = 22;
const double kRadiusChip = 14;
const double kRadiusPill = 99;

// Nada `plan` (ungu) dan `rose` adalah identitas nada, bukan tema.
const _planLight = Color(0xFF6B4FD8);
const _planDark = Color(0xFFBBAAFF);
const _roseLight = Color(0xFFC2456B);
const _roseDark = Color(0xFFF29BB6);

const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);

/// Gelapkan/terangkan [fg] (ke [toward]) sampai kontras terhadap [bg] >= [min].
Color ensureContrast(
  Color fg,
  Color bg, {
  double min = 4.5,
  required Color toward,
}) {
  var c = fg;
  for (var i = 0; i < 40 && contrastRatio(c, bg) < min; i++) {
    c = Color.lerp(c, toward, 0.06)!;
  }
  return c;
}

/// Token desain turunan dari [BekaraPalette]; ikut 4 tema dan mode gelap.
extension BekaraTokens on BekaraPalette {
  bool get isDark => brightness == Brightness.dark;

  double get radiusCard => kRadiusCard;
  double get radiusHero => kRadiusHero;
  double get radiusWallet => kRadiusWallet;
  double get radiusChip => kRadiusChip;
  double get radiusPill => kRadiusPill;

  List<BoxShadow> get shadowCard => [
    BoxShadow(
      color: (isDark ? _black : ink).withValues(alpha: isDark ? 0.40 : 0.10),
      offset: const Offset(0, 2),
      blurRadius: 10,
    ),
  ];

  List<BoxShadow> get shadowLift => [
    BoxShadow(
      color: accent.withValues(alpha: isDark ? 0.28 : 0.34),
      offset: const Offset(0, 7),
      blurRadius: 16,
    ),
  ];

  /// Gradien hero; setiap ujung dipastikan kontras >= 3.0 terhadap putih.
  LinearGradient get heroGradient {
    final a = isDark ? Color.lerp(accent, _black, 0.45)! : accent;
    final b = isDark ? Color.lerp(accent2, _black, 0.30)! : accent2;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [_darkenForWhite(a), _darkenForWhite(b)],
    );
  }

  Color get heroInk => _white;

  /// Pasangan (latar, teks) satu nada; teks selalu >= 4.5 di atas latar.
  ToneColors tone(ChipTone t) {
    Color mix(Color fg, double a) =>
        Color.alphaBlend(fg.withValues(alpha: a), card);
    ToneColors pair(Color bg, Color fg) => ToneColors(
      bg,
      ensureContrast(fg, bg, toward: isDark ? _white : _black),
    );
    return switch (t) {
      ChipTone.accent => pair(soft, accentInk),
      ChipTone.income => pair(mix(income, 0.17), income),
      ChipTone.plan => pair(
        mix(isDark ? _planDark : _planLight, 0.15),
        isDark ? _planDark : _planLight,
      ),
      ChipTone.rose => pair(
        mix(isDark ? _roseDark : _roseLight, 0.16),
        isDark ? _roseDark : _roseLight,
      ),
      ChipTone.neutral => pair(track, muted),
      ChipTone.danger => pair(mix(error, 0.14), error),
    };
  }
}

Color _darkenForWhite(Color c) {
  var x = c;
  for (var i = 0; i < 40 && contrastRatio(_white, x) < 3.0; i++) {
    x = Color.lerp(x, _black, 0.06)!;
  }
  return x;
}
