import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

import 'package:flutter_theme_engine_example/aurora_theme.dart';
import 'package:flutter_theme_engine_example/aurora_packs.dart';
import 'package:flutter_theme_engine_example/main.dart';

void main() {
  testWidgets('renders each AuroraTheme pack (visual goldens)',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final engine = ThemeEngine<AuroraTheme>()..register(auroraPacks);
    await tester.pumpWidget(MyApp(engine: engine));
    await tester.pumpAndSettle();

    // Fallback pack (Dawn, light).
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/theme_dawn.png'),
    );

    // One-click switch to a dark pack and re-render.
    await tester.tap(find.text('Nebula'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/theme_nebula.png'),
    );
  });
}
