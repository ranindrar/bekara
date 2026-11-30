import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Tema terang yang bisa dipilih pengguna.
enum BekaraThemeId {
  jingga,
  daun,
  laut,
  berry;

  String get label => switch (this) {
    BekaraThemeId.jingga => 'Jingga Senja',
    BekaraThemeId.daun => 'Hijau Daun',
    BekaraThemeId.laut => 'Biru Laut',
    BekaraThemeId.berry => 'Merah Berry',
  };
}

/// Token warna satu tema Bekara, diakses lewat `context.palette`.
@immutable
class BekaraPalette extends ThemeExtension<BekaraPalette> {
  const BekaraPalette({
    required this.brightness,
    required this.background,
    required this.card,
    required this.ink,
    required this.muted,
    required this.soft,
    required this.track,
    required this.accent,
    required this.accent2,
    required this.accentInk,
    Color? accentStrong,
    required this.number,
    required this.income,
    required this.expense,
    required this.error,
    this.series = lightChartSeries,
  }) : accentStrong = accentStrong ?? accent;

  final Brightness brightness;
  final Color background;
  final Color card;
  final Color ink;
  final Color muted;
  final Color soft;
  final Color track;
  final Color accent;
  final Color accent2;
  final Color accentInk;

  /// Background for filled buttons and the FAB: [accent] darkened just
  /// enough (same hue) for their label to reach WCAG AA.
  final Color accentStrong;
  final Color number;
  final Color income;
  final Color expense;
  final Color error;

  /// Six categorical chart colours; each category keeps a fixed slot.
  final List<Color> series;

  /// Chart colour of "Lainnya" (categories without a slot).
  Color get seriesOther => muted;

  /// Chart colour of "Pribadi pasangan".
  Color get seriesPartner => Color.lerp(ink, card, 0.35)!;

  @override
  BekaraPalette copyWith({
    Brightness? brightness,
    Color? background,
    Color? card,
    Color? ink,
    Color? muted,
    Color? soft,
    Color? track,
    Color? accent,
    Color? accent2,
    Color? accentInk,
    Color? accentStrong,
    Color? number,
    Color? income,
    Color? expense,
    Color? error,
    List<Color>? series,
  }) {
    return BekaraPalette(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      card: card ?? this.card,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      soft: soft ?? this.soft,
      track: track ?? this.track,
      accent: accent ?? this.accent,
      accent2: accent2 ?? this.accent2,
      accentInk: accentInk ?? this.accentInk,
      accentStrong: accentStrong ?? this.accentStrong,
      number: number ?? this.number,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      error: error ?? this.error,
      series: series ?? this.series,
    );
  }

  @override
  BekaraPalette lerp(ThemeExtension<BekaraPalette>? other, double t) {
    if (other is! BekaraPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return BekaraPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: l(background, other.background),
      card: l(card, other.card),
      ink: l(ink, other.ink),
      muted: l(muted, other.muted),
      soft: l(soft, other.soft),
      track: l(track, other.track),
      accent: l(accent, other.accent),
      accent2: l(accent2, other.accent2),
      accentInk: l(accentInk, other.accentInk),
      accentStrong: l(accentStrong, other.accentStrong),
      number: l(number, other.number),
      income: l(income, other.income),
      expense: l(expense, other.expense),
      error: l(error, other.error),
      series: t < 0.5 ? series : other.series,
    );
  }
}

/// Default categorical chart colours of the light themes (validated slots
/// from the mockup, with the theme accent replacing the closest hue).
const lightChartSeries = <Color>[
  Color(0xFF2A78D6),
  Color(0xFFEB6834),
  Color(0xFF1BAF7A),
  Color(0xFFEDA100),
  Color(0xFFE87BA4),
  Color(0xFF7A5CC2),
];

const _lightIncome = Color(0xFF2E7D5B);
const _lightExpense = Color(0xFFC2571A);
const _lightError = Color(0xFFB3261E);

