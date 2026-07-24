import 'package:flutter/material.dart';

import 'theme_meta.dart';
import 'theme_model.dart';

/// A self-contained, distributable unit of theming: a stable [id], some
/// human-facing [meta], and the developer-defined [model].
///
/// Packs are the "shippable" currency of the engine. Register a list of
/// them once and switch between them by [id] in a single call. Because a
/// pack is just data, packs can be authored in code, deserialized from
/// JSON, or downloaded from a remote source.
class ThemePack<T extends ThemeModel> {
  const ThemePack({
    required this.id,
    required this.meta,
    required this.model,
  });

  /// Stable, unique identifier used to select this pack (e.g. `ocean_dark`).
  final String id;

  /// Human-facing metadata (name, tags, author).
  final ThemeMeta meta;

  /// The developer-defined theme model.
  final T model;

  /// Convenience: the Material theme this pack resolves to.
  ThemeData get themeData => model.toThemeData();

  /// Convenience: whether this pack is light or dark.
  Brightness get brightness => model.brightness;

  /// Returns a copy of this pack with a new [id] and/or a transformed
  /// [model]. Handy for authoring "hundreds of themes" as cheap diffs off
  /// a shared base rather than full definitions.
  ThemePack<T> copyWith({
    String? id,
    ThemeMeta? meta,
    T? model,
  }) {
    return ThemePack<T>(
      id: id ?? this.id,
      meta: meta ?? this.meta,
      model: model ?? this.model,
    );
  }

  @override
  String toString() => 'ThemePack($id)';
}
