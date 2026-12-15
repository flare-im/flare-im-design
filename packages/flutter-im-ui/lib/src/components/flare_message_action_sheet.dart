import 'package:flutter/material.dart';

import '../models/message_content.dart';
import '../models/message_menu_layout.dart';
import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_message_action_key.dart';
import 'flare_icon.dart';
import 'flare_bottom_sheet.dart';
import 'flare_message_reaction_picker.dart';
import 'flare_overlay.dart';
import 'flare_route_scope.dart';

/// One action a message's menus offer: the kit's standard actions and a host's
/// own. Where it goes — the quick row, the list or the red section — follows
/// from its [id] alone ([layoutMessageMenu]).
@immutable
class FlareMessageMenuEntry {
  const FlareMessageMenuEntry({
    required this.id,
    required this.label,
    required this.icon,
    this.enabled = true,
  });

  final String id;
  final String label;

  /// A semantic icon name from `flareIconNames`.
  final String icon;
  final bool enabled;
}

/// What can be done with one message right now: the `can*` flags of the core's
/// action availability (`domain::message_actions`), under the core's names. The
/// host asks the core and hands the answer to [FlareMessageActionSheet], which
/// turns it into the standard actions.
@immutable
class FlareMessageActionAvailability {
  const FlareMessageActionAvailability({
    this.canReply = false,
    this.canForward = false,
    this.canCopy = false,
    this.canEdit = false,
    this.canDelete = false,
    this.canRecall = false,
    this.canPin = false,
    this.canUnpin = false,
    this.canReact = false,
    this.canMultiSelect = false,
    this.canSave = false,
    this.canResend = false,
  });

  /// The core's answer as the SDK returns it (camelCase JSON); a flag that is
  /// not `true` is off.
  factory FlareMessageActionAvailability.fromJson(Map<String, Object?> json) =>
      FlareMessageActionAvailability(
        canReply: json['canReply'] == true,
        canForward: json['canForward'] == true,
        canCopy: json['canCopy'] == true,
        canEdit: json['canEdit'] == true,
        canDelete: json['canDelete'] == true,
        canRecall: json['canRecall'] == true,
        canPin: json['canPin'] == true,
        canUnpin: json['canUnpin'] == true,
        canReact: json['canReact'] == true,
        canMultiSelect: json['canMultiSelect'] == true,
        canSave: json['canSave'] == true,
        canResend: json['canResend'] == true,
      );

  final bool canReply;
  final bool canForward;
  final bool canCopy;
  final bool canEdit;
  final bool canDelete;
  final bool canRecall;
  final bool canPin;
  final bool canUnpin;
  final bool canReact;
  final bool canMultiSelect;
  final bool canSave;
  final bool canResend;
}

/// The text a message puts on the clipboard, or null when it has none.
///
/// Only real body text counts: an image, video, voice or file message has
/// nothing to copy, whatever the core's `canCopy` says. (The core reads
/// `text_for_storage()`, which returns a preview token such as `[图片]` for
/// media, so its availability alone would offer a Copy that copies nothing.)
/// Cards and announcements copy their title, the same fallback the Vue kit
/// uses (`messageActionAvailability`).
String? flareCopyableText(FlareMessageContent? content) {
  final text = switch (content) {
    FlareTextContent(:final text) => text,
    FlareRichTextContent(:final plainText) => plainText,
    FlareCardContent(:final title, titleIsFallback: false) => title,
    FlareLinkCardContent(:final title) => title,
    FlareAnnouncementContent(:final title) => title,
    _ => null,
  };
  return (text == null || text.trim().isEmpty) ? null : text;
}

