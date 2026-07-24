import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_theme_engine/flutter_theme_engine.dart';

/// A minimal model for testing.
class _TestTheme extends ThemeModel {
  const _TestTheme(this.seed, this._brightness);

  final Color seed;
  final Brightness _brightness;

  @override
  Brightness get brightness => _brightness;

  @override
  ThemeData toThemeData() => ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: _brightness,
        ),
      );
}

ThemePack<_TestTheme> _pack(String id, Brightness b) => ThemePack<_TestTheme>(
      id: id,
      meta: ThemeMeta(name: id),
      model: _TestTheme(const Color(0xFF3366FF), b),
    );

void main() {
  group('ThemeEngine registration & apply', () {
    test('first registered pack becomes fallback and current', () {
      final engine = ThemeEngine<_TestTheme>()
        ..register([_pack('a', Brightness.light), _pack('b', Brightness.dark)]);

      expect(engine.hasThemes, isTrue);
      expect(engine.currentId, 'a');
      expect(engine.current.id, 'a');
      expect(engine.ids, {'a', 'b'});
    });

    test('apply switches the active pack and notifies once', () async {
      final engine = ThemeEngine<_TestTheme>()
        ..register([_pack('a', Brightness.light), _pack('b', Brightness.dark)]);

      var notifications = 0;
      engine.addListener(() => notifications++);

      await engine.apply('b');
      expect(engine.currentId, 'b');
      expect(notifications, 1);

      // Applying the same id again does not notify.
      await engine.apply('b');
      expect(notifications, 1);
    });

    test('apply with an unknown id throws', () {
      final engine = ThemeEngine<_TestTheme>()
        ..register([_pack('a', Brightness.light)]);
      expect(() => engine.apply('nope'), throwsArgumentError);
    });

    test('current throws when nothing registered', () {
      final engine = ThemeEngine<_TestTheme>();
      expect(() => engine.current, throwsStateError);
      expect(engine.currentId, isNull);
    });
  });

  group('Persistence', () {
    test('apply persists and restore recovers the choice', () async {
      final store = InMemoryThemeStore();
      final engine1 = ThemeEngine<_TestTheme>(store: store)
        ..register([_pack('a', Brightness.light), _pack('b', Brightness.dark)]);
      await engine1.apply('b');

      // A fresh engine sharing the store recovers the selection.
      final engine2 = ThemeEngine<_TestTheme>(store: store)
        ..register([_pack('a', Brightness.light), _pack('b', Brightness.dark)]);
      expect(engine2.currentId, 'a'); // before restore -> fallback
      await engine2.restore();
      expect(engine2.currentId, 'b');
    });

    test('reset clears persisted selection and reverts to fallback', () async {
      final store = InMemoryThemeStore();
      final engine = ThemeEngine<_TestTheme>(store: store)
        ..register([_pack('a', Brightness.light), _pack('b', Brightness.dark)]);
      await engine.apply('b');
      await engine.reset();
      expect(engine.currentId, 'a');
      expect(await store.read(), isNull);
    });

    test('apply with persist:false does not write to the store', () async {
      final store = InMemoryThemeStore();
      final engine = ThemeEngine<_TestTheme>(store: store)
        ..register([_pack('a', Brightness.light), _pack('b', Brightness.dark)]);
      await engine.apply('b', persist: false);
      expect(await store.read(), isNull);
      expect(engine.currentId, 'b');
    });
  });

  group('Trigger resolution', () {
    ThemeContext ctx({
      Brightness platform = Brightness.light,
      String? user,
      DateTime? now,
      Map<String, Object?> flags = const {},
    }) =>
        ThemeContext(
          now: now ?? DateTime(2026, 7, 24, 12),
          platformBrightness: platform,
          userSelection: user,
          flags: flags,
        );

    test('user selection outranks automatic triggers', () async {
      final engine = ThemeEngine<_TestTheme>()
        ..register([_pack('light', Brightness.light), _pack('dark', Brightness.dark)])
        ..addTrigger(const UserSelectionTrigger())
        ..addTrigger(const PlatformBrightnessTrigger(
          lightId: 'light',
          darkId: 'dark',
        ));

      final resolved = await engine.evaluate(
        ctx(platform: Brightness.dark, user: 'light'),
      );
      expect(resolved, 'light');
    });

    test('platform brightness trigger applies when no user choice', () async {
      final engine = ThemeEngine<_TestTheme>()
        ..register([_pack('light', Brightness.light), _pack('dark', Brightness.dark)])
        ..addTrigger(const UserSelectionTrigger())
        ..addTrigger(const PlatformBrightnessTrigger(
          lightId: 'light',
          darkId: 'dark',
        ));

      expect(await engine.evaluate(ctx(platform: Brightness.dark)), 'dark');
      expect(await engine.evaluate(ctx(platform: Brightness.light)), 'light');
    });

    test('time-of-day trigger picks day vs night', () async {
      const trigger = TimeOfDayTrigger(
        dayId: 'day',
        nightId: 'night',
        dayStartHour: 6,
        nightStartHour: 18,
      );
      final available = {'day', 'night'};
      expect(
        trigger.resolve(ctx(now: DateTime(2026, 7, 24, 10)), available),
        'day',
      );
      expect(
        trigger.resolve(ctx(now: DateTime(2026, 7, 24, 22)), available),
        'night',
      );
      expect(
        trigger.resolve(ctx(now: DateTime(2026, 7, 24, 3)), available),
        'night',
      );
    });

    test('flag trigger maps a flag value to a pack id', () async {
      const trigger = FlagTrigger(
        flagKey: 'campaign',
        mapping: {'holiday': 'dark'},
      );
      final available = {'light', 'dark'};
      expect(
        trigger.resolve(ctx(flags: {'campaign': 'holiday'}), available),
        'dark',
      );
      expect(trigger.resolve(ctx(flags: {'campaign': 'none'}), available), isNull);
      expect(trigger.resolve(ctx(), available), isNull);
    });

    test('triggers abstaining keeps the fallback active', () async {
      final engine = ThemeEngine<_TestTheme>()
        ..register([_pack('a', Brightness.light)])
        ..addTrigger(const PlatformBrightnessTrigger(
          lightId: 'missing_light',
          darkId: 'missing_dark',
        ));
      final resolved = await engine.evaluate(ctx());
      expect(resolved, 'a');
    });

    test('higher-priority trigger wins', () async {
      final engine = ThemeEngine<_TestTheme>()
        ..register([_pack('light', Brightness.light), _pack('dark', Brightness.dark)])
        ..addTrigger(const PlatformBrightnessTrigger(
          lightId: 'light',
          darkId: 'dark',
          priority: 50,
        ))
        ..addTrigger(const FlagTrigger(
          flagKey: 'force',
          mapping: {'yes': 'dark'},
          priority: 500,
        ));

      // Platform says light, but the higher-priority flag forces dark.
      final resolved = await engine.evaluate(
        ctx(platform: Brightness.light, flags: {'force': 'yes'}),
      );
      expect(resolved, 'dark');
    });
  });

  group('ThemePack', () {
    test('copyWith produces cheap diffs', () {
      final base = _pack('base', Brightness.light);
      final variant = base.copyWith(id: 'variant');
      expect(variant.id, 'variant');
      expect(variant.model, same(base.model));
      expect(base.id, 'base');
    });
  });
}
