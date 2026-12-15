import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../models/directory_data.dart';
import '../models/me_menu.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_content_transition.dart';
import 'flare_icon.dart';
import 'flare_overlay.dart';
import 'flare_section_title.dart';
import 'icon_control.dart';

enum FlareServiceAction { pin, unpin, moveUp, moveDown, hide, restore }

/// All reachable services, independently of the directory's current filter.
/// Edits are intents. Only the updated projection from the host changes rows.
class FlareServiceManagement extends StatefulWidget {
  const FlareServiceManagement({
    super.key,
    required this.services,
    required this.onAction,
    this.busy = false,
    this.error,
  });

  final FlareMeServices services;
  final void Function(FlareServiceAction action, String id) onAction;
  final bool busy;
  final String? error;

  @override
  State<FlareServiceManagement> createState() => _FlareServiceManagementState();
}

class _FlareServiceManagementState extends State<FlareServiceManagement> {
  String? _limitId;
  final _limitNotice = GlobalKey();
  // A pin moves between different parents. Keep its controls and star alive.
  final _rows = <String, GlobalKey>{};
  bool _swap = false;

  @override
  void didUpdateWidget(FlareServiceManagement oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services == widget.services) return;
    _limitId = null;
    final before = oldWidget.services.items;
    final after = widget.services.items;
    final visible = {
      for (final item in widget.services.catalog) item.key,
      for (final item in widget.services.hidden) item.key,
    };
    _rows.removeWhere((id, _) => !visible.contains(id));
    if (before.length != after.length) {
      _swap = false;
      return;
    }
    final changed = [
      for (var i = 0; i < before.length; i++)
        if (before[i].key != after[i].key) i,
    ];
    if (changed.isEmpty) return;
    _swap = false;
    if (changed.length != 2 || changed.last != changed.first + 1) return;
    final a = before[changed.first].key;
    final b = before[changed.last].key;
    if (after[changed.first].key != b || after[changed.last].key != a) return;
    final first = _rows[a]?.currentContext?.findRenderObject();
    final second = _rows[b]?.currentContext?.findRenderObject();
    _swap =
        first is RenderBox &&
        second is RenderBox &&
        first.hasSize &&
        second.hasSize &&
        first.size.height == second.size.height;
  }

  void _send(FlareServiceAction action, String id) {
    if (widget.busy) return;
    if (action == FlareServiceAction.pin &&
        widget.services.items.length >= FlareMeServices.maxTiles) {
      setState(() => _limitId = id);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final notice = _limitNotice.currentContext;
        if (notice != null) {
          Scrollable.ensureVisible(
            notice,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            duration: flareReduceMotion(notice)
                ? Duration.zero
                : FlareMotion.fast,
          );
        }
      });
      return;
    }
    if (_limitId != null) setState(() => _limitId = null);
    widget.onAction(action, id);
  }

  @override
  Widget build(BuildContext context) {
    final copy = FlareAppStrings.of(context);
    final services = widget.services;
    final pins = services.items;
    final pinned = pins.map((item) => item.key).toSet();
    Widget row(FlareSettingsItem item, {int? index, bool hidden = false}) =>
        KeyedSubtree(
          key: _rows.putIfAbsent(item.key, () => GlobalKey()),
          child: _ServiceRow(
            key: ValueKey(item.key),
            item: item,
            category: services.groupFor(item).label(copy),
            index: index,
            count: pins.length,
            hidden: hidden,
            busy: widget.busy,
            onAction: (action) => _send(action, item.key),
          ),
        );

    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FlareSettingsNotice(copy.meServiceManageHint),
          if (widget.error case final error?)
            Semantics(liveRegion: true, child: FlareSettingsNotice(error)),
          Semantics(
            header: true,
            label: copy.meServicePinnedCountLabel(count: pins.length),
            excludeSemantics: true,
            child: FlareSectionTitle(
              copy.meServicePinnedCount(count: pins.length),
            ),
          ),
          for (var i = 0; i < pins.length; i++)
            _movingRow(pins[i].key, i, row(pins[i], index: i)),
          const FlareSectionBand(),
          FlareSectionTitle(copy.meServiceOthers),
          for (final item in services.catalog)
            if (!pinned.contains(item.key)) ...[
              row(item),
              if (_limitId == item.key &&
                  pins.length >= FlareMeServices.maxTiles)
                Semantics(
                  key: _limitNotice,
                  liveRegion: true,
                  child: FlareSettingsNotice(copy.meServicePinLimit),
                ),
            ],
          if (services.hidden.isNotEmpty) ...[
            const FlareSectionBand(),
            FlareSectionTitle(copy.meServiceHidden),
            for (final item in services.hidden) row(item, hidden: true),
          ],
        ],
      ),
    );
  }

  // A stable key keeps the same row and its keyboard focus during a swap.
  Widget _movingRow(String id, int index, Widget child) {
    final position = index.toDouble();
    final reduced =
        flareReduceMotion(context) || !TickerMode.valuesOf(context).enabled;
    final still = !_swap || reduced;
    return KeyedSubtree(
      key: ValueKey(id),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(reduced),
        duration: still ? Duration.zero : FlareMotion.fast,
        curve: FlareMotion.fastCurve,
        tween: Tween(begin: position, end: position),
        builder: (_, value, row) => FractionalTranslation(
          translation: Offset(0, still ? 0 : value - position),
          child: row,
        ),
        child: child,
      ),
    );
  }
}

