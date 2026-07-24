import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

import 'package:flutter_theme_engine_example/aurora_theme.dart';
import 'package:flutter_theme_engine_example/aurora_packs.dart';
import 'package:flutter_theme_engine_example/main.dart';

void main() {
  testWidgets('one-click switching swaps the active AuroraTheme pack',
      (tester) async {
    final engine = ThemeEngine<AuroraTheme>()..register(auroraPacks);

    await tester.pumpWidget(MyApp(engine: engine));
    await tester.pumpAndSettle();

    // Starts on the fallback (first registered pack).
    expect(find.text('Theme: Dawn'), findsOneWidget);
    expect(engine.current.model.cardRadius, 20);

    // One click on a different pack.
    await tester.tap(find.text('Nebula'));
    await tester.pumpAndSettle();

    // Active pack, custom tokens, and the AppBar all reflect the new theme.
    expect(find.text('Theme: Nebula'), findsOneWidget);
    expect(engine.currentId, 'nebula');
    expect(engine.current.model.cardRadius, 32);
    expect(engine.current.model.brightness, Brightness.dark);
    expect(engine.current.model.accent, const Color(0xFFE100FF));
  });
}
