## Unreleased

- `ThemePack.themeData` is now memoized per pack instance (via `Expando`), so
  repeated reads on rebuild no longer re-run `ThemeModel.toThemeData()`.
- `ThemePackCodec<T>` for JSON (de)serialization of theme packs, with
  `schemaVersion`-aware migration: `ThemePack.toJson`, `ThemePack.fromJson`,
  and `ThemePack.decodeAll` (batch decode that tolerates bad entries).
- `ThemeMeta.toJson` / `ThemeMeta.fromJson`.
- `ThemePackDecodeException` for malformed/tampered pack payloads.
- Example: `AuroraThemeCodec` demonstrating a real `ThemePackCodec`
  implementation with a round-trip test.
- `ThemeContext` gains `highContrast`, `boldText`, and `reduceMotion`,
  populated from `MediaQuery` by `ThemeContext.fromContext`.
- `HighContrastTrigger` — switches to a light/dark high-contrast pack when the
  OS "increase contrast" setting is on; abstains otherwise.

## 0.1.0

Initial release.

- `ThemeModel` base class for developer-defined theme models with custom tokens.
- `ThemePack` distributable theme units with metadata and cheap `copyWith` diffs.
- `ThemeEngine` core: registration, one-click `apply`, trigger-based `evaluate`,
  persistence via pluggable `ThemeStore`, and `restore` / `reset`.
- Built-in triggers: `UserSelectionTrigger`, `TimeOfDayTrigger`,
  `PlatformBrightnessTrigger`, `FlagTrigger`.
- `ThemeEngineScope` / `ThemeEngineBuilder` for wiring into the widget tree.
- `SharedPreferencesThemeStore` and `InMemoryThemeStore`.
- Example app demonstrating multiple packs, a picker, and trigger evaluation.
