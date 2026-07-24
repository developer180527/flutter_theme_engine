import 'package:flutter/material.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

import 'aurora_theme.dart';
import 'aurora_packs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A fresh, developer-defined model type (AuroraTheme) drives the engine —
  // demonstrating the package works with any type extending ThemeModel.
  final engine = ThemeEngine<AuroraTheme>(store: SharedPreferencesThemeStore())
    ..register(auroraPacks)
    ..addTrigger(const UserSelectionTrigger())
    ..addTrigger(const PlatformBrightnessTrigger(
      lightId: 'dawn',
      darkId: 'aurora',
    ));

  // Recover the last explicit choice from disk before first paint.
  await engine.restore();

  runApp(MyApp(engine: engine));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.engine});

  final ThemeEngine<AuroraTheme> engine;

  @override
  Widget build(BuildContext context) {
    return ThemeEngineBuilder<AuroraTheme>(
      engine: engine,
      builder: (context, pack) {
        return MaterialApp(
          title: 'Theme Engine Demo',
          // MaterialApp crossfades between themes automatically.
          theme: pack.themeData,
          home: const HomeScreen(),
        );
      },
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final engine = ThemeEngineScope.of<AuroraTheme>(context);
    final active = engine.current;
    final model = active.model;

    return Scaffold(
      appBar: AppBar(title: Text('Theme: ${active.meta.name}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // Showcase custom tokens: the hero gradient + the cardRadius token.
          Container(
            height: 120,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(model.cardRadius),
              gradient: LinearGradient(colors: model.heroGradient),
            ),
            alignment: Alignment.center,
            child: const Text(
              'Custom heroGradient + cardRadius tokens',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Icon(Icons.bolt, color: model.accent),
              const SizedBox(width: 8),
              Text('Custom accent token (radius ${model.cardRadius.toInt()})'),
            ],
          ),
          const SizedBox(height: 24),
          Text('Pick a theme (one click):',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final pack in engine.packs)
            RadioListTile<String>(
              title: Text(pack.meta.name),
              subtitle: pack.meta.description == null
                  ? null
                  : Text(pack.meta.description!),
              value: pack.id,
              groupValue: engine.currentId,
              onChanged: (id) {
                if (id != null) engine.apply(id);
              },
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              // Let triggers decide from current state (e.g. platform theme).
              engine.evaluate(ThemeContext.fromContext(context));
            },
            icon: const Icon(Icons.auto_mode),
            label: const Text('Auto (evaluate triggers)'),
          ),
          OutlinedButton.icon(
            onPressed: engine.reset,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Reset to fallback'),
          ),
        ],
      ),
    );
  }
}
