import 'package:flutter/material.dart';

import 'theme_engine.dart';
import 'theme_model.dart';
import 'theme_pack.dart';
import 'theme_trigger.dart';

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
class ThemeEngineBuilder<T extends ThemeModel> extends StatefulWidget {
  const ThemeEngineBuilder({
    super.key,
    required this.engine,
    required this.builder,
  });

  final ThemeEngine<T> engine;
  final Widget Function(BuildContext context, ThemePack<T> pack) builder;

  @override
  State<ThemeEngineBuilder<T>> createState() => _ThemeEngineBuilderState<T>();
}

class _ThemeEngineBuilderState<T extends ThemeModel>
    extends State<ThemeEngineBuilder<T>> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // This is what makes triggers do anything at all.
    //
    // Registering a trigger used to have no effect: nothing built a
    // ThemeContext and nothing called evaluate, so PlatformBrightnessTrigger
    // and friends were inert and clearing the selection fell through to the
    // fallback pack rather than to the system appearance.
    //
    // didChangeDependencies is the right hook because it fires when the
    // MediaQuery this reads changes — switching the OS to dark, turning on
    // increase contrast — so the theme follows those without a listener of
    // its own.
    _evaluate();
  }

  void _evaluate() {
    if (!widget.engine.hasThemes) return;
    final ctx = ThemeContext.fromContext(
      context,
      userSelection: widget.engine.userSelection,
    );
    // Deferred to after the frame: evaluate applies a pack and notifies, and
    // notifying listeners during build is what triggers "setState called
    // during build". persist stays false — a theme derived from the platform
    // is not a choice the user made, and writing it would make the next
    // launch ignore the platform.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.engine.evaluate(ctx);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ThemeEngineScope<T>(
      engine: widget.engine,
      child: ListenableBuilder(
        listenable: widget.engine,
        builder: (context, _) {
          if (!widget.engine.hasThemes) {
            return const SizedBox.shrink();
          }
          return builder(context, widget.engine.current);
        },
      ),
    );
  }

  Widget Function(BuildContext, ThemePack<T>) get builder => widget.builder;
}
