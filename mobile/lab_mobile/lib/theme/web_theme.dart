import 'dart:math' as math;

import 'package:flutter/material.dart';

// Mirrors frontend/src/utils/dashboardTheme.js for the token used by this screen.
Color schoolPrimary(Object? raw) {
  final hex = raw is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(raw)
      ? raw
      : '#800000';
  final brand = Color(0xff000000 | int.parse(hex.substring(1), radix: 16));
  final hsl = HSLColor.fromColor(brand);
  final saturation = math.min(0.72, hsl.saturation);
  final hue = saturation > 0.25 && hsl.hue >= 40 && hsl.hue <= 75
      ? 42.0
      : hsl.hue;
  for (var step = 0; step <= 100; step++) {
    final lightness = math.min(hsl.lightness, 0.43) * (1 - step / 100);
    final candidate = HSLColor.fromAHSL(
      1,
      hue,
      saturation,
      lightness,
    ).toColor();
    if (1.05 / (candidate.computeLuminance() + 0.05) >= 6) return candidate;
  }
  return const Color(0xff000000);
}

// Neutral values and mixing ratios mirror dashboardTheme.js, not Material seeds.
const _surface = Color(0xffffffff);
const _canvas = Color(0xfff8fafc);
const _ink = Color(0xff172033);
const _muted = Color(0xff475569);
const _border = Color(0xffcbd5e1);
const _track = Color(0xffe2e8f0);
const webRadius = 8.0;

Color _mix(Color base, Color target, double amount) =>
    Color(Color.lerp(base, target, amount)!.toARGB32());

Color _safeAccent(Color color) {
  for (var step = 0; step <= 100; step++) {
    final candidate = _mix(color, const Color(0xff000000), step / 100);
    if (1.05 / (candidate.computeLuminance() + 0.05) >= 6) return candidate;
  }
  return const Color(0xff000000);
}

ThemeData webTheme(Color primary) {
  final radius = BorderRadius.circular(webRadius);
  final shape = RoundedRectangleBorder(borderRadius: radius);
  OutlineInputBorder outline(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: color, width: width),
      );
  final colors = ColorScheme.light(
    primary: primary,
    onPrimary: _surface,
    primaryContainer: _mix(primary, _surface, 0.92),
    onPrimaryContainer: _safeAccent(primary),
    secondary: _safeAccent(primary),
    onSecondary: _surface,
    secondaryContainer: _mix(primary, _surface, 0.85),
    onSecondaryContainer: _ink,
    surface: _surface,
    surfaceTint: primary,
    surfaceContainerLow: _canvas,
    surfaceContainerHighest: _track,
    onSurface: _ink,
    onSurfaceVariant: _muted,
    outline: _border,
    outlineVariant: _track,
    error: _safeAccent(_mix(const Color(0xffdc2626), primary, 0.3)),
    onError: _surface,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: colors);
  return base.copyWith(
    scaffoldBackgroundColor: _canvas,
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: _surface,
      foregroundColor: _ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: _track)),
    ),
    cardTheme: CardThemeData(
      color: _surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: shape.copyWith(side: const BorderSide(color: _track)),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: _surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: outline(_border),
      enabledBorder: outline(_border),
      focusedBorder: outline(primary, 2),
      errorBorder: outline(colors.error),
      focusedErrorBorder: outline(colors.error, 2),
    ),
    dividerTheme: const DividerThemeData(color: _track),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
      ),
    ),
  );
}
