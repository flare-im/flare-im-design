import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/plural.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import '../models/directory_data.dart';
import 'flare_bottom_sheet.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_message_change.dart';
import 'flare_route_scope.dart';
import 'message_batch_colors.dart';

/// Batch actions a host may expose over a multi-selection of messages.
enum FlareMessageBatchAction {
  forwardEach,
  forwardMerged,
  pin,
  pinSelf,
  delete,
}

/// Host-declared capabilities; a false entry hides the action entirely.
@immutable
class FlareMessageBatchCapabilities {
  const FlareMessageBatchCapabilities({
    this.forwardEach = false,
    this.forwardMerged = false,
    this.pin = false,
    this.pinSelf = false,
    this.delete = false,
  });
  final bool forwardEach, forwardMerged, pin, pinSelf, delete;

  bool allows(FlareMessageBatchAction action) => switch (action) {
    FlareMessageBatchAction.forwardEach => forwardEach,
    FlareMessageBatchAction.forwardMerged => forwardMerged,
    FlareMessageBatchAction.pin => pin,
    FlareMessageBatchAction.pinSelf => pinSelf,
    FlareMessageBatchAction.delete => delete,
  };
}

/// What an action needs to mean anything: merging messages into one card needs two.
const Map<FlareMessageBatchAction, int> flareMessageBatchMinimumSelection = {
  FlareMessageBatchAction.forwardMerged: 2,
};

/// The actions that forward the selection: they count and report only its
/// forwardable ids.
extension FlareMessageBatchForward on FlareMessageBatchAction {
  bool get forwards =>
      this == FlareMessageBatchAction.forwardEach ||
      this == FlareMessageBatchAction.forwardMerged;
}

/// The ids an action works on (`spec/message-batch-vectors.json` forward): for
/// a forward action the selection minus [unforwardableIds] — the ids the core
/// answers canForward false for — in selection order; for any other action the
/// whole selection.
List<String> messageBatchActionIds(
  FlareMessageBatchAction action,
  List<String> selectedIds, [
  Set<String> unforwardableIds = const {},
]) {
  if (!action.forwards || unforwardableIds.isEmpty) {
    return List<String>.from(selectedIds);
  }
  return selectedIds
      .where((id) => !unforwardableIds.contains(id))
      .toList(growable: false);
}

/// How many of the selected ids cannot be forwarded: the count the toolbar's
/// hint shows.
int messageBatchUnforwardableCount(
  List<String> selectedIds, [
  Set<String> unforwardableIds = const {},
]) => selectedIds.toSet().intersection(unforwardableIds).length;

/// Actions the toolbar may offer right now (`spec/message-batch-vectors.json`, the same
/// table on four kits): empty while busy or with nothing selected; otherwise the
/// capability-enabled actions in canonical order, minus those too few ids are left for —
/// a forward action counts only the forwardable ids (the selection minus
/// [unforwardableIds]), every other action the whole selection.
List<FlareMessageBatchAction> messageBatchActionsAvailable(
  List<String> selectedIds,
  FlareMessageBatchCapabilities? capabilities,
  bool busy, [
  Set<String> unforwardableIds = const {},
]) {
  if (busy || selectedIds.isEmpty || capabilities == null) return const [];
  return FlareMessageBatchAction.values
      .where(
        (action) =>
            capabilities.allows(action) &&
            messageBatchActionIds(
                  action,
                  selectedIds,
                  unforwardableIds,
                ).length >=
                (flareMessageBatchMinimumSelection[action] ?? 1),
      )
      .toList(growable: false);
}

/// Multi-select batch toolbar over a set of chosen messages. Same contract as
/// [FlareConversationBatchToolbar] (FR-034): the host declares what it can do over the
/// selection and the toolbar reports one action with the ids; selecting all and clearing
/// the selection stay their own callbacks, because they change the selection, not the world.
/// [unforwardableIds] are selected ids the core answers canForward false for: the forward
/// keys leave them out, and the count says how many there are.
/// Spec: Message/MessageBatchToolbar (`FlareMessageBatchToolbar`).
class FlareMessageBatchToolbar extends StatelessWidget {
  const FlareMessageBatchToolbar({
    super.key,
    required this.selectedIds,
    required this.total,
    required this.capabilities,
    this.unforwardableIds = const {},
    this.busy = false,
    this.onAction,
    this.onSelectAll,
    this.onClearSelection,
    this.onExit,
    this.reviewSummary,
    this.onRemove,
  });

