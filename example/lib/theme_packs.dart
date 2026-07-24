import 'package:flutter/material.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

import 'my_theme.dart';

/// A small library of packs. In a real app these could be authored as cheap
/// diffs off a shared base, deserialized from JSON, or fetched remotely.
final List<ThemePack<MyTheme>> demoThemePacks = <ThemePack<MyTheme>>[
  ThemePack<MyTheme>(
    id: 'daylight',
    meta: const ThemeMeta(
      name: 'Daylight',
      description: 'Bright and airy default.',
      tags: <String>['light', 'default'],
    ),
    model: const MyTheme(
      seed: Color(0xFF3366FF),
      brightness: Brightness.light,
      brandGradient: <Color>[Color(0xFF3366FF), Color(0xFF00C2FF)],
      success: Color(0xFF2E7D32),
    ),
  ),
  ThemePack<MyTheme>(
    id: 'midnight',
    meta: const ThemeMeta(
      name: 'Midnight',
      description: 'Deep dark mode.',
      tags: <String>['dark'],
    ),
    model: const MyTheme(
      seed: Color(0xFF3366FF),
      brightness: Brightness.dark,
      brandGradient: <Color>[Color(0xFF1A237E), Color(0xFF00838F)],
      success: Color(0xFF66BB6A),
    ),
  ),
  ThemePack<MyTheme>(
    id: 'sunset',
    meta: const ThemeMeta(
      name: 'Sunset',
      description: 'Warm seasonal pack.',
      tags: <String>['light', 'seasonal'],
    ),
    model: const MyTheme(
      seed: Color(0xFFFF7043),
      brightness: Brightness.light,
      brandGradient: <Color>[Color(0xFFFF7043), Color(0xFFFFCA28)],
      success: Color(0xFF388E3C),
    ),
  ),
  ThemePack<MyTheme>(
    id: 'forest',
    meta: const ThemeMeta(
      name: 'Forest',
      description: 'Calm green dark pack.',
      tags: <String>['dark', 'seasonal'],
    ),
    model: const MyTheme(
      seed: Color(0xFF2E7D32),
      brightness: Brightness.dark,
      brandGradient: <Color>[Color(0xFF1B5E20), Color(0xFF66BB6A)],
      success: Color(0xFF81C784),
    ),
  ),
];
