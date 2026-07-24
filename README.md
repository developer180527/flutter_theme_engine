# flutter_theme_engine

A one-click theme engine for Flutter. Define **your own** theme model, ship
themes as distributable **packs**, and switch between them in a single call —
either explicitly or automatically from app state via **triggers**.

> Status: `0.1.0` MVP. The code in this repo has not been compiled in CI yet
> (no Flutter toolchain in the authoring environment); run `flutter test` and
> `flutter analyze` locally before publishing.

## Why

Vanilla Flutter gives you `ThemeData` + `Theme.of(context)`. That's enough for
one or two themes hardcoded in `main.dart`, but it doesn't scale to an app that
wants many themes, custom design tokens, and automatic theme selection. This
package adds three things on top:

1. **Theme packs** — a theme is a named, versioned, shippable object, not a
   `ThemeData` buried in your widget tree. Author them in code, load from JSON,
   or fetch remotely.
2. **A developer-defined model** — extend `ThemeModel` and add whatever tokens
   your app needs (`brandGradient`, `success`, `chartColors`, …) that
   `ThemeData` has no concept of.
3. **A resolution engine** — apply the right theme based on state/trigger (user
   choice, time of day, platform brightness, feature flags) in one call, with
   persistence.

## Architecture

```
ThemeEngineScope / ThemeEngineBuilder   ← exposes current theme to the tree
        │
ThemeEngine<T>  (business logic)        ← register, apply, evaluate, persist
        │
ThemePack<T>    (distributable unit)    ← id + metadata + model
        │
ThemeModel      (you define this)       ← custom tokens + toThemeData()
```

| Piece | Responsibility |
|-------|----------------|
| `ThemeModel` | Your tokens + `toThemeData()` mapping onto Material. |
| `ThemePack<T>` | `id`, `ThemeMeta`, and a model — the shippable unit. |
| `ThemeTrigger` | Decides which pack wins for a given `ThemeContext`. |
| `ThemeEngine<T>` | Registry + resolver + persistence (`ChangeNotifier`). |
| `ThemeStore` | Pluggable persistence (`SharedPreferences` / in-memory). |
| `ThemeEngineScope` / `ThemeEngineBuilder` | Wire it into the widget tree. |

## Quick start

```dart
// 1. Define your model.
class MyTheme extends ThemeModel {
  const MyTheme({required this.seed, required Brightness brightness})
      : _brightness = brightness;
  final Color seed;
  final Brightness _brightness;
  @override
  Brightness get brightness => _brightness;
  @override
  ThemeData toThemeData() => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: _brightness),
        useMaterial3: true,
      );
}

// 2. Build the engine and register packs.
final engine = ThemeEngine<MyTheme>(store: SharedPreferencesThemeStore())
  ..register(myPacks)
  ..addTrigger(const UserSelectionTrigger())
  ..addTrigger(const PlatformBrightnessTrigger(lightId: 'light', darkId: 'dark'));
await engine.restore();

// 3. Wire it in.
ThemeEngineBuilder<MyTheme>(
  engine: engine,
  builder: (context, pack) => MaterialApp(
    theme: pack.themeData,      // MaterialApp crossfades on change for free
    home: const HomeScreen(),
  ),
);

// 4. Switch in one click, anywhere.
ThemeEngineScope.of<MyTheme>(context).apply('dark');

// …or let triggers decide from current state:
engine.evaluate(ThemeContext.fromContext(context));
```

## Triggers

Triggers are evaluated in descending `priority`; the first to return a
registered pack id wins, otherwise the fallback stays active. Built-ins:

- `UserSelectionTrigger` — honors an explicit choice (highest priority).
- `PlatformBrightnessTrigger` — follows the OS light/dark setting.
- `TimeOfDayTrigger` — day pack vs night pack by wall clock.
- `FlagTrigger` — maps a `ThemeContext.flags` value to a pack (remote config,
  A/B tests, seasonal campaigns).

Write your own by implementing `ThemeTrigger`.

## On "hundreds of themes"

Holding hundreds of themes in memory isn't the interesting problem — apps ship
a handful at runtime. The scalability that matters is **authoring**: make one
theme cheap to define. Use `ThemePack.copyWith` (and a shared base model) so a
new theme is a small diff, not a full definition. That's how one app can offer
a large catalogue without a large codebase.

## Example

See [`example/`](example/) for a runnable app with four packs, a picker,
custom tokens (`brandGradient`, `success`), automatic trigger evaluation, and
`SharedPreferences` persistence.

## License

MIT — see [LICENSE](LICENSE).
