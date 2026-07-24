# Internals

How `flutter_theme_engine` works under the hood. For usage, see
[GUIDE.md](GUIDE.md). File references point at [`lib/src/`](lib/src/).

- [Design goals](#design-goals)
- [The pieces](#the-pieces)
- [Type parameter `T`: the spine](#type-parameter-t-the-spine)
- [The engine](#the-engine)
- [Resolution: explicit vs. triggers vs. fallback](#resolution-explicit-vs-triggers-vs-fallback)
- [Reactivity: how the UI rebuilds](#reactivity-how-the-ui-rebuilds)
- [Persistence](#persistence)
- [Animated transitions](#animated-transitions)
- [End-to-end: a single tap](#end-to-end-a-single-tap)
- [Design trade-offs](#design-trade-offs)

---

## Design goals

1. **Developer-defined tokens.** Flutter's `ThemeData` can't hold a gradient, a
   numeric radius, or a semantic `success` color. The engine lets you define an
   arbitrary model and carry those tokens end to end.
2. **One-click switching.** Selecting a theme is a single `apply(id)` call.
3. **Distributable themes.** A theme is plain data (`ThemePack`) that can be
   authored in code, serialized, or fetched remotely.
4. **State-driven theming.** Themes can be *resolved* from app state (user
   choice, time, OS brightness, feature flags) via composable triggers.
5. **No state-management lock-in.** The core is a `ChangeNotifier`; it plugs into
   any state solution through a thin adapter.

---

## The pieces

| File | Type | Responsibility |
| --- | --- | --- |
| `theme_model.dart` | `ThemeModel` (abstract) | The contract your theme extends; projects tokens onto `ThemeData`. |
| `theme_meta.dart` | `ThemeMeta` | Human-facing metadata (name, description, tags), separate from the model. |
| `theme_pack.dart` | `ThemePack<T>` | A shippable bundle: `id` + `meta` + `model`, memoized `themeData`, JSON (de)serialization. |
| `theme_pack_codec.dart` | `ThemePackCodec<T>`, `ThemePackDecodeException` | Bridges your model to/from JSON, with schema versioning. |
| `theme_trigger.dart` | `ThemeContext`, `ThemeTrigger` + built-ins | State snapshot and the rules that resolve a pack from it. |
| `theme_store.dart` | `ThemeStore` + two impls | Pluggable persistence of the selected id. |
| `theme_engine.dart` | `ThemeEngine<T>` | The core: holds packs, resolves the active one, persists, notifies. |
| `theme_engine_scope.dart` | `ThemeEngineScope<T>`, `ThemeEngineBuilder<T>` | Bridges the engine into the widget tree. |

The dependency direction is one-way: the scope/builder depend on the engine; the
engine depends on packs, triggers, and the store; models and meta depend on
nothing but Flutter. There is no back-reference from a model to the engine.

---

## Type parameter `T`: the spine

Everything is generic over `T extends ThemeModel`. This one parameter threads a
single concrete model type through the whole system:

```
ThemePack<T>  ->  ThemeEngine<T>  ->  ThemeEngineScope<T>  ->  of<T>(context)
```

The payoff is that `engine.current.model` is statically typed as **your** `T`,
so reading `context.appTheme.heroGradient` needs no cast. It also makes the
lookup type-keyed (see below), letting two engines of different model types
coexist in the same tree without colliding.

`ThemeModel` itself is deliberately tiny — `brightness`, `toThemeData()`, and an
optional `lerp()`. Keeping the contract minimal is what lets an app model carry
*anything* while the engine stays agnostic about what a "theme" contains.

---

## The engine

`ThemeEngine<T> extends ChangeNotifier` (`theme_engine.dart`). State it holds:

```dart
final Map<String, ThemePack<T>> _packs;  // insertion-ordered registry, keyed by id
final List<ThemeTrigger> _triggers;       // kept sorted by descending priority
String? _currentId;                        // explicit selection, or null
String? _fallbackId;                       // first-registered pack, or setFallback()
final ThemeStore _store;                    // persistence backend
```

Key behaviors:

- **`register(packs)`** inserts into the map (so `packs` preserves registration
  order) and, the first time, sets `_fallbackId` to the first pack. Re-registering
  an existing id replaces it.
- **`addTrigger(t)`** appends then re-sorts by `priority` descending, so
  evaluation is a simple front-to-back scan.
- **`current`** returns `_packs[_currentId ?? _fallbackId]`, throwing a
  `StateError` if nothing is registered — a fail-fast guard against reading a
  theme before setup.
- Mutating methods (`apply`, `evaluate`, `register`, `reset`, `restore`,
  `setFallback`) call `notifyListeners()` when the active theme could have
  changed. That single notification is the entire reactivity mechanism.

---

## Resolution: explicit vs. triggers vs. fallback

There are two ways a pack becomes active, plus a fallback:

**1. Explicit — `apply(id)`** (`theme_engine.dart`)

```
_requireRegistered(id)         // ArgumentError if unknown
if _currentId == id: (re-persist if asked) and return   // no-op fast path
_currentId = id
if persist: _store.write(id)   // explicit choices persist by default
notifyListeners()
```

**2. Trigger-driven — `evaluate(ctx)`**

```
for trigger in _triggers (already sorted by priority desc):
    resolved = trigger.resolve(ctx, ids)
    if resolved != null: apply(resolved, persist: false); return resolved
// no trigger had an opinion -> keep fallback
```

Each `ThemeTrigger.resolve(ctx, availableIds)` returns a pack id or `null` to
**abstain**. Two rules make this composable:

- **Priority ordering** — the first non-null wins, so a high-priority
  `UserSelectionTrigger` (1000) overrides a low-priority
  `PlatformBrightnessTrigger` (50).
- **Availability-aware abstention** — a trigger is handed the set of registered
  ids and is expected to abstain if its target isn't installed, so a rule
  degrades gracefully instead of selecting a missing pack.

**3. Fallback** — if `_currentId` is null and every trigger abstains, `current`
resolves through `_fallbackId`.

Trigger changes are **not** persisted (they're derived from state); explicit
`apply()` is. That asymmetry is intentional: restart should restore what the
*user* chose, then let triggers re-derive everything else from fresh state.

`ThemeContext` (`theme_trigger.dart`) is the immutable snapshot triggers read —
`now`, `platformBrightness`, optional `userSelection`, a free-form `flags` map
for custom signals, and the accessibility triggers `highContrast`, `boldText`,
`reduceMotion`. `ThemeContext.fromContext(context)` builds one from
`MediaQuery` (brightness + all three accessibility flags) and the wall clock.

Of the three accessibility flags, only `highContrast` drives a built-in
trigger (`HighContrastTrigger`, priority 75 — between `TimeOfDayTrigger` and
`PlatformBrightnessTrigger`, so an accessibility need overrides a plain
light/dark pick but not an explicit selection or a campaign flag). It follows
the same abstention shape as `PlatformBrightnessTrigger`: resolve to a light
or dark high-contrast pack id when `ctx.highContrast` is true, else abstain
and let the next trigger decide. `boldText` and `reduceMotion` are exposed on
the context but deliberately not turned into pack switches — bold text is a
font-weight concern inside a theme, and reduced motion is an animation
*duration* concern (feed it into `MaterialApp.themeAnimationDuration`), not a
reason to change which theme is active.

---

## Reactivity: how the UI rebuilds

The bridge is `theme_engine_scope.dart`, built on Flutter primitives — no custom
`InheritedWidget` bookkeeping:

- **`ThemeEngineScope<T>` extends `InheritedNotifier<ThemeEngine<T>>`.** Because
  the engine *is* the notifier, when it calls `notifyListeners()` the framework
  marks every dependent of the scope for rebuild.
- **`ThemeEngineScope.of<T>(context)`** uses
  `dependOnInheritedWidgetOfExactType<ThemeEngineScope<T>>()`. The
  `exact type` includes the generic argument, so `ThemeEngineScope<AppTheme>`
  and `ThemeEngineScope<ChartTheme>` are distinct inherited widgets — that's what
  makes multiple model domains coexist. `maybeOf` is the nullable variant.
- **`ThemeEngineBuilder<T>`** composes two things: it mounts a
  `ThemeEngineScope<T>` (so descendants can call `of`) *and* wraps its `builder`
  in a `ListenableBuilder` listening to the engine. So the subtree rebuilds on
  every theme change, and the builder is handed `engine.current`. It renders a
  `SizedBox.shrink()` while no packs are registered, guarding the `current`
  `StateError`.

Two rebuild paths, one trigger (`notifyListeners`):

```
                         notifyListeners()
                        /                 \
        ListenableBuilder                  InheritedNotifier
        (ThemeEngineBuilder)               (ThemeEngineScope dependents)
        rebuilds MaterialApp               rebuild widgets that called of<T>()
        with the new pack                  to read custom tokens
```

---

## Persistence

`ThemeStore` (`theme_store.dart`) is a three-method interface —
`read()`, `write(id)`, `clear()`:

- **`InMemoryThemeStore`** — the default when no store is passed; holds the id in
  a field. Nothing survives a restart. Ideal for tests.
- **`SharedPreferencesThemeStore`** — writes the id under a configurable key via
  `shared_preferences`. This is the package's only third-party dependency, and
  it lives *behind* this interface — the engine never imports it directly.

Flow: `apply()` (and `evaluate(persist: true)`) call `write`; `restore()` reads
the saved id and adopts it *only if it still maps to a registered pack* (so a
removed pack can't resurrect a dangling selection); `reset()` clears and reverts
to the fallback. Swap in a database or synced backend by implementing the three
methods.

---

## Animated transitions

Theme crossfades are mostly free: feeding `pack.themeData` into
`MaterialApp.theme` lets Flutter's built-in `AnimatedTheme` interpolate via
`ThemeData.lerp` on every change. So Material-level tokens animate with no work.

`ThemeModel.lerp(other, t)` exists for the tokens Material *doesn't* know about —
a gradient, a custom radius. The default implementation is a hard switch at
`t < 0.5`. Override it only if you drive an explicit animation over your custom
tokens; the common path never touches it.

---

## End-to-end: a single tap

Tracing `onChanged: (id) => engine.apply(id!)` from
[the example](example/lib/main.dart):

1. **`apply('nebula')`** validates the id, sets `_currentId = 'nebula'`, calls
   `_store.write('nebula')`, then `notifyListeners()`.
2. The engine (an `InheritedNotifier` *and* a `ListenableBuilder` listenable)
   fires both rebuild paths.
3. `ThemeEngineBuilder`'s `ListenableBuilder` rebuilds with
   `engine.current` = the Nebula pack and passes `pack.themeData` into
   `MaterialApp`.
4. `MaterialApp`'s `AnimatedTheme` crossfades Material tokens to the new
   `ColorScheme`.
5. Widgets that called `ThemeEngineScope.of<AppTheme>(context)` (e.g. to read
   `heroGradient` / `cardRadius`) are dependents of the scope, so they rebuild
   and repaint with the new custom tokens.

One `apply` → one `notifyListeners` → the entire visible theme swaps. This exact
path is asserted in `example/test/theme_switching_test.dart` and rendered in the
goldens under `example/test/goldens/`.

---

## `themeData` memoization

`ThemePack.themeData` (`theme_pack.dart`) calls `model.toThemeData()` once per
pack *instance* and caches the result in a `static final Expando<ThemeData>`
keyed by object identity:

```dart
ThemeData get themeData => _themeDataCache[this] ??= model.toThemeData();
```

An `Expando` rather than a mutable field is what lets `ThemePack` stay
`const`-constructible (a `const` constructor requires every instance field to
be `final`) while still caching — and because an `Expando` holds its keys
weakly, a pack that's replaced via `register()` (see above) or otherwise
dropped is collectible along with its cache entry; there's no manual
invalidation path. This matters because `themeData` is typically read on
every rebuild of the active pack (`ThemeEngineBuilder`'s `ListenableBuilder`),
so recomputing a `ColorScheme` and every `ThemeExtension` on each frame would
be a needless, easy-to-miss source of jank for models with nontrivial
`toThemeData()` bodies.

---

## JSON serialization and schema versioning

A `ThemeModel` is arbitrary developer-defined data, so the engine cannot
auto-derive a JSON mapping for it. Instead, `theme_pack_codec.dart` defines
`ThemePackCodec<T>` — an abstract `encodeModel`/`decodeModel` pair you
implement once per model type — and `ThemePack` (`theme_pack.dart`) uses it
to move packs to/from a JSON envelope:

```
{ "id": ..., "schemaVersion": codec.version, "meta": {...}, "model": codec.encodeModel(model) }
```

- **`toJson(codec)`** stamps `codec.version` as `schemaVersion` alongside the
  encoded `meta`/`model`.
- **`fromJson(json, codec)`** reads `schemaVersion` (defaulting to `1` if
  absent, for payloads written before this existed) and hands it to
  `codec.decodeModel(modelJson, schemaVersion)` — so a codec can branch on an
  older version and migrate forward, without the engine needing to know
  anything about what changed.
- Every failure path — a missing `id`, a non-object `meta`/`model`, or an
  exception thrown by the codec itself — is caught and rewrapped as a single
  `ThemePackDecodeException` carrying the `packId` (when known) and the
  original `cause`. Nothing from an untrusted payload reaches your model
  constructor as a raw, unhandled `TypeError`.
- **`decodeAll(items, codec)`** applies `fromJson` across a list and returns a
  `ThemePackBatch<T>` — the packs that decoded plus the
  `ThemePackDecodeException`s for the ones that didn't — so one malformed
  entry in a 50-theme remote catalog doesn't take down the other 49.

This deliberately mirrors `ThemeStore`'s shape: a small interface the engine
depends on the *contract* of, not a specific implementation, so JSON,
protobuf, or any other wire format can sit behind the same `ThemePack`
surface.

---

## Design trade-offs

- **Type-keyed lookup vs. a name/string key.** Keying the inherited scope by `T`
  gives compile-time-typed token access and free multi-domain support, at the
  cost that you can't have two engines of the *same* model type in one subtree
  distinguished only by name. In practice one engine per model type is the
  intended shape.
- **`ChangeNotifier` core vs. a specific state library.** Choosing the lowest
  common denominator keeps the package dependency-light and usable from Riverpod,
  Bloc, Provider, or raw widgets — but you supply the adapter if your app wants
  the engine surfaced through that library's idioms.
- **Triggers not persisted.** Deriving non-explicit themes from live state each
  launch keeps behavior correct when the world changes (OS flips to dark, a
  season ends) at the cost that only explicit picks survive a restart — which is
  the behavior users expect.
- **Model carries `toThemeData()` vs. storing raw `ThemeData`.** The indirection
  is what allows arbitrary custom tokens; the price is implementing one method
  per model.
- **Explicit `ThemePackCodec<T>` vs. `json_serializable`/reflection.** A model
  can hold anything (gradients, non-JSON-safe types), so there's no generic
  way to derive JSON for it. Requiring one small codec class per model type
  keeps the engine free of a `build_runner`/reflection dependency at the cost
  of writing `encodeModel`/`decodeModel` by hand.