  final List<String> selectedIds;
  final int total;
  final FlareMessageBatchCapabilities capabilities;

  /// Selected ids the core answers canForward false for (a plugin card that is
  /// not forwardable).
  final Set<String> unforwardableIds;
  final bool busy;
  final void Function(FlareMessageBatchAction action, List<String> ids)?
  onAction;
  final VoidCallback? onSelectAll;
  final VoidCallback? onClearSelection;
  final VoidCallback? onExit;

  /// A user-visible preview for each picked message, in [selectedIds] order.
  final String Function(String id)? reviewSummary;
  final ValueChanged<String>? onRemove;

  /// Use this in the conversation app bar and this widget in the composer slot.
  PreferredSizeWidget get header => _BatchHeader(this);

  /// One measured bottom slot. The draft stays mounted and keeps its
  /// footprint. Wrapped actions can grow the slot once, never per frame.
  static Widget slot({
    required Widget composer,
    required FlareMessageBatchToolbar? toolbar,
  }) => IndexedStack(
    index: toolbar == null ? 0 : 1,
    alignment: Alignment.bottomCenter,
    children: [
      ExcludeFocus(
        excluding: toolbar != null,
        child: TickerMode(enabled: toolbar == null, child: composer),
      ),
      FlareMessageChange(
        value: toolbar == null ? null : true,
        child: toolbar == null
            ? const SizedBox.shrink()
            : SafeArea(top: false, child: toolbar),
      ),
    ],
  );

  static const Key unforwardableKey = ValueKey('flare-batch-unforwardable');

