import 'package:flutter/material.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

import 'aurora_theme.dart';

/// Reference [ThemePackCodec] for [AuroraTheme] — what you'd write to load
/// Aurora packs from a server or a bundled JSON asset instead of (or in
/// addition to) the code-authored list in `aurora_packs.dart`.
///
/// See `example/test/aurora_theme_codec_test.dart` for a round-trip test
/// against `auroraPacks`.
class AuroraThemeCodec extends ThemePackCodec<AuroraTheme> {
  const AuroraThemeCodec();

  @override
  int get version => 1;

  @override
  Map<String, dynamic> encodeModel(AuroraTheme model) => <String, dynamic>{
        'seed': model.seed.toARGB32(),
        'brightness': model.brightness.name,
        'accent': model.accent.toARGB32(),
        'heroGradient': model.heroGradient.map((c) => c.toARGB32()).toList(),
        'cardRadius': model.cardRadius,
      };

  @override
  AuroraTheme decodeModel(Map<String, dynamic> json, int schemaVersion) {
    final gradientJson = json['heroGradient'] as List;
    return AuroraTheme(
      seed: Color(json['seed'] as int),
      brightness: Brightness.values.byName(json['brightness'] as String),
      accent: Color(json['accent'] as int),
      heroGradient: gradientJson.map((v) => Color(v as int)).toList(),
      cardRadius: (json['cardRadius'] as num).toDouble(),
    );
  }
}
