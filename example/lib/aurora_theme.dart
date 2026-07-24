import 'package:flutter/material.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

/// A second, independently-authored theme model — proof the generic
/// [ThemeEngine] works with *any* developer-defined type, not just the
/// bundled [MyTheme]. Note the mix of custom tokens: a semantic [accent]
/// color, a [heroGradient], and a purely non-visual [cardRadius] that
/// Flutter's [ThemeData] has no concept of at all.
class AuroraTheme extends ThemeModel {
  const AuroraTheme({
    required this.seed,
    required Brightness brightness,
    required this.accent,
    required this.heroGradient,
    required this.cardRadius,
  }) : _brightness = brightness;

  final Color seed;
  final Brightness _brightness;

  /// Custom semantic token used for highlights/CTAs.
  final Color accent;

  /// Custom token: the signature gradient painted behind the hero card.
  final List<Color> heroGradient;

  /// Custom *non-color* token — corner radius shared across cards. Shows the
  /// model can carry arbitrary design tokens, not just colors.
  final double cardRadius;

  @override
  Brightness get brightness => _brightness;

  @override
  ThemeData toThemeData() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: _brightness,
    );
    return ThemeData(
      colorScheme: scheme.copyWith(secondary: accent),
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerHighest,
        foregroundColor: scheme.onSurface,
      ),
      cardTheme: CardThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
    );
  }
}

/// Read the active [AuroraTheme]'s custom tokens anywhere in the tree.
extension AuroraThemeContext on BuildContext {
  AuroraTheme get aurora =>
      ThemeEngineScope.of<AuroraTheme>(this).current.model;
}
