import 'package:flutter/material.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

/// A developer-defined theme model. Note the custom tokens ([brandGradient],
/// [success]) that Flutter's [ThemeData] has no concept of — this is the
/// whole point of the generic model approach.
class MyTheme extends ThemeModel {
  const MyTheme({
    required this.seed,
    required Brightness brightness,
    required this.brandGradient,
    required this.success,
  }) : _brightness = brightness;

  final Color seed;
  final Brightness _brightness;

  /// A custom token: the brand's signature gradient.
  final List<Color> brandGradient;

  /// A custom semantic token that Material's ColorScheme doesn't provide.
  final Color success;

  @override
  Brightness get brightness => _brightness;

  @override
  ThemeData toThemeData() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: _brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerHighest,
        foregroundColor: scheme.onSurface,
      ),
    );
  }
}

/// Read the active [MyTheme]'s custom tokens anywhere in the tree.
extension MyThemeContext on BuildContext {
  MyTheme get myTheme => ThemeEngineScope.of<MyTheme>(this).current.model;
}
