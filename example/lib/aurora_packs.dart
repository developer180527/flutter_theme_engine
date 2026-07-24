import 'package:flutter/material.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

import 'aurora_theme.dart';

/// A library of packs for the [AuroraTheme] model. Each pack is just data,
/// so it can be authored in code (as here), deserialized from JSON, or
/// fetched remotely.
final List<ThemePack<AuroraTheme>> auroraPacks = <ThemePack<AuroraTheme>>[
  const ThemePack<AuroraTheme>(
    id: 'dawn',
    meta: ThemeMeta(
      name: 'Dawn',
      description: 'Soft light theme with a peach accent.',
      tags: <String>['light', 'default'],
    ),
    model: AuroraTheme(
      seed: Color(0xFFEC6F66),
      brightness: Brightness.light,
      accent: Color(0xFFF3A183),
      heroGradient: <Color>[Color(0xFFF3A183), Color(0xFFEC6F66)],
      cardRadius: 20,
    ),
  ),
  const ThemePack<AuroraTheme>(
    id: 'aurora',
    meta: ThemeMeta(
      name: 'Aurora',
      description: 'Deep night sky with a teal glow.',
      tags: <String>['dark'],
    ),
    model: AuroraTheme(
      seed: Color(0xFF2AF598),
      brightness: Brightness.dark,
      accent: Color(0xFF08AEEA),
      heroGradient: <Color>[Color(0xFF08AEEA), Color(0xFF2AF598)],
      cardRadius: 28,
    ),
  ),
  const ThemePack<AuroraTheme>(
    id: 'ember',
    meta: ThemeMeta(
      name: 'Ember',
      description: 'Warm light theme, rounded soft cards.',
      tags: <String>['light', 'seasonal'],
    ),
    model: AuroraTheme(
      seed: Color(0xFFFF8008),
      brightness: Brightness.light,
      accent: Color(0xFFFFC837),
      heroGradient: <Color>[Color(0xFFFFC837), Color(0xFFFF8008)],
      cardRadius: 12,
    ),
  ),
  const ThemePack<AuroraTheme>(
    id: 'nebula',
    meta: ThemeMeta(
      name: 'Nebula',
      description: 'Violet dark theme with a magenta accent.',
      tags: <String>['dark', 'seasonal'],
    ),
    model: AuroraTheme(
      seed: Color(0xFF7F00FF),
      brightness: Brightness.dark,
      accent: Color(0xFFE100FF),
      heroGradient: <Color>[Color(0xFFE100FF), Color(0xFF7F00FF)],
      cardRadius: 32,
    ),
  ),
];
