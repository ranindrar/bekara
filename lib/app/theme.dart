import 'package:flutter/material.dart';

import 'theme/bekara_palette.dart';
import 'theme/bekara_tokens.dart';

export 'theme/bekara_palette.dart';
export 'theme/bekara_tokens.dart';

const _fontFamily = 'PlusJakartaSans';

ThemeData buildAppTheme(BekaraPalette p) {
  final dark = p.brightness == Brightness.dark;
  final onPrimary = dark ? const Color(0xFF1B1A1F) : Colors.white;
  final scheme = ColorScheme(
    brightness: p.brightness,
    primary: p.accentStrong,
    onPrimary: onPrimary,
    secondary: p.accent2,
    onSecondary: onPrimary,
    error: p.error,
    onError: dark ? const Color(0xFF1B1A1F) : Colors.white,
    surface: p.card,
    onSurface: p.ink,
    onSurfaceVariant: p.muted,
    outline: p.track,
    outlineVariant: p.track,
    primaryContainer: p.soft,
    onPrimaryContainer: p.accentInk,
    secondaryContainer: p.soft,
    onSecondaryContainer: p.accentInk,
    tertiaryContainer: p.soft,
    onTertiaryContainer: p.ink,
    surfaceContainerHighest: p.soft,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    colorScheme: scheme,
    fontFamily: _fontFamily,
  );
  TextStyle? heavy(TextStyle? s, FontWeight w) =>
      s?.copyWith(fontWeight: w, color: p.ink);
  final textTheme = base.textTheme
      .apply(bodyColor: p.ink, displayColor: p.ink, fontFamily: _fontFamily)
      .copyWith(
        headlineLarge: heavy(base.textTheme.headlineLarge, FontWeight.w800),
        headlineMedium: heavy(base.textTheme.headlineMedium, FontWeight.w800),
        headlineSmall: heavy(base.textTheme.headlineSmall, FontWeight.w800),
        titleLarge: heavy(base.textTheme.titleLarge, FontWeight.w800),
        titleMedium: heavy(base.textTheme.titleMedium, FontWeight.w700),
        titleSmall: heavy(base.textTheme.titleSmall, FontWeight.w700),
      );

  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );

  const buttonShape = StadiumBorder();
  const buttonSize = Size(64, 52);
  const buttonText = TextStyle(
    fontFamily: _fontFamily,
    fontWeight: FontWeight.w700,
    fontSize: 16,
  );

  return base.copyWith(
    scaffoldBackgroundColor: p.background,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: textTheme.titleLarge,
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(p.radiusCard),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      border: border(p.track, 1),
      enabledBorder: border(p.track, 1),
      focusedBorder: border(p.accent, 1.5),
      errorBorder: border(p.error, 1),
      focusedErrorBorder: border(p.error, 1.5),
      labelStyle: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
      floatingLabelStyle: TextStyle(
        color: p.accentInk,
        fontWeight: FontWeight.w700,
      ),
      hintStyle: TextStyle(color: p.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accentStrong,
        foregroundColor: onPrimary,
        minimumSize: buttonSize,
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.accentStrong,
        foregroundColor: onPrimary,
        minimumSize: buttonSize,
        elevation: 0,
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.accentStrong,
      elevation: 8,
      shadowColor: p.ink.withValues(alpha: 0.25),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: _fontFamily,
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? p.accentInk : p.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(color: selected ? onPrimary : p.muted);
      }),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.accentStrong,
      foregroundColor: onPrimary,
      elevation: 6,
      highlightElevation: 8,
      extendedTextStyle: buttonText,
      shape: buttonShape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.track,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    dividerTheme: DividerThemeData(color: p.track),
    extensions: [p],
  );
}
