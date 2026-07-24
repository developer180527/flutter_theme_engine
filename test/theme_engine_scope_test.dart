import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

class _TestTheme extends ThemeModel {
  const _TestTheme(this.color, this._brightness);
  final Color color;
  final Brightness _brightness;

  @override
  Brightness get brightness => _brightness;

  @override
  ThemeData toThemeData() =>
      ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: color));
}

ThemePack<_TestTheme> _pack(String id, Color c) => ThemePack<_TestTheme>(
      id: id,
      meta: ThemeMeta(name: id),
      model: _TestTheme(c, Brightness.light),
    );

void main() {
  testWidgets('ThemeEngineBuilder rebuilds subtree on apply', (tester) async {
    final engine = ThemeEngine<_TestTheme>()
      ..register([_pack('a', const Color(0xFF3366FF)), _pack('b', const Color(0xFFFF7043))]);

    await tester.pumpWidget(
      ThemeEngineBuilder<_TestTheme>(
        engine: engine,
        builder: (context, pack) => MaterialApp(
          home: Scaffold(body: Text('active:${pack.id}')),
        ),
      ),
    );

    expect(find.text('active:a'), findsOneWidget);

    await engine.apply('b');
    await tester.pump();

    expect(find.text('active:b'), findsOneWidget);
    expect(find.text('active:a'), findsNothing);
  });

  testWidgets('ThemeEngineScope.of exposes the engine to descendants',
      (tester) async {
    final engine = ThemeEngine<_TestTheme>()
      ..register([_pack('a', const Color(0xFF3366FF))]);

    late ThemeEngine<_TestTheme> resolved;
    await tester.pumpWidget(
      ThemeEngineBuilder<_TestTheme>(
        engine: engine,
        builder: (context, pack) => MaterialApp(
          home: Builder(
            builder: (context) {
              resolved = ThemeEngineScope.of<_TestTheme>(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(resolved, same(engine));
  });

  testWidgets(
      'ThemeContext.fromContext reads accessibility signals from MediaQuery',
      (tester) async {
    late ThemeContext resolved;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          highContrast: true,
          boldText: true,
          disableAnimations: true,
          platformBrightness: Brightness.dark,
        ),
        child: Builder(
          builder: (context) {
            resolved = ThemeContext.fromContext(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(resolved.highContrast, isTrue);
    expect(resolved.boldText, isTrue);
    expect(resolved.reduceMotion, isTrue);
    expect(resolved.platformBrightness, Brightness.dark);
  });
}
