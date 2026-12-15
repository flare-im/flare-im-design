import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tokens/flare_strings.dart';
import '../../tokens/flare_tokens.dart';
import '../action_icon.dart' show flarePhoneControls;
import '../flare_filter_tabs.dart';
import '../flare_icon.dart' show flareIconNames;
import '../flare_icon_tile.dart';
import '../flare_overlay.dart' show flareReduceMotion;
import '../flare_skeleton.dart';

/// Where a "+" tile comes from: a built-in [feature] the app's feature
/// switches control, or a [plugin] — the composer-action an authorised plugin
/// declares. Contract `composerActions.kinds`.
enum FlareComposerActionKind { feature, plugin }

/// The generic plugin glyph: a tile whose [FlareComposerAction.icon] is not a
/// registry name draws this instead.
const String flareComposerPluginIcon = 'plugin';

/// One attachment/action tile in [FlareComposerActionPanel].
///
/// [id] is the stable, cross-platform action identifier (contract
/// `composerActions`: image, camera, video, file, location, card, poll, vote,
/// task, schedule, link, announcement, notification, miniProgram, translate).
/// [label] is optional — when omitted the kit resolves it from [FlareStrings]
/// via [resolveLabel], so the default set never hard-codes a language and the
/// built-in items of a composer menu pass through as they come.
class FlareComposerAction {
  const FlareComposerAction({
    required this.id,
    this.label,
    required this.icon,
    this.kind,
    this.group,
    this.order,
    this.visible = true,
    this.enabled = true,
    this.badge,
    this.intent,
    this.accessibilityLabel,
    this.disabledReason,
  });

  /// Stable action identifier (contract field `id`).
  final String id;

  /// Host-provided label override. `null` ⇒ resolved from [FlareStrings].
  final String? label;

  /// A semantic icon name from `flareIconNames`; an unknown name draws
  /// [flareComposerPluginIcon] (see [resolvedIcon]).
  final String icon;

  /// Built-in feature or plugin entry; null for a host's own tile.
  final FlareComposerActionKind? kind;

  /// When both groups are present the panel offers filters. Ungrouped and
  /// unfamiliar actions remain in All, in the order supplied by the host.
  final String? group;
  static const attachmentGroup = 'attachment';
  static const interactionGroup = 'interaction';

  final int? order;
  final bool visible;
  final bool enabled;
  final String? badge;
  final String? intent;
  final String? accessibilityLabel;
  final String? disabledReason;

  /// The label to render: [label] if given, else the [FlareStrings] entry
  /// matching [id]; unknown ids fall back to the raw id so nothing renders
  /// blank.
  String resolveLabel(FlareStrings strings) {
    if (label != null) return label!;
    return switch (id) {
      'image' => strings.actionImage,
      'camera' => strings.actionCamera,
      'voice' => strings.composerVoiceInput,
      'video' => strings.actionVideo,
      'file' => strings.actionFile,
      'location' => strings.actionLocation,
      'contact' => strings.actionCard,
      'card' => strings.actionCard,
      'poll' => strings.actionVote,
      'vote' => strings.actionVote,
      'task' => strings.actionTask,
      'schedule' => strings.actionSchedule,
      'link' => strings.actionLink,
      'announcement' => strings.actionAnnouncement,
      'notification' => strings.actionNotification,
      'miniProgram' => strings.actionMiniProgram,
      'translate' => strings.actionTranslate,
      _ => id,
    };
  }

  /// The registry name the tile draws, the same rule on all four platforms:
  /// a name the registry does not know (a plugin's own icon name, a typo)
  /// draws the generic [flareComposerPluginIcon] rather than a "missing glyph"
  /// mark.
  String get resolvedIcon =>
      flareIconNames.contains(icon) ? icon : flareComposerPluginIcon;
}

/// Controls that remain available before the optional message menu arrives.
const flareStandardComposerToolIds = {
  'emoji',
  'voice',
  'image',
  'richText',
  'attachments',
};

/// Business availability supplied by the host. An omitted set allows all ids.
class FlareComposerCapabilities {
  const FlareComposerCapabilities({
    this.availableActionIds,
    this.availableToolIds,
  });
  final Set<String>? availableActionIds;

  /// Host-owned availability, not an authorization decision. Null keeps the
  /// default toolbar; IDs: emoji, mention, voice, image, richText, attachments.
  final Set<String>? availableToolIds;

  bool allowsTool(String id) => availableToolIds?.contains(id) ?? true;
}

