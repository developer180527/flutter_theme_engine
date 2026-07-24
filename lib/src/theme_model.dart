import 'package:flutter/material.dart';

/// The contract every developer-defined theme must satisfy.
///
/// A [ThemeModel] is the bridge between *your* domain vocabulary
/// (brand colors, spacing scales, gradients, chart palettes — anything)
/// and Flutter's [ThemeData]. Extend it, add whatever tokens your app
/// needs, and implement [toThemeData] to describe how those tokens map
/// onto the Material theming system.
///
/// ```dart
/// class MyTheme extends ThemeModel {
///   const MyTheme({
///     required this.seed,
///     required this.brightness,
///     required this.brandGradient,
///     required this.success,
///   });
///
///   final Color seed;
///   @override
///   final Brightness brightness;
///   final List<Color> brandGradient; // a token ThemeData has no concept of
///   final Color success;
///
///   @override
///   ThemeData toThemeData() => ThemeData(
///         colorScheme: ColorScheme.fromSeed(
///           seedColor: seed,
///           brightness: brightness,
///         ),
///         useMaterial3: true,
///       );
/// }
/// ```
abstract class ThemeModel {
  const ThemeModel();

  /// Whether this theme is light or dark. Used by triggers that key off
  /// the platform brightness and to keep [MaterialApp.theme] /
  /// [MaterialApp.darkTheme] slots coherent.
  Brightness get brightness;

  /// Maps this model onto Flutter's Material theming system.
  ThemeData toThemeData();

  /// Optional interpolation hook for smooth transitions between themes.
  ///
  /// By default the engine relies on [ThemeData.lerp] via
  /// [MaterialApp]'s built-in [AnimatedTheme], so you rarely need this.
  /// Override it only if you animate *custom* tokens (e.g. a gradient)
  /// that live outside [ThemeData].
  ThemeModel lerp(covariant ThemeModel other, double t) =>
      t < 0.5 ? this : other;
}
