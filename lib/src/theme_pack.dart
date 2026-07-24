import 'package:flutter/material.dart';

import 'theme_meta.dart';
import 'theme_model.dart';
import 'theme_pack_codec.dart';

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

  /// Per-instance cache for [themeData], keyed by object identity. An
  /// `Expando` lets [ThemePack] stay `const`-constructible (all fields
  /// final) while still memoizing — and entries are dropped automatically
  /// once a pack is no longer referenced, so there's nothing to invalidate
  /// by hand.
  static final Expando<ThemeData> _themeDataCache = Expando<ThemeData>();

  /// Convenience: the Material theme this pack resolves to.
  ///
  /// Computed once per pack instance and cached — [ThemeModel.toThemeData]
  /// can be expensive (custom fonts, gradients, many `ThemeExtension`s) and
  /// this getter is typically read on every rebuild of the active pack, so
  /// recomputing it each time would be a needless source of jank.
  ThemeData get themeData =>
      _themeDataCache[this] ??= model.toThemeData();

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

  /// Encodes this pack to a JSON-safe map using [codec] for the [model].
  ///
  /// The result carries a `schemaVersion` (from [ThemePackCodec.version])
  /// alongside `id` and `meta`, so a future codec revision can recognize and
  /// migrate payloads written by an older one — see [ThemePack.fromJson].
  Map<String, dynamic> toJson(ThemePackCodec<T> codec) => <String, dynamic>{
        'id': id,
        'schemaVersion': codec.version,
        'meta': meta.toJson(),
        'model': codec.encodeModel(model),
      };

  /// Decodes a single pack previously produced by [toJson].
  ///
  /// Wraps any failure — a missing field, a wrong type, an error thrown by
  /// [codec] — into a [ThemePackDecodeException] instead of letting a raw
  /// [TypeError] escape, so a caller loading a remote/untrusted catalog can
  /// catch one exception type and decide what to do (skip the entry, log it,
  /// surface it). See [ThemePack.decodeAll] to do that across a whole list.
  static ThemePack<T> fromJson<T extends ThemeModel>(
    Map<String, dynamic> json,
    ThemePackCodec<T> codec,
  ) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const ThemePackDecodeException(
        'ThemePack.id must be a non-empty string',
      );
    }
    try {
      final schemaVersion = json['schemaVersion'] as int? ?? 1;
      final metaJson = json['meta'];
      if (metaJson is! Map) {
        throw const FormatException('ThemePack.meta must be an object');
      }
      final modelJson = json['model'];
      if (modelJson is! Map) {
        throw const FormatException('ThemePack.model must be an object');
      }
      return ThemePack<T>(
        id: id,
        meta: ThemeMeta.fromJson(Map<String, dynamic>.from(metaJson)),
        model: codec.decodeModel(
          Map<String, dynamic>.from(modelJson),
          schemaVersion,
        ),
      );
    } catch (error) {
      if (error is ThemePackDecodeException) rethrow;
      throw ThemePackDecodeException(
        'Failed to decode theme pack',
        packId: id,
        cause: error,
      );
    }
  }

  /// Decodes a whole catalog (e.g. the array a server returns), tolerating
  /// bad entries rather than letting one malformed/tampered pack take down
  /// the entire batch.
  ///
  /// Returns the packs that decoded successfully via [ThemePackBatch.packs],
  /// in [items] order, plus every [ThemePackDecodeException] encountered via
  /// [ThemePackBatch.errors].
  static ThemePackBatch<T> decodeAll<T extends ThemeModel>(
    List<dynamic> items,
    ThemePackCodec<T> codec,
  ) {
    final packs = <ThemePack<T>>[];
    final errors = <ThemePackDecodeException>[];
    for (final item in items) {
      try {
        if (item is! Map) {
          throw const ThemePackDecodeException(
            'Expected a JSON object per theme pack',
          );
        }
        packs.add(ThemePack.fromJson<T>(Map<String, dynamic>.from(item), codec));
      } on ThemePackDecodeException catch (error) {
        errors.add(error);
      }
    }
    return ThemePackBatch<T>(packs: packs, errors: errors);
  }

  @override
  String toString() => 'ThemePack($id)';
}

/// The result of [ThemePack.decodeAll]: the packs that decoded successfully,
/// plus the errors for entries that didn't.
class ThemePackBatch<T extends ThemeModel> {
  const ThemePackBatch({required this.packs, required this.errors});

  /// Successfully decoded packs, in input order.
  final List<ThemePack<T>> packs;

  /// One [ThemePackDecodeException] per entry that failed to decode.
  final List<ThemePackDecodeException> errors;

  /// Whether every entry decoded without error.
  bool get isClean => errors.isEmpty;
}
