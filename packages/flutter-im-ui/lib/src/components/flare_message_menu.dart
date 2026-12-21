import 'package:flutter/material.dart';

import '../models/image_copy.dart';
import '../models/message_data.dart';
import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import 'flare_action_menu.dart';
import 'flare_message_action_sheet.dart';

/// What [FlareMessageList] builds a message's menus from: the long-press
/// sheet and, on a pointer device, the secondary-click menu — one entry list
/// ([messageMenuEntries]) drawn in two places, so the host never assembles a
/// second list for the pointer menu. Spec: MessageList `menu`
/// (`FlareMessageMenuSource`).
///
/// - [availability] reads the host's snapshot of the core's action
///   availability for a message, synchronously; null while the host has none.
///   The host refreshes its snapshots asynchronously and rebuilds the list.
/// - [prefetch] is called with the ids ([FlareMessageData.id]) of rows coming
///   on screen, of a row whose menu was asked for without a snapshot, and of
///   the message an open pointer menu is showing when the host drops its
///   snapshot: the host reads their availability ahead of a menu. Asking again
///   for the open menu is the list's job; the host drops a snapshot that no
///   longer holds and answers prefetch, nothing more.
/// - [hiddenActions] is that of [FlareMessageActionSheet]; [extraActions]
///   gives the host's own entries for a message (the sheet's `actions`), so an
///   entry can depend on the message — "report" only on someone else's. Both
///   menus draw the same result.
/// - [perform] receives the chosen entry from either menu.
///
/// Without a snapshot the pointer menu shows one disabled entry,
/// messageMenuLoading, and prefetches the row, once each time it is left
/// without one (when it opens, or when the host drops the snapshot while it is
/// open); the long-press sheet opens once the host's snapshot arrives (the
/// host reads, then the sheet opens).
@immutable
class FlareMessageMenuSource {
  const FlareMessageMenuSource({
    required this.availability,
    this.readAvailability,
    this.onActionDenied,
    this.prefetch,
    this.hiddenActions = const {},
    this.extraActions,
    this.imageCopy,
    required this.perform,
  });

  final FlareMessageActionAvailability? Function(FlareMessageData message)
  availability;

  /// Re-reads the authoritative availability for [message] when the
  /// synchronous snapshot has expired by the time the user picks an entry.
  /// When omitted, a missing snapshot rejects the selection synchronously.
  final Future<FlareMessageActionAvailability?> Function(
    FlareMessageData message,
  )?
  readAvailability;

  /// Called when an authoritative check rejects or cannot confirm the picked
  /// [actionId], so the host can show a denial notice instead of dropping the
  /// selection silently. [available] is null when the authoritative read failed.
  final void Function(
    FlareMessageData message,
    String actionId,
    FlareMessageActionAvailability? available,
  )?
  onActionDenied;

  final void Function(List<String> messageIds)? prefetch;
  final Set<String> hiddenActions;
  final FlareImageCopySource? imageCopy;
  final List<FlareMessageMenuEntry> Function(FlareMessageData message)?
  extraActions;

  /// The host's entries for [message]; none without [extraActions].
  List<FlareMessageMenuEntry> extraActionsFor(FlareMessageData message) =>
      extraActions?.call(message) ?? const [];
  final void Function(FlareMessageData message, String actionId) perform;

  /// The id of the pointer menu's placeholder entry while the snapshot is
  /// being read; it is disabled and never reaches [perform].
  static const String loadingEntryId = 'flare.messageMenu.loading';

  /// The id of the pointer menu's reactions row: the list opens the reaction
  /// picker in place of the menu; it never reaches [perform].
  static const String reactionsEntryId = 'flare.messageMenu.reactions';

  /// Whether a message's menu is mainly a pointer menu here (a fine pointer:
  /// desktop and web): the secondary click opens it where it landed.
  static bool pointerIdiom(BuildContext context) =>
      flareCapabilitiesOf(context).contextMenu;

  /// The entries [message]'s menus offer, or null while the host has no
  /// snapshot for it. [saved] (its media is saved on this device) offers
  /// locate in place of save, named for a phone when [compact]; ids in
  /// [hidden] are left out besides [hiddenActions].
  List<FlareMessageMenuEntry>? entriesFor(
    FlareMessageData message,
    FlareStrings strings, {
    bool saved = false,
    bool compact = false,
    Set<String> hidden = const {},
  }) {
    final snapshot = availability(message);
    if (snapshot == null) return null;
    return messageMenuEntries(
      snapshot,
      strings,
      hidden: {...hiddenActions, ...hidden},
      extra: extraActionsFor(message),
      content: message.content,
      saved: saved,
      compact: compact,
    );
  }
}

/// The pointer menu's items for [entries] (from [FlareMessageMenuSource.entriesFor]):
/// the long-press sheet's three sections in order ([flareMessageMenuSections]),
/// a separator between them, the danger one red. With [reactions] the first
/// section ends with the reactions row ([FlareMessageMenuSource.reactionsEntryId],
/// a chevron: it opens the reaction picker). Null [entries] (no snapshot yet)
/// give the one disabled messageMenuLoading item.
List<FlareActionItem> flareMessagePointerMenuItems(
  List<FlareMessageMenuEntry>? entries,
  FlareStrings strings, {
  bool reactions = false,
}) {
  if (entries == null) {
    return [
      FlareActionItem(
        id: FlareMessageMenuSource.loadingEntryId,
        label: strings.messageMenuLoading,
        enabled: false,
      ),
    ];
  }
  final sections = flareMessageMenuSections(entries);
  FlareActionItem item(
    FlareMessageMenuEntry entry,
    String group, {
    bool danger = false,
  }) => FlareActionItem(
    id: entry.id,
    label: entry.label,
    icon: entry.icon,
    group: group,
    enabled: entry.enabled,
    danger: danger,
  );
  return [
    for (final entry in sections.quick) item(entry, 'quick'),
    if (reactions)
      FlareActionItem(
        id: FlareMessageMenuSource.reactionsEntryId,
        label: strings.messageActionReactions,
        icon: 'smile',
        group: 'quick',
        submenu: true,
      ),
    for (final entry in sections.list) item(entry, 'list'),
    for (final entry in sections.danger) item(entry, 'danger', danger: true),
  ];
}
