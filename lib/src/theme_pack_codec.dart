import 'theme_model.dart';

/// Thrown when decoding a [ThemePack] from JSON fails — a missing/malformed
/// field, an unsupported `schemaVersion`, or an error raised by a
/// [ThemePackCodec]. Kept as a single typed exception (rather than letting a
/// raw [TypeError]/[NoSuchMethodError] escape) so callers loading
/// remote/untrusted catalogs can catch one thing and skip the offending
/// entry instead of crashing.
class ThemePackDecodeException implements Exception {
  const ThemePackDecodeException(this.message, {this.packId, this.cause});

  /// Human-readable description of what went wrong.
  final String message;

  /// The pack `id` being decoded, if it was readable before the failure.
  final String? packId;

  /// The underlying error, if this wraps one (e.g. a [FormatException]
  /// from [ThemeMeta.fromJson] or an error thrown by a codec).
  final Object? cause;

  @override
  String toString() {
    final id = packId == null ? '' : ' (id: $packId)';
    final wrapped = cause == null ? '' : ' — caused by: $cause';
    return 'ThemePackDecodeException$id: $message$wrapped';
  }
}

/// Bridges a developer-defined [ThemeModel] to and from a JSON-safe map.
///
/// [ThemeModel] is deliberately open-ended (arbitrary tokens, arbitrary
/// shape), so the engine can't auto-derive JSON for it — you supply the
/// mapping once per model type, then [ThemePack.toJson] / [ThemePack.fromJson]
/// handle the envelope (`id`, `meta`, `schemaVersion`) around it.
///
/// [version] is stamped into every encoded pack as `schemaVersion` and
/// handed back into [decodeModel] on the way in, so a codec can recognize
/// and migrate payloads written by an older version of itself:
///
/// ```dart
/// class AuroraThemeCodec extends ThemePackCodec<AuroraTheme> {
///   const AuroraThemeCodec();
///
///   @override
///   int get version => 2;
///
///   @override
///   Map<String, dynamic> encodeModel(AuroraTheme model) => {
///         'seed': model.seed.toARGB32(),
///         'brightness': model.brightness.name,
///         'accent': model.accent.toARGB32(),
///         'heroGradient': model.heroGradient.map((c) => c.toARGB32()).toList(),
///         'cardRadius': model.cardRadius,
///       };
///
///   @override
///   AuroraTheme decodeModel(Map<String, dynamic> json, int schemaVersion) {
///     // schemaVersion 1 stored heroGradient as a single color; upgrade it.
///     final gradientJson = schemaVersion < 2
///         ? [json['heroColor'], json['heroColor']]
///         : json['heroGradient'] as List;
///     return AuroraTheme(
///       seed: Color(json['seed'] as int),
///       brightness: Brightness.values.byName(json['brightness'] as String),
///       accent: Color(json['accent'] as int),
///       heroGradient: gradientJson.map((v) => Color(v as int)).toList(),
///       cardRadius: (json['cardRadius'] as num).toDouble(),
///     );
///   }
/// }
/// ```
abstract class ThemePackCodec<T extends ThemeModel> {
  const ThemePackCodec();

  /// The schema version this codec *writes*. Bump it whenever you change
  /// what [encodeModel] produces, and branch in [decodeModel] on the
  /// `schemaVersion` you're handed to keep reading older payloads.
  int get version;

  /// Encodes [model] to a JSON-safe map (the `"model"` field of a pack).
  Map<String, dynamic> encodeModel(T model);

  /// Decodes [json] (the `"model"` field of a pack) into a [T].
  ///
  /// [schemaVersion] is the version the payload was *written* with — may be
  /// lower than [version] for older catalogs still in circulation.
  T decodeModel(Map<String, dynamic> json, int schemaVersion);
}
