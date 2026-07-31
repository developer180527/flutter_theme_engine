// Registering a trigger has to actually do something.
//
// It did not. ThemeEngineBuilder built the subtree and rebuilt on changes,
// but nothing ever constructed a ThemeContext or called evaluate, so every
// registered trigger was inert. The visible symptom in a consuming app was
// that clearing the selection to "follow the system appearance" fell through
// to the fallback pack — light, in a dark-mode OS — because the brightness
// trigger was never consulted.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

class _T extends ThemeModel {
  const _T(this.brightness);
  @override
  final Brightness brightness;
  @override
  ThemeData toThemeData() => ThemeData(brightness: brightness);
}

ThemePack<_T> _pack(String id, Brightness b) =>
    ThemePack<_T>(id: id, meta: ThemeMeta(name: id), model: _T(b));

Future<ThemeEngine<_T>> _pumpUnder(
  WidgetTester tester,
  Brightness platform,
) async {
  final engine = ThemeEngine<_T>()
    ..register([_pack('light', Brightness.light), _pack('dark', Brightness.dark)])
    ..addTrigger(const UserSelectionTrigger())
    ..addTrigger(
      const PlatformBrightnessTrigger(lightId: 'light', darkId: 'dark'),
    );

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(platformBrightness: platform),
      child: ThemeEngineBuilder<_T>(
        engine: engine,
        builder: (_, pack) => MaterialApp(home: Text(pack.id)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return engine;
}

void main() {
  testWidgets('a registered brightness trigger is actually consulted', (
    tester,
  ) async {
    final engine = await _pumpUnder(tester, Brightness.dark);
    expect(
      engine.currentId,
      'dark',
      reason: 'the trigger resolved dark; if this is the fallback instead, '
          'evaluate was never called',
    );
  });

  testWidgets('an explicit choice outranks the platform', (tester) async {
    final engine = await _pumpUnder(tester, Brightness.dark);
    await engine.apply('light');
    await tester.pumpAndSettle();
    expect(engine.currentId, 'light');
    expect(engine.userSelection, 'light');
  });

  testWidgets('reset hands control back to the platform, not the fallback', (
    tester,
  ) async {
    final engine = await _pumpUnder(tester, Brightness.dark);
    await engine.apply('light');
    await tester.pumpAndSettle();

    await engine.reset();
    await tester.pumpAndSettle();

    expect(
      engine.currentId,
      'dark',
      reason: 'following the system in a dark OS means dark — falling back to '
          'the first registered pack is the bug this guards',
    );
    expect(engine.userSelection, isNull);
  });

  testWidgets('the theme follows the OS changing under it', (tester) async {
    final engine = await _pumpUnder(tester, Brightness.light);
    expect(engine.currentId, 'light');

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(platformBrightness: Brightness.dark),
        child: ThemeEngineBuilder<_T>(
          engine: engine,
          builder: (_, pack) => MaterialApp(home: Text(pack.id)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(engine.currentId, 'dark');
  });
}
