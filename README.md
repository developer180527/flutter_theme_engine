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
| `ThemePack<T>` | `id`, `ThemeMeta`, and a model — the shippable unit; `themeData` is memoized. |
| `ThemePackCodec<T>` | Encodes/decodes your model to/from JSON, with schema versioning. |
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
- `FlagTrigger` — maps a `ThemeContext.flags` value to a pack (remote config,
  A/B tests, seasonal campaigns).
- `TimeOfDayTrigger` — day pack vs night pack by wall clock.
- `HighContrastTrigger` — switches to a light/dark high-contrast pack when the
  OS "increase contrast" setting is on.
- `PlatformBrightnessTrigger` — follows the OS light/dark setting.

`ThemeContext` also carries `boldText` and `reduceMotion` (both from
`MediaQuery`) for custom triggers or widgets to read directly — `reduceMotion`
in particular is meant to be fed into `MaterialApp.themeAnimationDuration`
(e.g. `Duration.zero` when true) rather than resolved into a pack switch.

Write your own by implementing `ThemeTrigger`.

## Loading themes from JSON

A theme model is developer-defined, so the engine can't auto-derive JSON for
it — implement `ThemePackCodec<T>` once per model (`encodeModel`/`decodeModel`)
and use it to serialize/deserialize packs:

```dart
final json = pack.toJson(myCodec);                       // -> Map<String, dynamic>
final pack = ThemePack.fromJson<MyTheme>(json, myCodec);  // throws ThemePackDecodeException on bad data

// A whole remote catalog, tolerating bad entries instead of failing outright:
final batch = ThemePack.decodeAll<MyTheme>(jsonList, myCodec);
engine.register(batch.packs);   // batch.errors holds anything that didn't decode
```

Every encoded pack carries a `schemaVersion` (from `ThemePackCodec.version`),
handed back into `decodeModel` so a codec can recognize and migrate payloads
written by an older version of itself. See
[`example/lib/aurora_theme_codec.dart`](example/lib/aurora_theme_codec.dart)
for a full implementation.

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