/// Defaults -> capabilities -> host list. A host list is a full replacement.
List<FlareComposerAction> resolveFlareComposerActions({
  List<FlareComposerAction> defaults = FlareComposerActionPanel.defaultActions,
  FlareComposerCapabilities capabilities = const FlareComposerCapabilities(),
  List<FlareComposerAction>? actions,
}) {
  final seen = <String>{};
  final indexed = (actions ?? defaults)
      .asMap()
      .entries
      .where((entry) {
        final action = entry.value;
        if (!action.visible || action.id.isEmpty || !seen.add(action.id))
          return false;
        return capabilities.availableActionIds?.contains(action.id) ?? true;
      })
      .toList(growable: false);
  indexed.sort((left, right) {
    final result = (left.value.order ?? left.key).compareTo(
      right.value.order ?? right.key,
    );
    return result != 0 ? result : left.key.compareTo(right.key);
  });
  return indexed.map((entry) => entry.value).toList(growable: false);
}

/// How [FlareComposerActionPanel] lays out: a phone pages the grid sideways, a
/// desktop shows at most [FlareComposerActionPanel.rows] rows and scrolls the
/// rest inside the panel.
enum FlareComposerPanelFormFactor { mobile, desktop }

/// The composer's bottom function area (下方功能区) — an inline, expandable grid
/// of attachment actions (image / file / card / vote / …) under a 聊天工具
/// heading, each a 44 badge tinted by its kind ([flareTileTone]) over a 13/500
/// ink label, as the prototype draws it (P2–P4). A composable part:
/// wrap it in an [AnimatedSize]/visibility to expand under the input, or use it
/// standalone. This is the one attachment grid; the message long-press sheet
/// is [FlareMessageActionSheet].
///
/// Items are ordered by `order`, then by position. On a phone ([formFactor]
/// mobile) the grid pages sideways, [rows] × [crossAxisCount] per page, with
/// page dots; on a desktop it shows at most [rows] rows and scrolls. A new list
/// keeps the page the reader is on (clamped when pages go away) unless a
/// filter or its results change, which starts at the first tile. A tile that
/// appears fades in (150 ms, none with reduced motion). While [loading], a row
/// of skeleton squares holds the plugin items' place, so the panel opens at
/// once (docs/plugin-experience.md §4.1).
///
/// Each tile is a real button: the arrow keys move between tiles, Enter or
/// Space runs one, and a desktop panel puts focus on the first tile it can
/// run, ringed from the first key press (P6-5).
class FlareComposerActionPanel extends StatefulWidget {
  const FlareComposerActionPanel({
    super.key,
    this.actions,
    this.capabilities = const FlareComposerCapabilities(),
    this.crossAxisCount = 4,
    this.onAction,
    this.disabledReason,
    this.formFactor = FlareComposerPanelFormFactor.mobile,
    this.rows,
    this.loading = false,
  }) : assert(crossAxisCount > 0),
       assert(rows == null || rows > 0);

  final List<FlareComposerAction>? actions;
  final FlareComposerCapabilities capabilities;
  final int crossAxisCount;
  final FlareComposerPanelFormFactor formFactor;

  /// Rows per page on a phone (default 2), most rows shown on a desktop
  /// (default 3).
  final int? rows;
  final void Function(FlareComposerAction action)? onAction;

  /// Temporarily disable all visible actions, preserving host restrictions.
  final String? disabledReason;

  /// The plugin items are still on their way: one row of skeleton squares
  /// follows the other tiles until they arrive.
  final bool loading;

  /// A skeleton square (tests).
  static const Key skeletonKey = ValueKey('flare-action-panel-skeleton');

  /// Height of one row of tiles: 6 + a 44 badge + 5 + a 13px label + 6.
  static const double rowExtent = 81;

  /// The built-in features of the panel, in the order every platform shows
  /// them (contract `composerActions.defaults`). Labels come from
  /// [FlareStrings]; a host list replaces the set whole. Polls come from the
  /// poll plugin, not from this set (PollComposer and VoteMessage stay for
  /// history).
  static const List<FlareComposerAction> defaultActions = [
    FlareComposerAction(
      id: 'image',
      icon: 'image',
      kind: FlareComposerActionKind.feature,
    ),
    FlareComposerAction(
      id: 'camera',
      icon: 'camera',
      kind: FlareComposerActionKind.feature,
    ),
    FlareComposerAction(
      id: 'video',
      icon: 'video',
      kind: FlareComposerActionKind.feature,
    ),
    FlareComposerAction(
      id: 'file',
      icon: 'file',
      kind: FlareComposerActionKind.feature,
    ),
    FlareComposerAction(
      id: 'voice',
      icon: 'mic',
      kind: FlareComposerActionKind.feature,
    ),
    FlareComposerAction(
      id: 'location',
      icon: 'location',
      kind: FlareComposerActionKind.feature,
    ),
    FlareComposerAction(
      id: 'card',
      icon: 'card',
      kind: FlareComposerActionKind.feature,
    ),
  ];

  @override
  State<FlareComposerActionPanel> createState() =>
      _FlareComposerActionPanelState();
}

