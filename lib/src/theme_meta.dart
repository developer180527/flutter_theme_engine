/// Human-facing metadata describing a theme pack.
///
/// Kept separate from the [ThemeModel] so packs can be listed, searched,
/// and rendered in a picker UI without instantiating theme data.
class ThemeMeta {
  const ThemeMeta({
    required this.name,
    this.description,
    this.author,
    this.tags = const <String>[],
  });

  /// Display name shown to end users, e.g. "Ocean Dark".
  final String name;

  /// Optional longer description for a theme gallery.
  final String? description;

  /// Optional author/attribution for shared or marketplace packs.
  final String? author;

  /// Free-form tags used for filtering ("seasonal", "high-contrast", …).
  final List<String> tags;

  @override
  String toString() => 'ThemeMeta($name)';
}
