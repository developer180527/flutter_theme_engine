/// A one-click theme engine for Flutter.
///
/// - Define your own theme model by extending [ThemeModel].
/// - Ship themes as distributable [ThemePack]s.
/// - Switch in one call with [ThemeEngine.apply], or let [ThemeTrigger]s
///   pick the right theme from app state (user choice, time of day,
///   platform brightness, feature flags…).
/// - Wire it into the tree with [ThemeEngineBuilder] / [ThemeEngineScope].
library flutter_theme_engine;

export 'src/theme_model.dart';
export 'src/theme_meta.dart';
export 'src/theme_pack.dart';
export 'src/theme_pack_codec.dart';
export 'src/theme_trigger.dart';
export 'src/theme_store.dart';
export 'src/theme_engine.dart';
export 'src/theme_engine_scope.dart';
