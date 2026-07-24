import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';
import 'package:flutter_theme_engine_example/aurora_packs.dart';
import 'package:flutter_theme_engine_example/aurora_theme_codec.dart';

void main() {
  const codec = AuroraThemeCodec();

  test('every bundled Aurora pack round-trips through JSON', () {
    for (final pack in auroraPacks) {
      final json = pack.toJson(codec);
      final decoded = ThemePack.fromJson(json, codec);

      expect(decoded.id, pack.id);
      expect(decoded.meta.name, pack.meta.name);
      expect(decoded.model.seed, pack.model.seed);
      expect(decoded.model.brightness, pack.model.brightness);
      expect(decoded.model.accent, pack.model.accent);
      expect(decoded.model.heroGradient, pack.model.heroGradient);
      expect(decoded.model.cardRadius, pack.model.cardRadius);
    }
  });

  test('a whole catalog decodes via decodeAll with no errors', () {
    final items = auroraPacks.map((p) => p.toJson(codec)).toList();
    final batch = ThemePack.decodeAll(items, codec);
    expect(batch.isClean, isTrue);
    expect(batch.packs, hasLength(auroraPacks.length));
  });
}
