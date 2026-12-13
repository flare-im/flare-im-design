/// The root a shell shows and the roots it keeps built, oldest first with the
/// shown root last (`spec/navigation-visit-vectors.json`, the same rule in the
/// four kits).
///
/// A visit whose root is no longer in [items] (moments after
/// `moments.enabled` turns off) is dropped. If it was [active], the most
/// recently visited root still in [items] takes over, else the first item.
/// When the returned `active` differs from [active] the shell asks the host
/// to navigate there. With no items every root counts as present.
({String active, List<String> visited}) resolveNavigationVisit(
  List<String> items,
  String active,
  List<String> visited,
) {
  bool present(String id) => items.isEmpty || items.contains(id);
  final kept = [
    for (final id in visited)
      if (id != active && present(id)) id,
  ];
  final shown = present(active)
      ? active
      : kept.isNotEmpty
      ? kept.last
      : items.first;
  return (
    active: shown,
    visited: [
      for (final id in kept)
        if (id != shown) id,
      shown,
    ],
  );
}