class _FlareComposerActionPanelState extends State<FlareComposerActionPanel> {
  static const _all = 'all';
  String _group = _all;
  bool _hadFilters = false;
  Key _gridKey = UniqueKey();
  final PageController _pages = PageController(keepPage: false);
  int _page = 0;

  /// Ids drawn so far: a tile not among them fades in. The first frame draws
  /// without a fade.
  final Set<String> _seen = {};
  bool _built = false;

  /// Whether the focused tile is ringed: opened from a key (Enter on "+"),
  /// or since the first key press.
  bool _keyboard = HardwareKeyboard.instance.logicalKeysPressed.isNotEmpty;
  String? _focused;

  bool get _paged => widget.formFactor == FlareComposerPanelFormFactor.mobile;
  int get _rows => widget.rows ?? (_paged ? 2 : 3);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final reduceMotion = flareReduceMotion(context);
    final skeletons = [
      if (widget.loading)
        for (var i = 0; i < widget.crossAxisCount; i++)
          FlareComposerAction(id: '\u0000skeleton-$i', icon: ''),
    ];
    final available = resolveFlareComposerActions(
      actions: widget.actions,
      capabilities: widget.capabilities,
    );
    final groups = available.map((a) => a.group).toSet();
    final filters =
        groups.contains(FlareComposerAction.attachmentGroup) &&
        groups.contains(FlareComposerAction.interactionGroup);
    final reset = _hadFilters && !filters;
    _hadFilters = filters;
    if (reset) _group = _all;
    final resolvedActions = [
      for (final action in available)
        if (_group == _all || action.group == _group) action,
      if (_group == _all) ...skeletons,
    ];
    final ids = resolvedActions.map((action) => action.id).toList();
    if (reset || (filters && !listEquals(_seen.toList(), ids))) {
      _gridKey = UniqueKey();
      _page = 0;
    }
    final fresh = {
      if (_built)
        for (final action in resolvedActions)
          if (!_seen.contains(action.id)) action.id,
    };
    _built = true;
    _seen
      ..clear()
      ..addAll(ids);
    final first = _paged || widget.disabledReason != null
        ? null
        : resolvedActions
              .where((action) => action.enabled && !skeletons.contains(action))
              .firstOrNull;
    Widget tile(FlareComposerAction action) => skeletons.contains(action)
        ? _skeleton(strings, first: action == skeletons.first)
        : _FadeIn(
            key: ValueKey(action.id),
            animate: fresh.contains(action.id) && !reduceMotion,
            child: _tile(action, colors, strings, autofocus: action == first),
          );
    return _panel(
      colors,
      strings,
      filters,
      KeyedSubtree(
        key: _gridKey,
        child: _viewport(resolvedActions, tile, colors, reduceMotion),
      ),
    );
  }

  Widget _viewport(
    List<FlareComposerAction> resolvedActions,
    Widget Function(FlareComposerAction action) tile,
    FlareColors colors,
    bool reduceMotion,
  ) {
    final height =
        _rows * FlareComposerActionPanel.rowExtent +
        (_rows - 1) * FlareSizes.spacing2sm;
    final Widget body;
    if (_paged) {
      final size = _rows * widget.crossAxisCount;
      final pages = <List<FlareComposerAction>>[
        for (var i = 0; i < resolvedActions.length; i += size)
          resolvedActions.sublist(
            i,
            (i + size).clamp(0, resolvedActions.length),
          ),
      ];
      final page = _page.clamp(0, pages.isEmpty ? 0 : pages.length - 1);
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: height,
            child: PageView.builder(
              controller: _pages,
              itemCount: pages.length,
              onPageChanged: (index) => setState(() => _page = index),
              itemBuilder: (context, index) => _grid(pages[index], tile),
            ),
          ),
          if (pages.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: FlareSizes.spacingSm),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      AnimatedContainer(
                        key: ValueKey('flare-action-panel-dot-$i'),
                        duration: reduceMotion
                            ? Duration.zero
                            : FlareMotion.fast,
                        margin: const EdgeInsets.symmetric(
                          horizontal: FlareSizes.spacing3xs,
                        ),
                        width: i == page ? 12 : 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: i == page
                              ? colors.primary
                              : colors.borderPrimary,
                          borderRadius: BorderRadius.circular(
                            FlareSizes.radiusFull,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      );
    } else {
      body = ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height),
        child: SingleChildScrollView(child: _grid(resolvedActions, tile)),
      );
    }
    return body;
  }

  Widget _panel(
    FlareColors colors,
    FlareStrings strings,
    bool filters,
    Widget body,
  ) {
    final phone = flarePhoneControls(context);
    return Container(
      width: double.infinity,
      color: colors.bgPrimary,
      padding: const EdgeInsets.all(FlareSizes.spacing2sm),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        // Sees every key a tile receives; the arrows, Enter and Space are the
        // app's default focus shortcuts.
        onKeyEvent: (_, event) {
          if (!_keyboard && event is KeyDownEvent) {
            setState(() => _keyboard = true);
          }
          return KeyEventResult.ignored;
        },
        child: FocusTraversalGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A phone spends no row on the 聊天工具 title; readers still get it.
              if (phone)
                Semantics(
                  header: true,
                  label: strings.composerToolsTitle,
                  child: const SizedBox(width: double.infinity, height: 1),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    FlareSizes.spacing2xs,
                    FlareSizes.spacingXs,
                    FlareSizes.spacing2xs,
                    FlareSizes.spacingSm,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      strings.composerToolsTitle,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: FlareTextRoles.section.fontSize,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              if (filters)
                FlareFilterTabs(
                  selected: _group,
                  onSelect: (value) => setState(() => _group = value),
                  options: [
                    FlareFilterTabOption(
                      value: _all,
                      label: strings.composerFilterAll,
                    ),
                    FlareFilterTabOption(
                      value: FlareComposerAction.attachmentGroup,
                      label: strings.composerFilterAttachments,
                    ),
                    FlareFilterTabOption(
                      value: FlareComposerAction.interactionGroup,
                      label: strings.composerFilterInteractions,
                    ),
                  ],
                ),
              body,
            ],
          ),
        ),
      ),
    );
  }

  Widget _grid(
    List<FlareComposerAction> actions,
    Widget Function(FlareComposerAction action) tile,
  ) {
    final rows = <List<FlareComposerAction>>[
      for (var i = 0; i < actions.length; i += widget.crossAxisCount)
        actions.sublist(
          i,
          (i + widget.crossAxisCount).clamp(0, actions.length),
        ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows.length; r++)
          Padding(
            padding: EdgeInsets.only(top: r == 0 ? 0 : FlareSizes.spacing2sm),
            child: SizedBox(
              height: FlareComposerActionPanel.rowExtent,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: FlareSizes.spacingXs,
                children: [
                  for (final a in rows[r]) Expanded(child: tile(a)),
                  for (var k = rows[r].length; k < widget.crossAxisCount; k++)
                    const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// A kit skeleton square where a tile will be; the first one tells a screen
  /// reader the panel is loading.
  Widget _skeleton(FlareStrings strings, {required bool first}) {
    const square = SizedBox.square(
      key: FlareComposerActionPanel.skeletonKey,
      dimension: FlareSizes.componentActionTileSize,
      child: FlareSkeleton(variant: FlareSkeletonVariant.tile),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: first
          ? Semantics(
              label: strings.loading,
              child: const ExcludeSemantics(child: square),
            )
          : const ExcludeSemantics(child: square),
    );
  }

  Widget _tile(
    FlareComposerAction action,
    FlareColors colors,
    FlareStrings strings, {
    required bool autofocus,
  }) {
    final enabled = action.enabled && widget.disabledReason == null;
    final ringed = enabled && _keyboard && _focused == action.id;
    final tile = Semantics(
      button: true,
      enabled: enabled,
      label: action.accessibilityLabel ?? action.resolveLabel(strings),
      hint: enabled ? null : action.disabledReason ?? widget.disabledReason,
      child: InkWell(
        onTap: enabled ? () => widget.onAction?.call(action) : null,
        autofocus: autofocus,
        focusColor: Colors.transparent,
        onFocusChange: (focused) {
          if (!mounted) return;
          setState(
            () => _focused = focused
                ? action.id
                : (_focused == action.id ? null : _focused),
          );
        },
        borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 3,
            vertical: FlareSizes.spacing2xs,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              DecoratedBox(
                // The keyboard's place: a ring that does not move the tile.
                position: DecorationPosition.foreground,
                decoration: ringed
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          FlareSizes.radiusLg,
                        ),
                        border: Border.all(
                          color: colors.borderSelected,
                          width: FlareSizes.componentFocusRingWidth,
                        ),
                      )
                    : const BoxDecoration(),
                child: FlareIconTile(
                  icon: action.resolvedIcon,
                  size: FlareSizes.componentActionTileSize,
                ),
              ),
              ExcludeSemantics(
                child: Text(
                  action.resolveLabel(strings),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: FlareSizes.fontSizeMd,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Opacity(opacity: enabled ? 1 : FlareOpacity.disabled, child: tile);
  }
}

/// Fades a tile in once, when it first appears in the panel.
class _FadeIn extends StatefulWidget {
  const _FadeIn({super.key, required this.animate, required this.child});
  final bool animate;
  final Widget child;
  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: FlareMotion.fast,
    value: widget.animate ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller.animateTo(1, curve: FlareMotion.fastCurve);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (flareReduceMotion(context)) _controller.value = 1;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _controller, child: widget.child);
}
