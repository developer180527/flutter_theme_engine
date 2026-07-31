import 'package:flutter/foundation.dart';

import 'theme_pack.dart';
import 'theme_model.dart';
import 'theme_store.dart';
import 'theme_trigger.dart';

/// The business-logic core: holds the registered [ThemePack]s, decides which
/// one is active (explicitly or via [ThemeTrigger]s), persists the choice,
/// and notifies listeners so the UI can rebuild.
///
/// It is a [ChangeNotifier], so it plugs into `InheritedNotifier`,
/// `AnimatedBuilder`, `ListenableBuilder`, or any state-management library
/// via a thin adapter — no dependency is forced on you.
///
/// ```dart
/// final engine = ThemeEngine<MyTheme>(store: SharedPreferencesThemeStore())
///   ..register(myThemePacks)
///   ..addTrigger(const UserSelectionTrigger())
///   ..addTrigger(const PlatformBrightnessTrigger(
///       lightId: 'daylight', darkId: 'midnight'));
///
/// await engine.restore(); // recover the last explicit choice
/// ```
class ThemeEngine<T extends ThemeModel> extends ChangeNotifier {
  ThemeEngine({ThemeStore? store}) : _store = store ?? InMemoryThemeStore();

  final ThemeStore _store;
  final Map<String, ThemePack<T>> _packs = <String, ThemePack<T>>{};
  final List<ThemeTrigger> _triggers = <ThemeTrigger>[];

  String? _currentId;
  String? _fallbackId;

  /// The last *explicit* choice, as opposed to whatever a trigger last
  /// applied.
  ///
  /// Tracked separately because triggers write [_currentId] with
  /// `persist: false`, so after one evaluation [_currentId] no longer says
  /// whether the user picked anything. [UserSelectionTrigger] reads this via
  /// [ThemeContext.userSelection]; without it that trigger can never fire and
  /// an explicit choice loses to the automatic ones on the next evaluation.
  String? _userSelection;

  /// The last environment [evaluate] was given.
  ///
  /// Kept so a change originating *here* rather than in the widget tree —
  /// [reset] being the one that matters — can re-run the triggers without a
  /// BuildContext to read a fresh one from.
  ThemeContext? _lastContext;

  /// The explicit selection, or null if the theme is following its triggers.
  String? get userSelection => _userSelection;

  /// All registered packs in registration order.
  List<ThemePack<T>> get packs => _packs.values.toList(growable: false);

  /// The set of registered pack ids.
  Set<String> get ids => _packs.keys.toSet();

  /// The currently active pack. Throws [StateError] if no packs are
  /// registered — register at least one before reading this.
  ThemePack<T> get current {
    final id = _currentId ?? _fallbackId;
    final pack = id == null ? null : _packs[id];
    if (pack == null) {
      throw StateError(
        'ThemeEngine has no active theme. Register at least one pack '
        'before reading `current`.',
      );
    }
    return pack;
  }

  /// The id of the active pack, or `null` if nothing is registered yet.
  String? get currentId => _currentId ?? _fallbackId;

  /// Whether any packs have been registered.
  bool get hasThemes => _packs.isNotEmpty;

  /// Registers packs. The first pack ever registered becomes the fallback
  /// (used when triggers abstain and no explicit selection exists).
  /// Re-registering an existing id replaces it.
  void register(List<ThemePack<T>> packs) {
    for (final pack in packs) {
      _packs[pack.id] = pack;
    }
    if (_fallbackId == null && packs.isNotEmpty) {
      _fallbackId = packs.first.id;
    }
    notifyListeners();
  }

  /// Sets the fallback pack used when triggers abstain and there is no
  /// explicit user selection.
  void setFallback(String id) {
    _requireRegistered(id);
    _fallbackId = id;
    notifyListeners();
  }

  /// Adds a trigger. Triggers are kept sorted by descending priority.
  void addTrigger(ThemeTrigger trigger) {
    _triggers
      ..add(trigger)
      ..sort((a, b) => b.priority.compareTo(a.priority));
  }

  /// Removes all triggers.
  void clearTriggers() => _triggers.clear();

  /// Applies the pack with [id] — the "one-click" entry point.
  ///
  /// When [persist] is true (the default) the choice is written to the
  /// [ThemeStore] so it survives restarts and wins on the next
  /// [UserSelectionTrigger] evaluation.
  Future<void> apply(String id, {bool persist = true}) async {
    _requireRegistered(id);
    if (persist) _userSelection = id;
    if (_currentId == id) {
      if (persist) await _store.write(id);
      return;
    }
    _currentId = id;
    if (persist) await _store.write(id);
    notifyListeners();
  }

  /// Evaluates all triggers against [ctx] and applies the winning pack.
  ///
  /// The first trigger (by priority) that returns a registered id wins;
  /// if all abstain, the fallback is kept. A trigger-driven change is *not*
  /// persisted by default — it is derived from state, not an explicit user
  /// choice. Returns the id that ended up active, or `null` if none.
  Future<String?> evaluate(ThemeContext ctx, {bool persist = false}) async {
    _lastContext = ctx;
    final available = ids;
    for (final trigger in _triggers) {
      final resolved = trigger.resolve(ctx, available);
      if (resolved != null) {
        await apply(resolved, persist: persist);
        return resolved;
      }
    }
    // No trigger had an opinion; keep the fallback active.
    if (_currentId == null && _fallbackId != null) {
      notifyListeners();
    }
    return currentId;
  }

  /// Restores the last explicitly-persisted selection, if it still maps to
  /// a registered pack. Call once after registering packs.
  Future<void> restore() async {
    final saved = await _store.read();
    if (saved != null && _packs.containsKey(saved)) {
      _currentId = saved;
      _userSelection = saved;
      notifyListeners();
    }
  }

  /// Clears the persisted selection and hands the theme back to the triggers.
  ///
  /// Only clears; it does not pick a replacement. The next [evaluate] decides
  /// what to show now that [UserSelectionTrigger] has nothing to return, which
  /// is what makes "follow the system appearance" mean the system rather than
  /// the fallback pack.
  Future<void> reset() async {
    await _store.clear();
    _currentId = null;
    _userSelection = null;

    // Re-run the triggers immediately rather than waiting for the tree to
    // change. Nothing in the widget tree moved when the user cleared their
    // choice, so without this the app sits on the fallback pack until the
    // next MediaQuery change — which is precisely "follow the system
    // appearance" showing the wrong appearance.
    final previous = _lastContext;
    if (previous != null) {
      await evaluate(
        ThemeContext(
          now: DateTime.now(),
          platformBrightness: previous.platformBrightness,
          flags: previous.flags,
          highContrast: previous.highContrast,
          boldText: previous.boldText,
          reduceMotion: previous.reduceMotion,
        ),
      );
      return;
    }
    notifyListeners();
  }

  ThemePack<T>? packById(String id) => _packs[id];

  void _requireRegistered(String id) {
    if (!_packs.containsKey(id)) {
      throw ArgumentError.value(
        id,
        'id',
        'No theme pack registered with this id. Known ids: ${ids.join(', ')}',
      );
    }
  }
}