/// The standard actions [availability] allows — only the legal ones, in the
/// core's contract order; where each goes is [layoutMessageMenu]'s job. Mark and
/// delete for oneself (`deleteSelf`) share `canDelete`, pin and pin-for-me
/// share `canPin`, multi-select and preview share `canMultiSelect`. With
/// [saved] (a copy of the media is on this device) `canSave` offers `locate`,
/// which shows where it is, in place of `save`: "在文件夹中显示" on a wide
/// window, and "查看保存位置" when [compact] (a phone). Ids in [hidden]
/// (actions the host does not implement) are left out.
///
/// Copy needs [content] as well: it is offered only for a message with
/// [flareCopyableText], so media never gets a Copy that does nothing. A host
/// that passes no content gets no Copy.
List<FlareMessageMenuEntry> messageMenuActions(
  FlareMessageActionAvailability availability,
  FlareStrings strings, {
  Set<String> hidden = const {},
  FlareMessageContent? content,
  bool saved = false,
  bool compact = false,
}) {
  final a = availability;
  // Icons are registry names.
  final candidates = <(bool, String, String, String)>[
    (a.canReply, 'reply', strings.messageActionReply, 'reply'),
    (a.canForward, 'forward', strings.messageActionForward, 'forward'),
    (a.canRecall, 'recall', strings.messageActionRecall, 'recall'),
    (a.canResend, 'resend', strings.messageActionResend, 'refresh'),
    (
      a.canMultiSelect,
      'multiSelect',
      strings.messageActionMultiSelect,
      'multi-select',
    ),
    (a.canDelete, 'mark', strings.messageActionMark, 'mark'),
    (a.canPin, 'pin', strings.messageActionPin, 'pin'),
    // A pin for this reader only: its own name, so it never shares the pin's glyph in one sheet.
    (a.canPin, 'pinSelf', strings.messageActionPinSelf, 'pin-self'),
    (a.canUnpin, 'unpin', strings.messageActionUnpin, 'unpin'),
    (
      a.canCopy && flareCopyableText(content) != null,
      'copy',
      switch (content) {
        FlareCardContent() ||
        FlareLinkCardContent() ||
        FlareAnnouncementContent() => strings.messageActionCopyTitle,
        _ => strings.messageActionCopy,
      },
      'copy',
    ),
    (a.canMultiSelect, 'preview', strings.messageActionPreview, 'eye'),
    (a.canSave && !saved, 'save', strings.messageActionSave, 'download'),
    (
      a.canSave && saved,
      'locate',
      compact ? strings.messageActionLocate : strings.showInFolder,
      'folder',
    ),
    (
      a.canEdit &&
          (content is! FlareRichTextContent || content.hasEditableSource),
      'edit',
      strings.messageActionEdit,
      'edit',
    ),
    (a.canDelete, 'deleteSelf', strings.messageActionDeleteSelf, 'delete'),
  ];
  return [
    for (final (allowed, id, label, icon) in candidates)
      if (allowed && !hidden.contains(id))
        FlareMessageMenuEntry(id: id, label: label, icon: icon),
  ];
}

/// Every entry a message's menu offers: the standard actions
/// ([messageMenuActions], less [hidden]) then the host's [extra] entries. The
/// one entry list behind the long-press sheet and the pointer menu, so the two
/// never differ.
List<FlareMessageMenuEntry> messageMenuEntries(
  FlareMessageActionAvailability availability,
  FlareStrings strings, {
  Set<String> hidden = const {},
  List<FlareMessageMenuEntry> extra = const [],
  FlareMessageContent? content,
  bool saved = false,
  bool compact = false,
}) => [
  ...messageMenuActions(
    availability,
    strings,
    hidden: hidden,
    content: content,
    saved: saved,
    compact: compact,
  ),
  ...extra,
];

/// [entries] in the three sections [layoutMessageMenu] gives their ids: the
/// first entry of each id, nothing added.
({
  List<FlareMessageMenuEntry> quick,
  List<FlareMessageMenuEntry> list,
  List<FlareMessageMenuEntry> danger,
})
flareMessageMenuSections(List<FlareMessageMenuEntry> entries) {
  final byId = <String, FlareMessageMenuEntry>{};
  for (final entry in entries) {
    byId.putIfAbsent(entry.id, () => entry);
  }
  final layout = layoutMessageMenu(byId.keys.toList());
  List<FlareMessageMenuEntry> of(List<String> ids) => [
    for (final id in ids) byId[id]!,
  ];
  return (
    quick: of(layout.quick),
    list: of(layout.list),
    danger: of(layout.danger),
  );
}

@immutable
class FlareMessageMenuSelection {
  const FlareMessageMenuSelection.action(this.actionId) : reaction = null;
  const FlareMessageMenuSelection.reaction(this.reaction) : actionId = null;

  final String? actionId;
  final String? reaction;
}

/// The message long-press action sheet. Spec: Message/MessageActionSheet
/// (`FlareMessageActionSheet`). The host passes the core's [availability] and
/// gets the standard actions (see [messageMenuActions]), leaves out the ones it
/// does not implement with [hiddenActions] and adds its own [actions]; the kit
/// lays them out ([layoutMessageMenu]): the reactions, then up to four quick
/// actions — tinted `messageQuickBlockSize` blocks with their names under them,
/// one centred, two to four sharing the row, two columns at large text — then
/// the other actions as neutral rows at least `messageListRowMinHeight` tall,
/// and recall and the deletes in a red section of their own at the bottom.
///
/// [reactions] defaults to [flareQuickReactions] when the message can take
/// one; [selectedReactions] (the viewer's own) are outlined. [content] decides
/// whether Copy is offered (see [flareCopyableText]); [saved] turns save into
/// locate. The host dispatches the returned intent; the kit owns visual
/// semantics. Labels default to [FlareStrings].
class FlareMessageActionSheet extends StatelessWidget {
  const FlareMessageActionSheet({
    super.key,
    this.availability = const FlareMessageActionAvailability(),
    this.content,
    this.saved = false,
    this.hiddenActions = const {},
    this.actions = const [],
    this.reactions,
    this.selectedReactions = const {},
    this.label,
    this.emptyText,
    this.onAction,
    this.onReact,
  });

