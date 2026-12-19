import 'package:flutter/foundation.dart';

/// One message's actions in the three sections the long-press sheet and the
/// pointer menu draw (spec/message-menu-layout-vectors.json).
@immutable
class FlareMessageMenuLayout {
  const FlareMessageMenuLayout({
    required this.quick,
    required this.list,
    required this.danger,
  });

  /// The icon row: at most four ids.
  final List<String> quick;

  /// Neutral rows.
  final List<String> list;

  /// The red section at the bottom.
  final List<String> danger;
}

const _quickPriority = [
  'resend',
  'reply',
  'forward',
  'save',
  'cancelSave',
  'locate',
  'copy',
  'copyImage',
  'multiSelect', //
  'pin', 'unpin',
];
const _listOrder = [
  'edit',
  'save',
  'cancelSave',
  'locate',
  'copy',
  'copyImage',
  'multiSelect',
  'preview',
  'mark',
  'pin', //
  'pinSelf', 'unpin', 'scan', 'report',
];
const _dangerIds = ['recall', 'deleteSelf', 'deleteForMembers'];

/// Lays out the legal action ids [actions] (any order): the first four of the
/// quick priority, the danger ids at the bottom, every other id in list order
/// and then unknown host or plugin ids in their input order. Nothing is added.
FlareMessageMenuLayout layoutMessageMenu(List<String> actions) {
  final present = actions.toSet();
  final danger = [
    for (final id in _dangerIds)
      if (present.contains(id)) id,
  ];
  final quick = [
    for (final id in _quickPriority)
      if (present.contains(id)) id,
  ].take(4).toList();
  final placed = {...quick, ...danger};
  final list = [
    for (final id in _listOrder)
      if (present.contains(id) && !placed.contains(id)) id,
    // A set keeps the input order and lists a repeated id once.
    for (final id in present)
      if (!placed.contains(id) &&
          !_listOrder.contains(id) &&
          !_quickPriority.contains(id))
        id,
  ];
  return FlareMessageMenuLayout(quick: quick, list: list, danger: danger);
}
