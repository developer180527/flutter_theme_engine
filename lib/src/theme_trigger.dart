import 'package:flutter/material.dart';

/// A snapshot of the world that triggers evaluate against.
///
/// Build one from a [BuildContext] (see [ThemeContext.fromContext]) or by
/// hand in tests. Extend it via [flags] to carry app-specific signals such
/// as remote-config values, A/B buckets, or the current screen.
class ThemeContext {
  const ThemeContext({
    required this.now,
    required this.platformBrightness,
    this.userSelection,
    this.flags = const <String, Object?>{},
    this.highContrast = false,
    this.boldText = false,
    this.reduceMotion = false,
  });

  /// Build a context from the widget tree. Reads platform brightness and
  /// accessibility signals (high contrast, bold text, reduced motion) from
  /// [MediaQuery], and stamps the current time.
  factory ThemeContext.fromContext(
    BuildContext context, {
    String? userSelection,
    Map<String, Object?> flags = const <String, Object?>{},
  }) {
    return ThemeContext(
      now: DateTime.now(),
      platformBrightness: MediaQuery.platformBrightnessOf(context),
      userSelection: userSelection,
      flags: flags,
      highContrast: MediaQuery.highContrastOf(context),
      boldText: MediaQuery.boldTextOf(context),
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
  }

  /// Current time, used by time-based triggers.
  final DateTime now;

  /// The OS-level light/dark preference.
  final Brightness platformBrightness;

  /// An explicit user choice, if any. Usually resolved by
  /// [UserSelectionTrigger] at the highest priority.
  final String? userSelection;

  /// Arbitrary app-specific signals for custom triggers.
  final Map<String, Object?> flags;

  /// The OS-level "increase contrast" accessibility setting. Read by
  /// [HighContrastTrigger]; also handy on its own for non-theme-switching
  /// contrast adjustments.
  final bool highContrast;

  /// The OS-level "bold text" accessibility setting. Not resolved into a
  /// pack switch by any built-in trigger (bold text is usually a font-weight
  /// concern within a single theme, not a reason to switch themes) — exposed
  /// for custom triggers/widgets that want to key off it.
  final bool boldText;

  /// The OS-level "reduce motion" / "disable animations" accessibility
  /// setting. Not resolved by any trigger — feed it into
  /// `MaterialApp.themeAnimationDuration` (e.g. `Duration.zero` when true) so
  /// the theme crossfade honors it; see GUIDE.md.
  final bool reduceMotion;

  ThemeContext copyWith({
    DateTime? now,
    Brightness? platformBrightness,
    String? userSelection,
    Map<String, Object?>? flags,
    bool? highContrast,
    bool? boldText,
    bool? reduceMotion,
  }) {
    return ThemeContext(
      now: now ?? this.now,
      platformBrightness: platformBrightness ?? this.platformBrightness,
      userSelection: userSelection ?? this.userSelection,
      flags: flags ?? this.flags,
      highContrast: highContrast ?? this.highContrast,
      boldText: boldText ?? this.boldText,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }
}

/// Decides which pack should be active given a [ThemeContext].
///
/// Triggers are evaluated by the engine in descending [priority]; the
/// first one that returns a non-null id matching a *registered* pack wins.
/// Returning `null` means "I have no opinion — ask the next trigger".
abstract class ThemeTrigger {
  const ThemeTrigger();

  /// Higher priority triggers are consulted first. An explicit user choice
  /// should generally outrank automatic rules.
  int get priority;

  /// Returns the id of the pack to activate, or `null` to abstain.
  /// [availableIds] is the set of currently registered pack ids, so a
  /// trigger can gracefully abstain when its target isn't installed.
  String? resolve(ThemeContext ctx, Set<String> availableIds);
}

/// Honors an explicit user selection above everything else.
class UserSelectionTrigger extends ThemeTrigger {
  const UserSelectionTrigger({this.priority = 1000});

  @override
  final int priority;

  @override
  String? resolve(ThemeContext ctx, Set<String> availableIds) {
    final id = ctx.userSelection;
    if (id != null && availableIds.contains(id)) return id;
    return null;
  }
}

/// Switches between a day pack and a night pack based on wall-clock time.
///
/// [dayStartHour] is inclusive, [nightStartHour] is exclusive; both are in
/// 24-hour local time. Handles the wrap-around across midnight.
class TimeOfDayTrigger extends ThemeTrigger {
  const TimeOfDayTrigger({
    required this.dayId,
    required this.nightId,
    this.dayStartHour = 6,
    this.nightStartHour = 18,
    this.priority = 100,
  });

  final String dayId;
  final String nightId;
  final int dayStartHour;
  final int nightStartHour;

  @override
  final int priority;

  @override
  String? resolve(ThemeContext ctx, Set<String> availableIds) {
    final hour = ctx.now.hour;
    final bool isDay = dayStartHour <= nightStartHour
        ? (hour >= dayStartHour && hour < nightStartHour)
        : (hour >= dayStartHour || hour < nightStartHour);
    final id = isDay ? dayId : nightId;
    return availableIds.contains(id) ? id : null;
  }
}

/// Follows the OS light/dark preference.
class PlatformBrightnessTrigger extends ThemeTrigger {
  const PlatformBrightnessTrigger({
    required this.lightId,
    required this.darkId,
    this.priority = 50,
  });

  final String lightId;
  final String darkId;

  @override
  final int priority;

  @override
  String? resolve(ThemeContext ctx, Set<String> availableIds) {
    final id =
        ctx.platformBrightness == Brightness.dark ? darkId : lightId;
    return availableIds.contains(id) ? id : null;
  }
}

/// Switches to a high-contrast pack when the OS "increase contrast"
/// accessibility setting is on, picking [lightId] or [darkId] to match the
/// current platform brightness. Abstains entirely when
/// [ThemeContext.highContrast] is `false`, falling through to whatever
/// trigger handles brightness normally (e.g. [PlatformBrightnessTrigger]).
///
/// Defaults to a priority between [TimeOfDayTrigger] and
/// [PlatformBrightnessTrigger]: an accessibility need should override a
/// plain light/dark pick, but not an explicit user choice or a
/// flag-driven campaign.
class HighContrastTrigger extends ThemeTrigger {
  const HighContrastTrigger({
    required this.lightId,
    required this.darkId,
    this.priority = 75,
  });

  final String lightId;
  final String darkId;

  @override
  final int priority;

  @override
  String? resolve(ThemeContext ctx, Set<String> availableIds) {
    if (!ctx.highContrast) return null;
    final id = ctx.platformBrightness == Brightness.dark ? darkId : lightId;
    return availableIds.contains(id) ? id : null;
  }
}

/// Maps the value of a [ThemeContext.flags] entry to a pack id. Useful for
/// remote-config / feature-flag / seasonal-event driven theming.
class FlagTrigger extends ThemeTrigger {
  const FlagTrigger({
    required this.flagKey,
    required this.mapping,
    this.priority = 200,
  });

  /// The key to read from [ThemeContext.flags].
  final String flagKey;

  /// Maps a stringified flag value to a pack id.
  final Map<String, String> mapping;

  @override
  final int priority;

  @override
  String? resolve(ThemeContext ctx, Set<String> availableIds) {
    final value = ctx.flags[flagKey];
    if (value == null) return null;
    final id = mapping[value.toString()];
    return (id != null && availableIds.contains(id)) ? id : null;
  }
}
