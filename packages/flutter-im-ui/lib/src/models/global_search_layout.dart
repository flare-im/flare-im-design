import 'package:flutter/foundation.dart' show immutable;

/// A section of the global search page (spec/global-search-layout-vectors.json).
enum FlareSearchSectionKind {
  recentConversations,
  friends,
  groups,
  messages,
  services,
}

@immutable
class FlareSearchSection {
  const FlareSearchSection(this.kind, this.ids);

  final FlareSearchSectionKind kind;
  final List<String> ids;
}

@immutable
class FlareGlobalSearchLayout {
  const FlareGlobalSearchLayout({
    required this.sections,
    required this.quickAccess,
    required this.lookup,
    required this.localEmpty,
  });

  final List<FlareSearchSection> sections;

  /// Show the quick access rows (添加好友, 服务中心) after the sections.
  final bool quickAccess;

  /// Show the 查找用户或群号 row; the remote search starts only when tapped.
  final bool lookup;

  /// A non-empty query with no local hit: say only this device was searched.
  final bool localEmpty;
}

const _resultOrder = [
  FlareSearchSectionKind.friends,
  FlareSearchSectionKind.groups,
  FlareSearchSectionKind.messages,
  FlareSearchSectionKind.services,
];

/// The page for [query]: when it is blank the first six of
/// [recentConversations] and the quick access rows, else the non-empty local
/// result kinds of [results] in fixed order and the lookup row.
FlareGlobalSearchLayout layoutGlobalSearch(
  String query,
  Map<FlareSearchSectionKind, List<String>> results,
  List<String> recentConversations,
) {
  if (query.trim().isEmpty) {
    return FlareGlobalSearchLayout(
      sections: [
        if (recentConversations.isNotEmpty)
          FlareSearchSection(
            FlareSearchSectionKind.recentConversations,
            recentConversations.take(6).toList(growable: false),
          ),
      ],
      quickAccess: true,
      lookup: false,
      localEmpty: false,
    );
  }
  final sections = [
    for (final kind in _resultOrder)
      if (results[kind]?.isNotEmpty ?? false)
        FlareSearchSection(kind, results[kind]!),
  ];
  return FlareGlobalSearchLayout(
    sections: sections,
    quickAccess: false,
    lookup: true,
    localEmpty: sections.isEmpty,
  );
}
