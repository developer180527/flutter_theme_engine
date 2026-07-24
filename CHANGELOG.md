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
