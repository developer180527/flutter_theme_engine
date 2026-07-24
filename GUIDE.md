# Integration Guide

How to add `flutter_theme_engine` to your app, define your own themes, and
switch them with one call. Everything here is exercised by the runnable
[`example/`](example/) app.

- [1. Install](#1-install)
- [2. Define your theme model](#2-define-your-theme-model)
- [3. Author theme packs](#3-author-theme-packs)
- [4. Create the engine](#4-create-the-engine)
- [5. Wire it into the widget tree](#5-wire-it-into-the-widget-tree)
- [6. Switch themes (one click)](#6-switch-themes-one-click)
- [7. Read custom tokens anywhere](#7-read-custom-tokens-anywhere)
- [8. Automatic theming with triggers](#8-automatic-theming-with-triggers)
- [9. Persistence](#9-persistence)
- [10. Recipes](#10-recipes)
- [Cheat sheet](#cheat-sheet)

---

## 1. Install

```yaml
# pubspec.yaml
dependencies:
  flutter_theme_engine: ^0.1.0
```

```dart
import 'package:flutter_theme_engine/flutter_theme_engine.dart';
```

---

## 2. Define your theme model

A **theme model** is *your* design vocabulary. Extend `ThemeModel`, add whatever
tokens your app needs (colors, gradients, spacing, corner radii, chart
palettes — anything), and implement `toThemeData()` to map them onto Flutter's
Material theming.

```dart
class AppTheme extends ThemeModel {
  const AppTheme({
    required this.seed,
    required Brightness brightness,
    required this.accent,       // a custom semantic token
    required this.heroGradient, // a token ThemeData has no concept of
    required this.cardRadius,   // a *non-color* token
  }) : _brightness = brightness;

  final Color seed;
  final Brightness _brightness;
  final Color accent;
  final List<Color> heroGradient;
  final double cardRadius;

  @override
  Brightness get brightness => _brightness;

  @override
  ThemeData toThemeData() {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: _brightness);
    return ThemeData(
      colorScheme: scheme.copyWith(secondary: accent),
      useMaterial3: true,
      cardTheme: CardThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
    );
  }
}
```

You only implement two members:

| Member | Purpose |
| --- | --- |
| `brightness` | Lets brightness-aware triggers and Material slots stay coherent. |
| `toThemeData()` | Converts your tokens into a Flutter `ThemeData`. |

> **Why a model instead of raw `ThemeData`?** `ThemeData` can't hold a gradient,
> a numeric radius token, or a semantic `success` color. Your model can — and
> `toThemeData()` is the one place that projects those tokens onto Material.

There's an optional third member, `lerp()`, covered in
[INTERNALS.md](INTERNALS.md#animated-transitions); you rarely need it.

---

## 3. Author theme packs

A **pack** is a shippable unit of theming: a stable `id`, human-facing `meta`,
and one instance of your model. Packs are just data, so you can write them in
code, deserialize them from JSON, or fetch them from a server.

```dart
final appPacks = <ThemePack<AppTheme>>[
  const ThemePack<AppTheme>(
    id: 'dawn',                        // stable selector id
    meta: ThemeMeta(
      name: 'Dawn',                    // shown in a picker
      description: 'Soft light theme.',
      tags: <String>['light', 'default'],
    ),
    model: AppTheme(
      seed: Color(0xFFEC6F66),
      brightness: Brightness.light,
      accent: Color(0xFFF3A183),
      heroGradient: <Color>[Color(0xFFF3A183), Color(0xFFEC6F66)],
      cardRadius: 20,
    ),
  ),
  // ...more packs (see example/lib/aurora_packs.dart for four)
];
```

Authoring many themes cheaply? Use `pack.copyWith(...)` to derive variants off a
shared base instead of writing each one out in full.

`pack.themeData` (the `ThemeData` your model resolves to) is memoized per pack
instance, so reading it repeatedly — e.g. once per rebuild via
`ThemeEngineBuilder` — doesn't re-run `toThemeData()` each time.

### Loading packs from JSON

Because a model is developer-defined, the engine can't auto-serialize it —
implement `ThemePackCodec<T>` once to bridge your model to/from a JSON map:

```dart
class AppThemeCodec extends ThemePackCodec<AppTheme> {
  const AppThemeCodec();

  @override
  int get version => 1; // bump when encodeModel's shape changes

  @override
  Map<String, dynamic> encodeModel(AppTheme model) => {
        'seed': model.seed.toARGB32(),
        'brightness': model.brightness.name,
        'accent': model.accent.toARGB32(),
        'heroGradient': model.heroGradient.map((c) => c.toARGB32()).toList(),
        'cardRadius': model.cardRadius,
      };

  @override
  AppTheme decodeModel(Map<String, dynamic> json, int schemaVersion) => AppTheme(
        seed: Color(json['seed'] as int),
        brightness: Brightness.values.byName(json['brightness'] as String),
        accent: Color(json['accent'] as int),
        heroGradient: (json['heroGradient'] as List)
            .map((v) => Color(v as int))
            .toList(),
        cardRadius: (json['cardRadius'] as num).toDouble(),
      );
}
```

Then, wherever you fetch or bundle the catalog:

```dart
const codec = AppThemeCodec();

// One pack:
final json = pack.toJson(codec);
final pack = ThemePack.fromJson<AppTheme>(json, codec);

// A remote catalog — tolerate bad entries instead of failing the whole batch:
final batch = ThemePack.decodeAll<AppTheme>(jsonList, codec);
engine.register(batch.packs);
if (!batch.isClean) {
  // batch.errors is a List<ThemePackDecodeException> — log/report as needed.
}
```

`schemaVersion` is stamped from `codec.version` on encode and handed back into
`decodeModel` on decode, so a codec can branch on it to keep reading catalogs
written by an older version of itself (see the dartdoc on `ThemePackCodec` for
a worked migration example). Malformed or tampered JSON never reaches your
model constructor uncaught — decoding failures surface as a single
`ThemePackDecodeException` (with the offending `packId` and the underlying
cause), not a raw `TypeError`.

---

## 4. Create the engine

The engine holds the packs, decides which is active, persists the choice, and
notifies the UI. It's generic over *your* model type — `ThemeEngine<AppTheme>`.

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final engine = ThemeEngine<AppTheme>(store: SharedPreferencesThemeStore())
    ..register(appPacks)                       // first pack becomes the fallback
    ..addTrigger(const UserSelectionTrigger())
    ..addTrigger(const PlatformBrightnessTrigger(lightId: 'dawn', darkId: 'aurora'));

  await engine.restore(); // recover the last saved choice before first paint

  runApp(MyApp(engine: engine));
}
```

- The **first** pack you register becomes the **fallback** (used when nothing
  else has an opinion). Override with `engine.setFallback('id')`.
- `store:` is optional. Omit it for an in-memory store (nothing persists).

---

## 5. Wire it into the widget tree

Drop `ThemeEngineBuilder` at the top. It provides the engine to descendants
*and* rebuilds with the active pack whenever the theme changes.

```dart
class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.engine});
  final ThemeEngine<AppTheme> engine;

  @override
  Widget build(BuildContext context) {
    return ThemeEngineBuilder<AppTheme>(
      engine: engine,
      builder: (context, pack) => MaterialApp(
        theme: pack.themeData,   // MaterialApp crossfades between themes for free
        home: const HomeScreen(),
      ),
    );
  }
}
```

---

## 6. Switch themes (one click)

Anywhere below the builder, grab the engine and call `apply(id)`:

```dart
final engine = ThemeEngineScope.of<AppTheme>(context);

// Build a picker from the registered packs:
for (final pack in engine.packs)
  RadioListTile<String>(
    title: Text(pack.meta.name),
    value: pack.id,
    groupValue: engine.currentId,
    onChanged: (id) => engine.apply(id!),   // <- the one-click switch
  );
```

`apply()` updates the active pack, persists it (by default), and notifies
listeners — the whole subtree rebuilds and `MaterialApp` crossfades to the new
`ThemeData`.

---

## 7. Read custom tokens anywhere

`toThemeData()` only carries the tokens Material understands. To read your
*custom* tokens (gradients, radii, semantic colors), reach the active model
directly. A `BuildContext` extension makes this ergonomic:

```dart
extension AppThemeContext on BuildContext {
  AppTheme get appTheme => ThemeEngineScope.of<AppTheme>(this).current.model;
}

// then, in any widget:
Container(
  decoration: BoxDecoration(
    gradient: LinearGradient(colors: context.appTheme.heroGradient),
    borderRadius: BorderRadius.circular(context.appTheme.cardRadius),
  ),
);
```

Because `ThemeEngineScope.of` establishes an `InheritedWidget` dependency, these
reads rebuild automatically on theme change.

---

## 8. Automatic theming with triggers

A **trigger** answers "which pack should be active given the current state?".
The engine consults them in descending `priority`; the first to return a
registered id wins, and if all abstain the fallback stays. Built-in triggers:

| Trigger | Picks based on | Default priority |
| --- | --- | --- |
| `UserSelectionTrigger` | an explicit user choice | 1000 |
| `FlagTrigger` | a `ThemeContext.flags` value (remote config / A/B / seasonal) | 200 |
| `TimeOfDayTrigger` | wall-clock hour (day/night) | 100 |
| `HighContrastTrigger` | the OS "increase contrast" setting (light/dark variant) | 75 |
| `PlatformBrightnessTrigger` | the OS light/dark setting | 50 |

`HighContrastTrigger` abstains when contrast isn't increased, so it composes
naturally above `PlatformBrightnessTrigger`:

```dart
engine
  ..addTrigger(const UserSelectionTrigger())
  ..addTrigger(const HighContrastTrigger(lightId: 'light_hc', darkId: 'dark_hc'))
  ..addTrigger(const PlatformBrightnessTrigger(lightId: 'light', darkId: 'dark'));
```

`ThemeContext` also carries `boldText` and `reduceMotion`, populated from
`MediaQuery` by `ThemeContext.fromContext`. Neither is resolved into a pack
switch by a built-in trigger — bold text is usually a font-weight concern
within a theme, and reduced motion is about animation duration, not which
theme is active. Feed `reduceMotion` into `MaterialApp.themeAnimationDuration`
so the crossfade itself respects it:

```dart
MaterialApp(
  theme: pack.themeData,
  themeAnimationDuration: MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 200),
  home: const HomeScreen(),
)
```

Evaluate them from app state:

```dart
// e.g. behind an "Auto" button:
engine.evaluate(ThemeContext.fromContext(context));
```

Write your own by implementing `ThemeTrigger`:

```dart
class SeasonTrigger extends ThemeTrigger {
  const SeasonTrigger();
  @override
  int get priority => 150;
  @override
  String? resolve(ThemeContext ctx, Set<String> availableIds) {
    final id = ctx.now.month == 12 ? 'winter' : null;
    return (id != null && availableIds.contains(id)) ? id : null; // else abstain
  }
}
```

> Trigger-driven changes are **not** persisted by default — they're derived
> from state, not an explicit user choice. An explicit `apply()` is.

---

## 9. Persistence

Pass a `ThemeStore` to the engine:

- `SharedPreferencesThemeStore()` — persists the selected id across restarts.
- `InMemoryThemeStore()` — the default; nothing survives a restart (great in tests).

Only **explicit** selections are written (`apply`, or `evaluate(persist: true)`).
Call `engine.restore()` once after registering packs to recover the last choice,
and `engine.reset()` to clear it and fall back.

Implement `ThemeStore` yourself to back it with a database, secure storage, or a
synced account.

---

## 10. Recipes

**Multiple independent theme domains.** The engine is keyed by model type, so
two engines with different model types coexist without collision —
`ThemeEngineScope.of<AppTheme>` and `ThemeEngineScope.of<ChartTheme>` resolve
independently.

**Light/dark that follows the OS, but lets the user override.** Register a
`UserSelectionTrigger` (priority 1000) above a `PlatformBrightnessTrigger`
(priority 50). An explicit `apply()` wins; clear it with `reset()` to fall back
to following the OS.

**Hundreds of themes.** Author a base pack, then generate variants with
`base.copyWith(id: ..., model: ...)` rather than writing each in full.

**Remote / downloadable packs.** Implement a `ThemePackCodec<T>` once, then
`ThemePack.decodeAll(jsonList, codec)` and `engine.register(batch.packs)` at
runtime — see [Loading packs from JSON](#3-author-theme-packs) above.

**Accessible high-contrast variants.** Author `light_hc`/`dark_hc` packs
alongside your normal ones, register `HighContrastTrigger` between
`FlagTrigger`/`TimeOfDayTrigger` and `PlatformBrightnessTrigger`, and it picks
the right one automatically when the OS "increase contrast" setting is on —
no app-level branching needed.

---

## Cheat sheet

```dart
engine.register(packs);            // add packs (first = fallback)
engine.setFallback('id');          // change the fallback
engine.apply('id');                // one-click switch (persists by default)
engine.evaluate(themeContext);     // let triggers decide (not persisted)
engine.restore();                  // recover last saved selection
engine.reset();                    // clear selection -> fallback
engine.current;                    // active ThemePack<T>
engine.currentId;                  // active id
engine.packs;                      // all registered packs
engine.addTrigger(trigger);        // register a trigger

ThemeEngineScope.of<T>(context);       // nearest engine (rebuilds on change)
ThemeEngineScope.maybeOf<T>(context);  // nullable variant

pack.toJson(codec);                        // -> Map<String, dynamic>
ThemePack.fromJson<T>(json, codec);        // throws ThemePackDecodeException
ThemePack.decodeAll<T>(jsonList, codec);   // -> ThemePackBatch<T> (packs + errors)
```

For how these pieces work under the hood, see [INTERNALS.md](INTERNALS.md).