  @override
  Widget build(BuildContext context) {
    final colors = MessageBatchColors.of(context);
    final strings = FlareStrings.of(context);
    final available = messageBatchActionsAvailable(
      selectedIds,
      capabilities,
      busy,
      unforwardableIds,
    );
    final excluded = messageBatchUnforwardableCount(
      selectedIds,
      unforwardableIds,
    );
    return _MessageBatchExitScope(
      onExit: onExit,
      onSelectAll: total == 0 ? null : onSelectAll,
      busy: busy,
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(
            top: BorderSide(color: FlareColors.of(context).borderPrimary),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (excluded > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    strings.messageBatchUnforwardableCount(
                      excluded,
                      flareCopyLocaleOf(context),
                    ),
                    key: unforwardableKey,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.off, fontSize: 13),
                  ),
                ),
              ),
            LayoutBuilder(
              builder: (_, constraints) {
                final wide = constraints.maxWidth >= 608;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: wide ? 4 : 3,
                      ),
                      child: Row(
                        children: [
                          for (final action
                              in FlareMessageBatchAction.values.where(
                                capabilities.allows,
                              ))
                            Expanded(
                              child: _action(
                                context,
                                action,
                                colors,
                                strings,
                                wide,
                                available.contains(action),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(
    BuildContext context,
    FlareMessageBatchAction action,
    MessageBatchColors colors,
    FlareStrings strings,
    bool wide,
    bool enabled,
  ) {
    final danger = action == FlareMessageBatchAction.delete;
    final label = _label(action, strings);
    final icon = FlareIcon(
      _icon(action),
      size: 22,
      color: !enabled
          ? colors.off.withValues(alpha: .58)
          : danger
          ? colors.danger
          : colors.focus,
    );
    final ids = messageBatchActionIds(action, selectedIds, unforwardableIds);
    final scope = danger ? strings.messageActionDeleteSelf : label;
    final total = strings.forwardRecordTotalCount(
      ids.length,
      flareCopyLocaleOf(context),
    );
    final text = Text(
      label,
      semanticsLabel: '$scope · $total',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: wide ? 15 : 14,
        height: 1.28,
        fontWeight: enabled ? FontWeight.w500 : FontWeight.w400,
        color: !enabled
            ? colors.off
            : danger
            ? colors.danger
            : colors.label,
      ),
    );
    final body = wide
        ? Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              icon,
              Flexible(child: text),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [icon, text],
          );
    final size = BoxConstraints(minHeight: wide ? 48 : 56);
    if (!enabled) {
      final hint = busy
          ? strings.messageBatchBusy
          : switch (action) {
              FlareMessageBatchAction.forwardMerged =>
                strings.messageBatchMergeHint,
              FlareMessageBatchAction.forwardEach =>
                strings.messageBatchForwardHint,
              _ => strings.messageBatchEmpty,
            };
      return Semantics(
        button: true,
        enabled: false,
        label: '$label · $hint',
        excludeSemantics: true,
        child: Tooltip(
          message: hint,
          child: ConstrainedBox(
            constraints: size,
            child: Center(child: body),
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: size,
      child: FlareButton(
        block: true,
        variant: FlareButtonVariant.quiet,
        contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
        onPressed: () => onAction?.call(action, ids),
        child: body,
      ),
    );
  }

  static String _icon(FlareMessageBatchAction action) => switch (action) {
    FlareMessageBatchAction.forwardEach => 'forward',
    FlareMessageBatchAction.forwardMerged => 'merge-forward',
    FlareMessageBatchAction.pin => 'pin',
    FlareMessageBatchAction.pinSelf => 'pin-self',
    FlareMessageBatchAction.delete => 'delete',
  };

  static String _label(FlareMessageBatchAction action, FlareStrings strings) =>
      switch (action) {
        FlareMessageBatchAction.forwardEach => strings.forwardEach,
        FlareMessageBatchAction.forwardMerged => strings.forwardMerged,
        FlareMessageBatchAction.pin => strings.messageBatchPin,
        FlareMessageBatchAction.pinSelf => strings.messageBatchPinSelf,
        FlareMessageBatchAction.delete => strings.delete,
      };
}

String _count(FlareStrings strings, int count) => count == 0
    ? strings.messageBatchEmpty
    : strings.messageBatchCount.replaceAll('{count}', '$count');

class _BatchHeader extends StatefulWidget implements PreferredSizeWidget {
  const _BatchHeader(this.batch);
  final FlareMessageBatchToolbar batch;

  @override
  Size get preferredSize => const Size.fromHeight(55);

  @override
  State<_BatchHeader> createState() => _BatchHeaderState();
}

class _BatchHeaderState extends State<_BatchHeader> {
  final _scope = FlareRouteScope();
  ValueNotifier<FlareMessageBatchToolbar>? _reviewing;

  @override
  void didUpdateWidget(_BatchHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    final review = _reviewing;
    if (review == null) return;
    // The sheet is in a different route. Refresh it after the chat rebuilds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _reviewing != review) return;
      review.value = widget.batch;
    });
  }

  @override
  void dispose() {
    _scope.revoke();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = MessageBatchColors.of(context);
    final strings = FlareStrings.of(context);
    final batch = widget.batch;
    final n = batch.selectedIds.length;
    final count = _count(strings, n);
    final all = n > 0 && n == batch.total;
    final review = n > 0 && batch.reviewSummary != null;
    final side = TextStyle(
      color: colors.label,
      fontSize: 16,
      fontWeight: FontWeight.w400,
    );
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: FlareColors.of(context).borderPrimary),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _control(
                    batch.onExit,
                    Text(
                      strings.cancel,
                      semanticsLabel: strings.messageBatchExit,
                      style: side,
                    ),
                  ),
                ),
              ),
              Flexible(
                flex: 2,
                fit: FlexFit.tight,
                child: Center(
                  child: _control(
                    review ? _review : null,
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            count,
                            semanticsLabel: review
                                ? '$count · ' + strings.messageBatchReview
                                : count,
                            style: side.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (review)
                          FlareIcon(
                            'chevron-down',
                            size: 15,
                            color: colors.off,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _control(
                    batch.total == 0
                        ? null
                        : all
                        ? batch.onClearSelection
                        : batch.onSelectAll,
                    Text(
                      all ? strings.messageBatchReset : strings.selectAll,
                      semanticsLabel: all
                          ? strings.messageBatchClearAll
                          : strings.selectAll,
                      style: side.copyWith(color: colors.focus),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _control(VoidCallback? onTap, Widget child) {
    final label = FittedBox(fit: BoxFit.scaleDown, child: child);
    if (onTap == null) return label;
    return FlareButton(
      appearance: FlareButtonAppearance.text,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      disabled: widget.batch.busy,
      onPressed: onTap,
      child: label,
    );
  }

  Future<void> _review() async {
    final strings = FlareStrings.of(context);
    final review = _reviewing = ValueNotifier(widget.batch);
    try {
      await FlareBottomSheet.show<void>(
        context,
        scope: _scope,
        listenable: review,
        showClose: true,
        titleBuilder: (_) => _count(strings, review.value.selectedIds.length),
        builder: (inner) {
          final batch = review.value;
          final summary = batch.reviewSummary;
          if (batch.selectedIds.isEmpty || summary == null) {
            final route = ModalRoute.of(inner)!;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (route.isCurrent) route.navigator!.pop();
            });
            return const SizedBox.shrink();
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: batch.selectedIds.length,
                  itemBuilder: (_, index) {
                    final id = batch.selectedIds[index];
                    final text = summary(id);
                    return FlareButton(
                      variant: FlareButtonVariant.quiet,
                      block: true,
                      size: FlareControlSize.lg,
                      disabled: batch.busy,
                      onPressed: batch.onRemove == null
                          ? null
                          : () => batch.onRemove!(id),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              text,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              semanticsLabel:
                                  '${strings.messageBatchRemove} · $text',
                            ),
                          ),
                          if (batch.onRemove != null)
                            const FlareIcon('close', size: 18),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (batch.onClearSelection != null)
                FlareButton(
                  block: true,
                  variant: FlareButtonVariant.secondary,
                  label: strings.messageBatchClearAll,
                  disabled: batch.busy,
                  onPressed: () {
                    Navigator.pop(inner);
                    batch.onClearSelection!();
                  },
                ),
            ],
          );
        },
      );
    } finally {
      _reviewing = null;
      review.dispose();
    }
  }
}

/// The toolbar being on screen is the selection being on: the system back and a hardware
/// keyboard's Escape leave the selection before they leave the chat. While [busy] both are
/// consumed and nothing exits — the same rule as the disabled exit key. Without an [onExit]
/// handler nothing is claimed.
///
/// Escape and select-all are read from [HardwareKeyboard] rather than a [Shortcuts] binding: shortcuts only see
/// keys while focus is inside their subtree, and the list and toolbar are siblings. The handler steps aside
/// when another route is on top or an editable control has focus (its own Escape comes first),
/// so nothing here fires under a dialog or while typing.
class _MessageBatchExitScope extends StatefulWidget {
  const _MessageBatchExitScope({
    required this.onExit,
    required this.onSelectAll,
    required this.busy,
    required this.child,
  });

  final VoidCallback? onExit;
  final VoidCallback? onSelectAll;
  final bool busy;
  final Widget child;

  @override
  State<_MessageBatchExitScope> createState() => _MessageBatchExitScopeState();
}

class _MessageBatchExitScopeState extends State<_MessageBatchExitScope> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    final keyboard = HardwareKeyboard.instance;
    final select =
        event.logicalKey == LogicalKeyboardKey.keyA &&
        (keyboard.isMetaPressed || keyboard.isControlPressed) &&
        !keyboard.isShiftPressed &&
        !keyboard.isAltPressed;
    final action = select
        ? widget.onSelectAll
        : event.logicalKey == LogicalKeyboardKey.escape
        ? widget.onExit
        : null;
    if (action == null) return false;
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null &&
        (focused.widget is EditableText ||
            focused.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return false;
    }
    if (!widget.busy) action();
    return true;
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: widget.onExit == null,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !widget.busy) widget.onExit?.call();
    },
    child: widget.child,
  );
}
