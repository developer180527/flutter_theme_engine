import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

/// A minimal model for codec tests: a seed color, brightness, and an accent
/// token added in schema v2 (defaults to the seed for v1 payloads).
class _JsonTheme extends ThemeModel {
  const _JsonTheme({
    required this.seed,
    required Brightness brightness,
    required this.accent,
  }) : _brightness = brightness;

  final Color seed;
  final Brightness _brightness;
  final Color accent;

  @override
  Brightness get brightness => _brightness;

  @override
  ThemeData toThemeData() => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: _brightness),
      );
}

class _JsonThemeCodec extends ThemePackCodec<_JsonTheme> {
  const _JsonThemeCodec();

  @override
  int get version => 2;

  @override
  Map<String, dynamic> encodeModel(_JsonTheme model) => <String, dynamic>{
        'seed': model.seed.toARGB32(),
        'brightness': model.brightness.name,
        'accent': model.accent.toARGB32(),
      };

  @override
  _JsonTheme decodeModel(Map<String, dynamic> json, int schemaVersion) {
    final seed = Color(json['seed'] as int);
    final brightness = Brightness.values.byName(json['brightness'] as String);
    // v1 payloads predate the `accent` token; fall back to the seed color.
    final accent = schemaVersion < 2 ? seed : Color(json['accent'] as int);
    return _JsonTheme(seed: seed, brightness: brightness, accent: accent);
  }
}

void main() {
  const codec = _JsonThemeCodec();

  ThemePack<_JsonTheme> pack({String id = 'dawn'}) => ThemePack<_JsonTheme>(
        id: id,
        meta: const ThemeMeta(
          name: 'Dawn',
          description: 'Soft light theme',
          tags: <String>['light', 'default'],
        ),
        model: const _JsonTheme(
          seed: Color(0xFFEC6F66),
          brightness: Brightness.light,
          accent: Color(0xFFF3A183),
        ),
      );

  group('ThemeMeta JSON', () {
    test('round-trips through toJson/fromJson', () {
      const meta = ThemeMeta(
        name: 'Dawn',
        description: 'Soft light theme',
        author: 'Acme',
        tags: <String>['light', 'default'],
      );
      final decoded = ThemeMeta.fromJson(meta.toJson());
      expect(decoded.name, meta.name);
      expect(decoded.description, meta.description);
      expect(decoded.author, meta.author);
      expect(decoded.tags, meta.tags);
    });

    test('omits absent optional fields from JSON', () {
      const meta = ThemeMeta(name: 'Bare');
      expect(meta.toJson(), {'name': 'Bare'});
    });

    test('fromJson rejects a missing/empty name', () {
      expect(() => ThemeMeta.fromJson({}), throwsFormatException);
      expect(() => ThemeMeta.fromJson({'name': ''}), throwsFormatException);
    });
  });

  group('ThemePack JSON round-trip', () {
    test('toJson/fromJson preserves id, meta, and model', () {
      final original = pack();
      final json = original.toJson(codec);
      expect(json['schemaVersion'], 2);

      final decoded = ThemePack.fromJson<_JsonTheme>(json, codec);
      expect(decoded.id, original.id);
      expect(decoded.meta.name, original.meta.name);
      expect(decoded.model.seed, original.model.seed);
      expect(decoded.model.brightness, original.model.brightness);
      expect(decoded.model.accent, original.model.accent);
    });

    test('decodes a v1 payload missing the accent field via migration', () {
      final v1Json = <String, dynamic>{
        'id': 'legacy',
        'schemaVersion': 1,
        'meta': {'name': 'Legacy'},
        'model': {'seed': 0xFFEC6F66, 'brightness': 'light'},
      };
      final decoded = ThemePack.fromJson<_JsonTheme>(v1Json, codec);
      expect(decoded.model.accent, const Color(0xFFEC6F66)); // fell back to seed
    });

    test('missing schemaVersion defaults to 1', () {
      final json = <String, dynamic>{
        'id': 'no-version',
        'meta': {'name': 'No Version'},
        'model': {'seed': 0xFFEC6F66, 'brightness': 'light'},
      };
      final decoded = ThemePack.fromJson<_JsonTheme>(json, codec);
      expect(decoded.model.accent, const Color(0xFFEC6F66));
    });
  });

  group('ThemePack decode errors', () {
    test('missing id throws ThemePackDecodeException', () {
      expect(
        () => ThemePack.fromJson<_JsonTheme>({
          'meta': {'name': 'X'},
          'model': {'seed': 1, 'brightness': 'light'},
        }, codec),
        throwsA(isA<ThemePackDecodeException>()),
      );
    });

    test('malformed model surfaces packId and cause', () {
      try {
        ThemePack.fromJson<_JsonTheme>({
          'id': 'broken',
          'meta': {'name': 'Broken'},
          'model': {'seed': 'not-an-int', 'brightness': 'light'},
        }, codec);
        fail('expected a ThemePackDecodeException');
      } on ThemePackDecodeException catch (e) {
        expect(e.packId, 'broken');
        expect(e.cause, isNotNull);
      }
    });

    test('decodeAll skips bad entries and collects errors', () {
      final items = <dynamic>[
        pack(id: 'ok-1').toJson(codec),
        {
          'id': 'bad',
          'meta': {'name': 'Bad'},
          'model': {'seed': 'oops', 'brightness': 'light'},
        },
        pack(id: 'ok-2').toJson(codec),
        'not even a map',
      ];

      final batch = ThemePack.decodeAll<_JsonTheme>(items, codec);
      expect(batch.packs.map((p) => p.id), ['ok-1', 'ok-2']);
      expect(batch.errors, hasLength(2));
      expect(batch.isClean, isFalse);
    });
  });
}
