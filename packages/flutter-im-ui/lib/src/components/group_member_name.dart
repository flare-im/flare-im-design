import 'package:flutter/material.dart';

import '../models/group_management.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_tag.dart';

/// Keep join order within each rank. Search results bypass this partition.
List<T> pinGroupMembers<T>(
  Iterable<T> members,
  FlareGroupMemberRole? Function(T) roleOf,
) {
  final owners = <T>[];
  final admins = <T>[];
  final others = <T>[];
  for (final member in members) {
    switch (roleOf(member)) {
      case FlareGroupMemberRole.owner:
        owners.add(member);
      case FlareGroupMemberRole.admin:
        admins.add(member);
      case FlareGroupMemberRole.member || null:
        others.add(member);
    }
  }
  return [...owners, ...admins, ...others];
}

String? _roleLabel(FlareStrings strings, FlareGroupMemberRole? role) =>
    switch (role) {
      FlareGroupMemberRole.owner => strings.groupOwner,
      FlareGroupMemberRole.admin => strings.groupAdmin,
      FlareGroupMemberRole.member || null => null,
    };

String groupMemberLabel(
  FlareStrings strings,
  String name,
  FlareGroupMemberRole? role,
) {
  final label = _roleLabel(strings, role);
  return label == null ? name : strings.groupMemberNameRole(name, label);
}

/// Give the full tag its intrinsic width first, then ellipsize only the name.
Widget groupMemberName(
  BuildContext context,
  String name,
  FlareGroupMemberRole? role, {
  required TextStyle style,
  String? roleLabel,
  TextAlign? textAlign,
  bool wrapName = false,
}) {
  final strings = FlareStrings.of(context);
  final label = roleLabel ?? _roleLabel(strings, role);
  final wrap = wrapName && label == null;
  final text = Text(
    name,
    style: style,
    textAlign: textAlign,
    maxLines: wrap ? null : 1,
    overflow: wrap ? null : TextOverflow.ellipsis,
  );
  if (label == null) return text;
  return Semantics(
    label: strings.groupMemberNameRole(name, label),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: text),
        const SizedBox(width: FlareSizes.spacing2xs),
        FlareTag(
          label: label,
          tone: role == FlareGroupMemberRole.owner
              ? FlareTagTone.brand
              : FlareTagTone.neutral,
        ),
      ],
    ),
  );
}