const _jingga = BekaraPalette(
  brightness: Brightness.light,
  background: Color(0xFFFFF8EF),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF3A2A1E),
  muted: Color(0xFF8A6F5B),
  soft: Color(0xFFFFE6CC),
  track: Color(0xFFF3E6D6),
  accent: Color(0xFFE07A3F),
  accent2: Color(0xFFF2A541),
  // Mockup #B5651D darkened slightly for AA on soft (spec allows this).
  accentInk: Color(0xFF9B5619),
  accentStrong: Color(0xFFBC581E),
  number: Color(0xFF2D6A5F),
  income: _lightIncome,
  expense: _lightExpense,
  error: _lightError,
  series: [
    Color(0xFFE07A3F),
    Color(0xFF2A78D6),
    Color(0xFF1BAF7A),
    Color(0xFFEDA100),
    Color(0xFFE87BA4),
    Color(0xFF7A5CC2),
  ],
);

const _daun = BekaraPalette(
  brightness: Brightness.light,
  background: Color(0xFFF5F8EE),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF26331F),
  muted: Color(0xFF6E7D63),
  soft: Color(0xFFE1EDCF),
  track: Color(0xFFE6ECDC),
  accent: Color(0xFF5E8B3E),
  accent2: Color(0xFFA3C26B),
  accentInk: Color(0xFF4A7030),
  accentStrong: Color(0xFF578039),
  number: Color(0xFF3E6B2A),
  income: _lightIncome,
  expense: _lightExpense,
  error: _lightError,
  series: [
    Color(0xFF5E8B3E),
    Color(0xFF2A78D6),
    Color(0xFFEB6834),
    Color(0xFFEDA100),
    Color(0xFFE87BA4),
    Color(0xFF7A5CC2),
  ],
);

const _laut = BekaraPalette(
  brightness: Brightness.light,
  background: Color(0xFFF2F7FB),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF1C2B3A),
  muted: Color(0xFF667A8C),
  soft: Color(0xFFD9E9F7),
  track: Color(0xFFE1EAF2),
  accent: Color(0xFF2F6FB0),
  accent2: Color(0xFF5BB3D9),
  accentInk: Color(0xFF245A91),
  number: Color(0xFF1F5C96),
  income: _lightIncome,
  expense: _lightExpense,
  error: _lightError,
  series: [
    Color(0xFF2F6FB0),
    Color(0xFFEB6834),
    Color(0xFF1BAF7A),
    Color(0xFFEDA100),
    Color(0xFFE87BA4),
    Color(0xFF7A5CC2),
  ],
);

const _berry = BekaraPalette(
  brightness: Brightness.light,
  background: Color(0xFFFDF4F6),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF3A1E28),
  muted: Color(0xFF8C6874),
  soft: Color(0xFFF8DCE4),
  track: Color(0xFFF1E2E7),
  accent: Color(0xFFC2456B),
  accent2: Color(0xFFEE8FA8),
  accentInk: Color(0xFF9E3355),
  number: Color(0xFF8A2E4C),
  income: _lightIncome,
  expense: _lightExpense,
  error: _lightError,
  series: [
    Color(0xFFC2456B),
    Color(0xFF2A78D6),
    Color(0xFF1BAF7A),
    Color(0xFFEDA100),
    Color(0xFFEB6834),
    Color(0xFF7A5CC2),
  ],
);

/// Palet gelap, dipakai saat mode gelap aktif apa pun tema terangnya.
const BekaraPalette malamHangat = BekaraPalette(
  brightness: Brightness.dark,
  background: Color(0xFF1B1A1F),
  card: Color(0xFF26252C),
  ink: Color(0xFFF3EEE8),
  muted: Color(0xFFA39B92),
  soft: Color(0xFF3A3138),
  track: Color(0xFF34323A),
  accent: Color(0xFFF2A541),
  accent2: Color(0xFFE07A3F),
  accentInk: Color(0xFFF7C27A),
  number: Color(0xFFF7C27A),
  income: Color(0xFF7FD1A8),
  expense: Color(0xFFF4A36B),
  error: Color(0xFFF2B8B5),
  series: [
    Color(0xFFF2A541),
    Color(0xFF6CA8F0),
    Color(0xFF5FD0A0),
    Color(0xFFF08A5D),
    Color(0xFFF09CC0),
    Color(0xFFB39DF0),
  ],
);

BekaraPalette paletteFor(BekaraThemeId id) => switch (id) {
  BekaraThemeId.jingga => _jingga,
  BekaraThemeId.daun => _daun,
  BekaraThemeId.laut => _laut,
  BekaraThemeId.berry => _berry,
};

extension BekaraThemeX on BuildContext {
  BekaraPalette get palette => Theme.of(this).extension<BekaraPalette>()!;
}

/// Rasio kontras WCAG 2.1 antara dua warna.
double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}
