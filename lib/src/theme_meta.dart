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

  /// Encodes this metadata to a JSON-safe map.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        if (description != null) 'description': description,
        if (author != null) 'author': author,
        if (tags.isNotEmpty) 'tags': tags,
      };

  /// Decodes metadata previously produced by [toJson].
  ///
  /// Throws a [FormatException] if `name` is missing or not a string —
  /// callers loading remote/untrusted catalogs should let
  /// [ThemePack.fromJson] wrap this into a [ThemePackDecodeException]
  /// rather than let a raw type error escape.
  factory ThemeMeta.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    if (name is! String || name.isEmpty) {
      throw const FormatException('ThemeMeta.name must be a non-empty string');
    }
    final tagsJson = json['tags'];
    return ThemeMeta(
      name: name,
      description: json['description'] as String?,
      author: json['author'] as String?,
      tags: tagsJson == null
          ? const <String>[]
          : List<String>.from(tagsJson as List),
    );
  }

  @override
  String toString() => 'ThemeMeta($name)';
}