  final FlareMessageActionAvailability availability;

  /// The content of the message the sheet acts on; decides whether Copy is
  /// offered. Null (unknown content) shows no Copy.
  final FlareMessageContent? content;

  /// A copy of the message's media is saved on this device: locate, not save.
  final bool saved;
  final Set<String> hiddenActions;
  final List<FlareMessageMenuEntry> actions;
  final List<String>? reactions;

  /// The viewer's own reactions on the message, outlined in the strip.
  final Set<String> selectedReactions;
  final String? label;
  final String? emptyText;
  final ValueChanged<String>? onAction;
  final ValueChanged<String>? onReact;

  /// Shows the sheet on the kit's message sheet
  /// ([FlareSheetPresentation.message]): at the bottom on every form factor,
  /// centred and at most `messageSheetMaxWidth` wide on a wide window.
  /// Revoking [scope] dismisses the sheet and prevents further selection.
  static Future<FlareMessageMenuSelection?> show(
    BuildContext context, {
    FlareRouteScope? scope,
    FlareMessageActionAvailability availability =
        const FlareMessageActionAvailability(),
    FlareMessageContent? content,
    bool saved = false,
    Set<String> hiddenActions = const {},
    List<FlareMessageMenuEntry> actions = const [],
    List<String>? reactions,
    Set<String> selectedReactions = const {},
    String? label,
    String? emptyText,
  }) {
    void select(BuildContext sheet, FlareMessageMenuSelection selection) {
      // A second activation can arrive before the first pop disposes the
      // sheet. Never pop the chat or a route that has since covered it.
      if (!sheet.mounted ||
          scope?.revoked == true ||
          ModalRoute.isCurrentOf(sheet) != true)
        return;
      Navigator.pop(sheet, selection);
    }

    // The list of actions is the whole panel, so its name is spoken but not
    // drawn.
    return FlareBottomSheet.show<FlareMessageMenuSelection>(
      context,
      scope: scope,
      title: label ?? FlareStrings.of(context).messageActionSheetLabel,
      titleHidden: true,
      presentation: FlareSheetPresentation.message,
      builder: (sheetContext) => FlareMessageActionSheet(
        availability: availability,
        content: content,
        saved: saved,
        hiddenActions: hiddenActions,
        actions: actions,
        reactions: reactions,
        selectedReactions: selectedReactions,
        label: label,
        emptyText: emptyText,
        onAction: (id) =>
            select(sheetContext, FlareMessageMenuSelection.action(id)),
        onReact: (reaction) =>
            select(sheetContext, FlareMessageMenuSelection.reaction(reaction)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final label = this.label ?? strings.messageActionSheetLabel;
    final emptyText = this.emptyText ?? strings.messageActionSheetEmpty;
    final sections = flareMessageMenuSections(
      messageMenuEntries(
        availability,
        strings,
        hidden: hiddenActions,
        extra: actions,
        content: content,
        saved: saved,
        compact: flareCapabilitiesOf(context).bottomSheet,
      ),
    );
    // A host list is gated by canReact too: no strip on a message that cannot take one.
    final strip = availability.canReact
        ? (reactions ?? flareQuickReactions)
        : const <String>[];
    // The reactions and the quick blocks read as one head; a line splits
    // the head, the list and the red section (S5).
    final head = [
      if (strip.isNotEmpty)
        FlareMessageReactionStrip(
          reactions: strip,
          selected: selectedReactions,
          onReact: onReact,
        ),
      if (sections.quick.isNotEmpty) _quickRow(sections.quick, colors),
    ];
    final parts = <Widget>[
      if (head.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: FlareSizes.spacingSm,
          children: head,
        ),
      if (sections.list.isNotEmpty)
        Column(
          children: [
            for (final (i, entry) in sections.list.indexed)
              _row(entry, colors, divided: i > 0),
          ],
        ),
      if (sections.danger.isNotEmpty)
        Column(
          children: [
            for (final (i, entry) in sections.danger.indexed)
              _row(entry, colors, danger: true, divided: i > 0),
          ],
        ),
    ];

    // On a kit overlay the surface is the frame, the safe area and the name;
    // standing alone the sheet draws its own top-rounded backdrop.
    final onSurface = FlareOverlaySurface.maybeOf(context) != null;
    final body = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        FlareSizes.spacing2md,
        onSurface ? 0 : FlareSizes.spacingLg,
        FlareSizes.spacing2md,
        FlareSizes.spacing2sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: parts.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.all(FlareSizes.spacingLg),
                  child: Text(
                    emptyText,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.textSecondary),
                  ),
                ),
              ]
            : [
                for (var i = 0; i < parts.length; i++) ...[
                  // The sections read apart by a hairline.
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: FlareSizes.spacingXs,
                      ),
                      child: Divider(height: 1, color: colors.borderPrimary),
                    ),
                  parts[i],
                ],
              ],
      ),
    );
    if (onSurface) return body;
    return Semantics(
      container: true,
      label: label,
      child: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.bgPrimary,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(FlareSizes.componentMessageSheetRadius),
            ),
          ),
          child: body,
        ),
      ),
    );
  }

  /// The quick actions: one centred, two to four sharing the row equally, two
  /// columns once the label text is as large as a list row's.
  Widget _quickRow(List<FlareMessageMenuEntry> entries, FlareColors colors) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final large =
              MediaQuery.textScalerOf(context).scale(FlareSizes.fontSizeMd) >=
              FlareSizes.fontSize2xl;
          final columns = large ? 2 : 4;
          final shares = entries.length == 1
              ? columns
              : (entries.length < columns ? entries.length : columns);
          final width = (constraints.maxWidth / shares).floorToDouble();
          return Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final entry in entries)
                SizedBox(width: width, child: _quickAction(entry, colors)),
            ],
          );
        },
      );

  /// A tinted block with a line icon and the name under it, wrapping: one
  /// touch target for both.
  Widget _quickAction(FlareMessageMenuEntry entry, FlareColors colors) {
    final enabled = entry.enabled;
    final tap = enabled && onAction != null ? () => onAction!(entry.id) : null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: entry.label,
      onTap: tap,
      excludeSemantics: true,
      child: FlareMessageActionKey(
        onTap: tap,
        borderRadius: BorderRadius.circular(FlareSizes.radiusXl),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: FlareSizes.spacingXs,
            horizontal: FlareSizes.spacing2xs,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The prototype's quick block: r15 on the selected tint (S4).
              Container(
                width: FlareSizes.componentMessageQuickBlockSize,
                height: FlareSizes.componentMessageQuickBlockSize,
                decoration: BoxDecoration(
                  color: colors.bgSelected,
                  borderRadius: BorderRadius.circular(FlareSizes.radiusXl),
                ),
                child: FlareIcon.themed(
                  entry.icon,
                  color: enabled ? colors.primaryText : colors.textDisabled,
                  size: FlareSizes.componentMessageQuickIconSize,
                ),
              ),
              const SizedBox(height: FlareSizes.spacingXs),
              Text(
                entry.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: enabled ? colors.textPrimary : colors.textDisabled,
                  fontSize: FlareSizes.fontSizeMd,
                  fontWeight: FontWeight.w500,
                  height: FlareSizes.lineHeightTight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A list row: a flat white row at least `messageListRowMinHeight` (52)
  /// tall, a mute 20 icon in a 24 box 14 before the name at 16/500; red in
  /// the danger section. A row after another opens with a hairline inset 50
  /// and 8 at the line's 64% (S5).
  Widget _row(
    FlareMessageMenuEntry entry,
    FlareColors colors, {
    bool danger = false,
    bool divided = false,
  }) {
    final enabled = entry.enabled;
    final foreground = !enabled
        ? colors.textDisabled
        : danger
        ? colors.errorText
        : colors.textPrimary;
    final tap = enabled && onAction != null ? () => onAction!(entry.id) : null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: entry.label,
      onTap: tap,
      excludeSemantics: true,
      child: FlareMessageActionKey(
        onTap: tap,
        borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
        child: Stack(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: FlareSizes.componentMessageListRowMinHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingMd,
                  vertical: FlareSizes.spacing2sm,
                ),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: FlareSizes.iconSizeLg,
                      child: FlareIcon.themed(
                        entry.icon,
                        color: !enabled || danger
                            ? foreground
                            : colors.textSecondary,
                        size: FlareSizes.iconSizeMd,
                      ),
                    ),
                    const SizedBox(width: FlareSizes.spacing2md),
                    Expanded(
                      child: Text(
                        entry.label,
                        style: TextStyle(
                          color: foreground,
                          fontSize: FlareSizes.fontSize2xl,
                          fontWeight: FontWeight.w500,
                          height: FlareSizes.lineHeightTight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (divided)
              PositionedDirectional(
                top: 0,
                start: 50,
                end: FlareSizes.spacingSm,
                height: 1,
                child: ColoredBox(
                  color: colors.borderPrimary.withValues(alpha: 0.64),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
