import 'package:shared_preferences/shared_preferences.dart';

/// Pluggable persistence for the currently-selected theme id.
///
/// The engine calls [write] whenever the user explicitly picks a theme and
/// [read] on [ThemeEngine.restore] to recover it on next launch.
abstract class ThemeStore {
  Future<String?> read();
  Future<void> write(String id);
  Future<void> clear();
}

/// Non-persistent store. The default when none is supplied; handy in tests.
class InMemoryThemeStore implements ThemeStore {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String id) async => _value = id;

  @override
  Future<void> clear() async => _value = null;
}

/// Persists the selection with `shared_preferences`.
class SharedPreferencesThemeStore implements ThemeStore {
  SharedPreferencesThemeStore({this.key = 'flutter_theme_engine.selected_id'});

  final String key;

  @override
  Future<String?> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, id);
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}