class _ServiceRow extends StatefulWidget {
  const _ServiceRow({
    super.key,
    required this.item,
    required this.category,
    required this.index,
    required this.count,
    required this.hidden,
    required this.busy,
    required this.onAction,
  });

  final FlareSettingsItem item;
  final String category;
  final int? index;
  final int count;
  final bool hidden;
  final bool busy;
  final ValueChanged<FlareServiceAction> onAction;

  @override
  State<_ServiceRow> createState() => _ServiceRowState();
}

class _ServiceRowState extends State<_ServiceRow> {
  final _up = FocusNode();
  final _down = FocusNode();
  FlareServiceAction? _moving;

  bool get _canUp => widget.index != null && widget.index! > 0;
  bool get _canDown => widget.index != null && widget.index! < widget.count - 1;

  void _move(FlareServiceAction action) {
    _moving = action;
    widget.onAction(action);
  }

  @override
  void didUpdateWidget(_ServiceRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_moving == null || widget.busy) return;
    final up = _moving == FlareServiceAction.moveUp;
    _moving = null;
    // At a boundary the triggering arrow disappears. Keep focus in the row.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || (!_canUp && !_canDown)) return;
      (_canUp && (up || !_canDown) ? _up : _down).requestFocus();
    });
  }

  @override
  void dispose() {
    _up.dispose();
    _down.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = FlareAppStrings.of(context);
    final label = widget.item.label;
    final pinned = widget.index != null;
    final hidden = widget.hidden;
    final colors = FlareColors.of(context);
    return Container(
      constraints: const BoxConstraints(
        minHeight: FlareSizes.componentListRowMinHeight,
      ),
      padding: EdgeInsetsDirectional.fromSTEB(
        hidden ? flarePageInset : FlareSizes.spacingXs,
        FlareSizes.spacingXs,
        FlareSizes.spacingSm,
        FlareSizes.spacingXs,
      ),
      child: Row(
        children: [
          if (!hidden)
            _icon(
              label: pinned
                  ? copy.meServiceUnpin(name: label)
                  : copy.meServicePin(name: label),
              selected: pinned,
              onTap: () => widget.onAction(
                pinned ? FlareServiceAction.unpin : FlareServiceAction.pin,
              ),
              child: FlareContentTransition(
                changeKey: pinned,
                motion: FlareContentMotion.peer,
                child: FlareIcon.themed(
                  'star',
                  filled: pinned,
                  size: FlareSizes.iconSizeMd,
                  color: pinned ? colors.primaryText : colors.textSecondary,
                ),
              ),
            ),
          Expanded(child: _name(copy, colors)),
          if (_canUp)
            _icon(
              label: copy.meServiceMoveUpLabel(name: label),
              node: _up,
              onTap: () => _move(FlareServiceAction.moveUp),
              child: const RotatedBox(
                quarterTurns: 2,
                child: FlareIcon('arrow-down'),
              ),
            ),
          if (_canDown)
            _icon(
              label: copy.meServiceMoveDownLabel(name: label),
              node: _down,
              onTap: () => _move(FlareServiceAction.moveDown),
              child: const FlareIcon('arrow-down'),
            ),
          FlareButton(
            variant: FlareButtonVariant.text,
            appearance: FlareButtonAppearance.text,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingXs,
            ),
            maintainTouchTarget: true,
            disabled: widget.busy,
            onPressed: () => widget.onAction(
              hidden ? FlareServiceAction.restore : FlareServiceAction.hide,
            ),
            child: Text(
              hidden ? copy.meServiceRestore : copy.meServiceHide,
              semanticsLabel: hidden
                  ? copy.meServiceRestoreLabel(name: label)
                  : copy.meServiceHideLabel(name: label),
            ),
          ),
        ],
      ),
    );
  }

  Widget _name(FlareAppStrings copy, FlareColors colors) => Semantics(
    container: true,
    customSemanticsActions: {
      if (!widget.busy && _canUp)
        CustomSemanticsAction(label: copy.meServiceMoveUp): () =>
            _move(FlareServiceAction.moveUp),
      if (!widget.busy && _canDown)
        CustomSemanticsAction(label: copy.meServiceMoveDown): () =>
            _move(FlareServiceAction.moveDown),
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.item.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: FlareSizes.fontSizeXl,
          ),
        ),
        Text(
          widget.category,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: FlareSizes.fontSizeMd,
          ),
        ),
      ],
    ),
  );

  Widget _icon({
    required String label,
    required VoidCallback onTap,
    required Widget child,
    FocusNode? node,
    bool? selected,
  }) => FlareIconControl(
    key: ValueKey(node ?? 'star'),
    label: label,
    selected: selected,
    focusNode: node,
    enabled: !widget.busy,
    minWidth: FlareSizes.touchTargetMin,
    minHeight: FlareSizes.touchTargetMin,
    onTap: onTap,
    child: Builder(
      builder: (context) => Container(
        alignment: Alignment.center,
        width: FlareSizes.touchTargetMin,
        height: FlareSizes.touchTargetMin,
        decoration: Focus.of(context).hasFocus
            ? BoxDecoration(
                border: Border.all(
                  color: FlareColors.of(context).borderSelected,
                ),
                borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
              )
            : null,
        child: child,
      ),
    ),
  );
}
