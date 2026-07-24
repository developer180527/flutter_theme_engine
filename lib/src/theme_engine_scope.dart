import 'package:flutter/material.dart';

import 'theme_engine.dart';
import 'theme_model.dart';
import 'theme_pack.dart';

/// Exposes a [ThemeEngine] to the widget subtree and rebuilds dependents
/// whenever the active theme changes.
///
/// Access it anywhere below with `ThemeEngineScope.of<MyTheme>(context)`.
class ThemeEngineScope<T extends ThemeModel>
    extends InheritedNotifier<ThemeEngine<T>> {
  const ThemeEngineScope({
    super.key,
    required ThemeEngine<T> engine,
    required super.child,
  }) : super(notifier: engine);

  /// Looks up the nearest engine of model type [T]. Establishes a
  /// dependency, so the caller rebuilds on theme changes.
  static ThemeEngine<T> of<T extends ThemeModel>(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ThemeEngineScope<T>>();
    assert(scope != null, 'No ThemeEngineScope<$T> found in the widget tree.');
    return scope!.notifier!;
  }

  /// Like [of] but returns `null` instead of asserting when absent.
  static ThemeEngine<T>? maybeOf<T extends ThemeModel>(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ThemeEngineScope<T>>()
        ?.notifier;
  }
}

/// Convenience wrapper that provides the engine to descendants *and* rebuilds
/// a [builder] with the active pack whenever the theme changes. Drop this at
/// the top of your app and feed `pack.themeData` into [MaterialApp].
///
/// ```dart
/// ThemeEngineBuilder<MyTheme>(
///   engine: engine,
///   builder: (context, pack) => MaterialApp(
///     theme: pack.themeData,          // MaterialApp crossfades for free
///     home: const HomeScreen(),
///   ),
/// );
/// ```
class ThemeEngineBuilder<T extends ThemeModel> extends StatelessWidget {
  const ThemeEngineBuilder({
    super.key,
    required this.engine,
    required this.builder,
  });

  final ThemeEngine<T> engine;
  final Widget Function(BuildContext context, ThemePack<T> pack) builder;

  @override
  Widget build(BuildContext context) {
    return ThemeEngineScope<T>(
      engine: engine,
      child: ListenableBuilder(
        listenable: engine,
        builder: (context, _) {
          if (!engine.hasThemes) {
            return const SizedBox.shrink();
          }
          return builder(context, engine.current);
        },
      ),
    );
  }
}
