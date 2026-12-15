import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'flare_icon.dart';
import 'flare_bottom_sheet.dart';
import 'flare_overlay.dart';
import 'flare_route_scope.dart';

part 'flare_action_menu_launcher.dart';
part 'flare_action_menu_layout.dart';
part 'flare_action_menu_row.dart';

/// One entry of a [FlareActionMenu], in the kit's action vocabulary — the
/// fields `FlareConversationHeaderAction` carries — so a header action and a
/// host's own menu entry describe themselves the same way.
/// Spec: General/ActionMenu (`FlareActionItem`).
@immutable
class FlareActionItem {
  const FlareActionItem({
    required this.id,
    required this.label,
    this.icon,
    this.group,
    this.visible = true,
    this.enabled = true,
    this.badge,
    this.accessibilityLabel,
    this.disabledReason,
    this.pressed,
    this.danger = false,
    this.submenu = false,
  });

  /// Stable id, reported when the item is selected.
  final String id;
  final String label;

  /// A semantic kit icon name (`search`, `share`, `delete` …), resolved through
  /// the same map as `FlareConversationHeaderAction.icon`. A name the map does
  /// not know draws no glyph.
  final String? icon;

  /// A separator is drawn where the group changes; hosts put destructive items
  /// in a group of their own.
  final String? group;

  /// False leaves the item out entirely, before grouping.
  final bool visible;

  /// False draws the item and announces it disabled; it never reports.
  final bool enabled;

  /// Compact trailing text, such as a count.
  final String? badge;

  /// Replaces [label] as the item's accessible name.
  final String? accessibilityLabel;

  /// Why a disabled item is disabled: its second line, read with it.
  final String? disabledReason;

  /// Non-null makes the item checkable: a trailing check when true, and the
  /// checked state exposed to assistive technology.
  final bool? pressed;

  /// Destructive: the label and icon use the error text colour.
  final bool danger;

  /// Selecting it opens a second panel (the message menu's reactions row): a
  /// trailing chevron says so.
  final bool submenu;

  @override
  bool operator ==(Object other) =>
      other is FlareActionItem &&
      other.id == id &&
      other.label == label &&
      other.icon == icon &&
      other.group == group &&
      other.visible == visible &&
      other.enabled == enabled &&
      other.badge == badge &&
      other.accessibilityLabel == accessibilityLabel &&
      other.disabledReason == disabledReason &&
      other.pressed == pressed &&
      other.danger == danger &&
      other.submenu == submenu;

  @override
  int get hashCode => Object.hash(
    id,
    label,
    icon,
    group,
    visible,
    enabled,
    badge,
    accessibilityLabel,
    disabledReason,
    pressed,
    danger,
    submenu,
  );
}

/// How a [FlareActionMenu] appears. [auto] is the kit bottom sheet, titled with
/// the menu's label, where the platform presents contextual layers as sheets
/// (`FlarePlatformCapabilities.bottomSheet`, phone form factors), and a menu
/// anchored to its trigger everywhere else. Without an installed platform
/// adapter, `FlarePlatformCapabilities.detect` decides from the window width.
enum FlareActionMenuPresentation { auto, anchored, sheet }

/// How an anchored [FlareActionMenu] draws its rows.
///
/// * [standard]: the trigger menu (rows 40, 20 glyphs).
/// * [context]: what a secondary click opens (prototype `.ux-context`): a
///   12-rounded box with 5 inset and 33-high rows with 16 glyphs. A menu
///   opened at a point takes it unless told otherwise.
/// * [launcher]: the anchored ＋ menu. The widget follows the trigger and
///   its live items, with 48-high phone rows or 42-high rail rows. Tap to
///   open or slide from the key to a row. Releasing outside cancels.
enum FlareActionMenuStyle { standard, context, launcher }

/// A small menu of actions — the "new", "add" and "more" menus of an IM app.
/// One item model, one grouping rule and one selection rule on every platform
/// (spec General/ActionMenu):
///
/// * host order is kept; a separator opens each new [FlareActionItem.group];
/// * selecting an enabled item closes the menu first, then reports its id; a
///   disabled item is shown and announced, and never reports;
/// * the menu is named by [label] and opens with focus on its first enabled
///   item; the arrow keys move between enabled items (Home and End jump);
///   Escape, system back or a tap outside close it and focus returns to the
///   trigger;
/// * a menu with no visible item never opens.
///
/// [builder] draws the trigger and wires `open` to it; code that opens a menu
/// on its own uses [show].
class FlareActionMenu extends StatefulWidget {
  const FlareActionMenu({
    super.key,
    required this.items,
    required this.label,
    required this.onSelected,
    required this.builder,
    this.presentation = FlareActionMenuPresentation.auto,
    this.style,
  }) : _rail = false,
       _triggerFocus = null;

  /// A launcher beside a navigation rail key. [triggerFocus] lets the shell
  /// focus and activate the same trigger with a keyboard shortcut.
  const FlareActionMenu.rail({
    super.key,
    required this.items,
    required this.label,
    required this.onSelected,
    required this.builder,
    FocusNode? triggerFocus,
  }) : presentation = FlareActionMenuPresentation.anchored,
       style = FlareActionMenuStyle.launcher,
       _rail = true,
       _triggerFocus = triggerFocus;

  final bool _rail;
  final FocusNode? _triggerFocus;

  final List<FlareActionItem> items;

  /// The menu's accessible name, and the sheet title on phones.
  final String label;

  /// Receives the selected item's id once the menu has closed.
  final ValueChanged<String> onSelected;

  /// Builds the trigger; call `open` from its onPressed.
  final Widget Function(BuildContext context, VoidCallback open) builder;

  final FlareActionMenuPresentation presentation;

  /// The rows' look ([FlareActionMenuStyle]); [show] picks it when null.
  final FlareActionMenuStyle? style;

  /// Whether the menu whose trigger [context] sits under is open: a
  /// [FlareIconButton] trigger draws its active state from it (Vue's trigger
  /// `active` while the menu is open).
  static bool isOpenOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ActionMenuOpen>()?.open ??
      false;

  @override
  State<FlareActionMenu> createState() => _FlareActionMenuState();

  /// Presents the menu and completes with the selected id, or null when dismissed.
  /// `anchor` is the trigger's global rect (anchored) and is ignored for a sheet.
  ///
  /// Without an `anchor` the menu anchors to [context]'s own box. When no item
  /// is visible nothing is shown and the future completes with null at once.
  ///
  /// The menu opens with [items]. Without [updates] those are its items until
  /// it closes. With [updates] the open menu follows it: each new list
  /// replaces the items in place, so the menu neither closes nor moves, and
  /// keyboard focus stays on the item it was on while that item is still
  /// there. A list with no visible item closes the menu, as a dismissal does.
  ///
  /// [width] fixes an anchored menu's width (grown with the text scale) in
  /// place of the 8em–20em range its labels pick.
  ///
  /// [style] draws the rows; when null a menu at a point (a zero-size
  /// `anchor`) is a [FlareActionMenuStyle.context] menu and any other a
  /// [FlareActionMenuStyle.standard] one.
  ///
  /// A sheet carries a page-like head: the [label] in 24/600 with a close ✕
  /// over a hairline, and 57-high rows with 20 glyphs and 16px labels.
  /// Revoking [scope] dismisses only menus belonging to that owner.
  static Future<String?> show(
    BuildContext context, {
    required List<FlareActionItem> items,
    required String label,
    Rect? anchor,
    FlareActionMenuPresentation presentation = FlareActionMenuPresentation.auto,
    ValueListenable<List<FlareActionItem>>? updates,
    FlareRouteScope? scope,
    double? width,
    FlareActionMenuStyle? style,
  }) {
    final look =
        style ??
        (anchor != null && anchor.isEmpty
            ? FlareActionMenuStyle.context
            : FlareActionMenuStyle.standard);
    List<FlareActionItem> visibleOf(List<FlareActionItem> all) => [
      for (final item in all)
        if (item.visible) item,
    ];
    final visible = visibleOf(items);
    if (visible.isEmpty) return Future<String?>.value();
    // The items the panel draws now: the opening list, then each update.
    Widget live(Widget Function(List<FlareActionItem> items) panel) =>
        updates == null
        ? panel(visible)
        : ValueListenableBuilder<List<FlareActionItem>>(
            valueListenable: updates,
            builder: (_, all, _) => panel(visibleOf(all)),
          );
    final capabilities = flareCapabilitiesOf(context);
    final sheet = _presentsSheet(context, presentation);
    final themed = _themeOf(context);
    // Opened from a key (Enter or Space on the trigger): the first item's
    // focus is drawn at once. Opened by a click it is drawn from the first key
    // press, as a browser's :focus-visible would.
    final byKeyboard = HardwareKeyboard.instance.logicalKeysPressed.isNotEmpty;
    if (sheet) {
      // The menu already chose the sheet from its own presentation rule, so
      // the sheet must not re-resolve itself into a centered Modal.
      return FlareBottomSheet.show<String>(
        context,
        scope: scope,
        title: label,
        head: true,
        presentation: FlareSheetPresentation.sheet,
        builder: (_) => themed(
          live(
            (items) => _ActionMenuPanel(
              items: items,
              label: label,
              sheet: true,
              touch: true,
              byKeyboard: byKeyboard,
              style: look,
            ),
          ),
        ),
      );
    }
    return _presentPanel<String>(
      context,
      menu: true,
      anchor: anchor,
      builder: (route) {
        final panel = live(
          (items) => _ActionMenuPanel(
            items: items,
            label: label,
            sheet: false,
            touch: capabilities.pointer != FlarePointerKind.fine,
            byKeyboard: byKeyboard,
            width: width,
            style: look,
          ),
        );
        return scope?.guard(route, panel) ?? panel;
      },
    );
  }

  /// Presents [builder]'s own panel where an anchored menu opens — the same
  /// placement, dismissal (a tap outside, Escape through the panel, system
  /// back) and focus scope — and completes with what the panel pops. Without
  /// an [anchor] the panel anchors to [context]'s own box. With a [size] the
  /// kit frames the content in its raised panel (radius xl, hairline, soft
  /// shadow), as the desktop search panel is drawn; without one the content
  /// draws its own surface.
  static Future<T?> showPanel<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    Rect? anchor,
    Size? size,
  }) => _presentPanel<T>(
    context,
    menu: false,
    builder: builder,
    anchor: anchor,
    size: size,
  );

  static Future<T?> _presentPanel<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required bool menu,
    Rect? anchor,
    Size? size,
  }) {
    final navigator = Navigator.of(context);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final themed = _themeOf(context);
    return navigator.push<T>(
      _ActionMenuRoute<T>(
        menu: menu,
        anchor: _overlayRect(navigator, anchor ?? _globalRect(context)),
        barrierLabel: FlareStrings.of(context).close,
        reduceMotion: flareReduceMotion(context),
        builder: (routeContext) => themes.wrap(
          themed(
            size == null
                ? builder(routeContext)
                : _FramedPanel(size: size, child: builder(routeContext)),
          ),
        ),
      ),
    );
  }

  /// Routes are built under the navigator, above any FlareTheme the trigger
  /// sits in: this carries it over so a menu keeps the trigger's brand and
  /// mode.
  static Widget Function(Widget) _themeOf(BuildContext context) {
    final flareTheme = FlareTheme.maybeOf(context);
    return (child) => flareTheme == null
        ? child
        : FlareTheme(
            brand: flareTheme.brand,
            mode: flareTheme.mode,
            colors: flareTheme.colors,
            darkColors: flareTheme.darkColors,
            child: child,
          );
  }

  static Rect? _globalRect(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Whether [presentation] shows as a sheet under [context].
  static bool _presentsSheet(
    BuildContext context,
    FlareActionMenuPresentation presentation,
  ) => switch (presentation) {
    FlareActionMenuPresentation.sheet => true,
    FlareActionMenuPresentation.anchored => false,
    FlareActionMenuPresentation.auto => flareCapabilitiesOf(
      context,
    ).bottomSheet,
  };

  /// [global] in the coordinate space of the overlay the menu route draws in.
  static Rect? _overlayRect(NavigatorState navigator, Rect? global) {
    if (global == null) return null;
    final overlay = navigator.overlay?.context.findRenderObject();
    if (overlay is! RenderBox || !overlay.hasSize) return global;
    return Rect.fromPoints(
      overlay.globalToLocal(global.topLeft),
      overlay.globalToLocal(global.bottomRight),
    );
  }
}

class _FlareActionMenuState extends State<FlareActionMenu> {
  bool _open = false;
  FlareRouteScope? _scope;

  @override
  void dispose() {
    _scope?.revoke();
    super.dispose();
  }

  Future<void> _show() async {
    // A sheet's scrim covers its key, so only an anchored menu marks the key
    // open (R11, D9).
    final anchored = !FlareActionMenu._presentsSheet(
      context,
      widget.presentation,
    );
    if (anchored) setState(() => _open = true);
    try {
      final id = await FlareActionMenu.show(
        context,
        scope: _scope ??= FlareRouteScope(),
        items: widget.items,
        label: widget.label,
        anchor: FlareActionMenu._globalRect(context),
        presentation: widget.presentation,
        style: widget.style,
      );
      // The trigger may have rebuilt while the menu was open: report to the
      // handler it has now.
      if (id != null && mounted) widget.onSelected(id);
    } finally {
      if (anchored && mounted) setState(() => _open = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.style == FlareActionMenuStyle.launcher &&
        !FlareActionMenu._presentsSheet(context, widget.presentation)) {
      return _MenuLauncher(menu: widget);
    }
    return _ActionMenuOpen(open: _open, child: widget.builder(context, _show));
  }
}

class _ActionMenuOpen extends InheritedWidget {
  const _ActionMenuOpen({required this.open, required super.child});
  final bool open;
  @override
  bool updateShouldNotify(_ActionMenuOpen old) => old.open != open;
}

/// The drawn menu, shared by both presentations: a named menu whose enabled
/// items take focus in turn, with a separator where the group changes.
class _ActionMenuPanel extends StatefulWidget {
  const _ActionMenuPanel({
    super.key,
    required this.items,
    required this.label,
    required this.sheet,
    required this.touch,
    required this.byKeyboard,
    required this.style,
    this.width,
    this.onClose,
    this.sliding = false,
  });

  final ValueChanged<String?>? onClose;
  final bool sliding;

  /// The visible items, in host order; a menu that follows its host's
  /// updates is given a new list in place.
  final List<FlareActionItem> items;
  final String label;
  final bool sheet;

  /// Rows take the full touch target (always in a sheet).
  final bool touch;

  /// The menu was opened from a key, so focus is drawn from the start.
  final bool byKeyboard;

  /// A fixed width (before text scaling) in place of the 8em–20em range.
  final double? width;
  final FlareActionMenuStyle style;

  @override
  State<_ActionMenuPanel> createState() => _ActionMenuPanelState();
}

class _ActionMenuPanelState extends State<_ActionMenuPanel> {
  /// Whether focus is drawn: from a keyboard open, or the first key press.
  late bool _keyboard = widget.byKeyboard;

  /// One focus node per item id, so an item that stays across an update keeps
  /// its node, and with it keyboard focus.
  final Map<String, FocusNode> _nodes = {};

  @override
  void initState() {
    super.initState();
    _syncNodes();
  }

  @override
  void didUpdateWidget(_ActionMenuPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final lostFocus = _nodes.entries.any(
      (entry) =>
          entry.value.hasPrimaryFocus &&
          !widget.items.any((item) => item.id == entry.key && item.enabled),
    );
    _syncNodes();
    if (lostFocus) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.isCurrentOf(context) != false) {
          _jump(first: true);
        }
      });
    }
    if (widget.items.isEmpty && oldWidget.items.isNotEmpty) {
      // Dismiss only this menu, even when another route covers it.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.items.isNotEmpty) return;
        if (widget.onClose != null) return _dismiss();
        final route = ModalRoute.of(context)!;
        if (!route.isActive) return;
        final navigator = route.navigator!;
        route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
      });
    }
  }

  void _syncNodes() {
    final ids = {for (final item in widget.items) item.id};
    final gone = [
      for (final entry in _nodes.entries)
        if (!ids.contains(entry.key)) entry.value,
    ];
    _nodes.removeWhere((id, _) => !ids.contains(id));
    // The rows that held these nodes leave the tree in this frame's build.
    if (gone.isNotEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        for (final node in gone) {
          node.dispose();
        }
      });
    }
    for (final item in widget.items) {
      _nodes.putIfAbsent(
          item.id,
          () => FocusNode(debugLabel: 'FlareActionMenu ${item.id}'),
        )
        ..canRequestFocus = item.enabled
        ..skipTraversal = !item.enabled;
    }
  }

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  FocusNode _nodeAt(int index) => _nodes[widget.items[index].id]!;

  List<int> get _enabled => [
    for (var i = 0; i < widget.items.length; i++)
      if (widget.items[i].enabled) i,
  ];

  void _focus(int index, {required bool forward}) {
    final node = _nodeAt(index);
    node.requestFocus();
    final itemContext = node.context;
    if (itemContext == null) return;
    // The launcher overlay inherits the rail's scrollable. Only move the
    // viewport containing these rows, never the source list or rail.
    Scrollable.of(itemContext).position.ensureVisible(
      itemContext.findRenderObject()!,
      alignmentPolicy: forward
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  void _step(int delta) {
    final enabled = _enabled;
    if (enabled.isEmpty) return;
    final at = enabled.indexWhere((index) => _nodeAt(index).hasPrimaryFocus);
    final next = at < 0
        ? (delta > 0 ? 0 : enabled.length - 1)
        : (at + delta) % enabled.length;
    _focus(enabled[next], forward: next > at);
  }

  void _jump({required bool first}) {
    final enabled = _enabled;
    if (enabled.isEmpty) return;
    _focus(first ? enabled.first : enabled.last, forward: !first);
  }

  void _select(FlareActionItem item) {
    // A disabled item never reports; a menu already closing takes no second pick.
    if (!item.enabled || ModalRoute.isCurrentOf(context) == false) return;
    if (widget.onClose case final close?) {
      close(item.id);
    } else {
      Navigator.of(context).pop(item.id);
    }
  }

  void _dismiss() {
    if (widget.onClose case final close?) {
      close(null);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  String? _aim;

  // Evaluate actual row boxes, including wrapped labels, skipped rows and
  // scrolling. Offscreen portions of rows cannot receive the release.
  String? hitItem(Offset point) {
    if (FlareActionMenu._globalRect(context)?.contains(point) != true) {
      return null;
    }
    for (final item in widget.items) {
      final row = _nodes[item.id]?.context;
      if (item.enabled &&
          row != null &&
          FlareActionMenu._globalRect(row)?.contains(point) == true) {
        return item.id;
      }
    }
    return null;
  }

  void aimAt(Offset point) {
    final id = hitItem(point);
    if (_aim != id) setState(() => _aim = id);
  }

  List<Widget> _rows() {
    final items = widget.items;
    final iconColumn = items.any((item) => flareActionIcon(item.icon) != null);
    final firstEnabled = items.indexWhere((item) => item.enabled);
    final entries = <Widget>[];
    String? group;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item.group != null && item.group != group) {
        if (entries.isNotEmpty) {
          entries.add(
            _ActionMenuSeparator(sheet: widget.sheet, style: widget.style),
          );
        }
        group = item.group;
      }
      entries.add(
        _ActionMenuRow(
          // An update keeps each row's hover and press with its item.
          key: ValueKey(item.id),
          item: item,
          focusNode: _nodeAt(i),
          autofocus: i == firstEnabled,
          iconColumn: iconColumn,
          sheet: widget.sheet,
          touch: widget.touch,
          style: widget.style,
          showFocus: _keyboard,
          sliding: widget.sliding,
          aimed: item.id == _aim,
          onSelect: () => _select(item),
        ),
      );
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final menu = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.home): () =>
            _jump(first: true),
        const SingleActivator(LogicalKeyboardKey.end): () =>
            _jump(first: false),
        const SingleActivator(LogicalKeyboardKey.escape): _dismiss,
      },
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        // Sees every key an item receives, before the bindings above act on it.
        onKeyEvent: (_, event) {
          if (!_keyboard && event is KeyDownEvent) {
            setState(() => _keyboard = true);
          }
          return KeyEventResult.ignored;
        },
        child: Semantics(
          container: true,
          role: SemanticsRole.menu,
          onDismiss: widget.onClose == null ? null : _dismiss,
          // A sheet already scopes and names its route with its title.
          scopesRoute: widget.sheet ? null : true,
          namesRoute: widget.sheet ? null : true,
          explicitChildNodes: true,
          label: widget.label,
          child: SingleChildScrollView(
            padding: widget.sheet
                ? const EdgeInsets.only(bottom: FlareSizes.spacingLg)
                : EdgeInsets.all(switch (widget.style) {
                    FlareActionMenuStyle.standard => FlareSizes.spacingXs,
                    FlareActionMenuStyle.context => 5,
                    FlareActionMenuStyle.launcher => FlareSizes.spacing2xs,
                  }),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _rows(),
            ),
          ),
        ),
      ),
    );
    if (widget.sheet) return menu;
    final radius = BorderRadius.circular(switch (widget.style) {
      FlareActionMenuStyle.standard => FlareSizes.radiusLg,
      FlareActionMenuStyle.context => FlareSizes.radiusCard,
      FlareActionMenuStyle.launcher => FlareSizes.radiusXl,
    });
    // Fit content between 8em and 20em unless the caller set a width.
    final em = MediaQuery.textScalerOf(context).scale(FlareSizes.fontSizeLg);
    final width = widget.width;
    return ConstrainedBox(
      // 内容定宽，只夹住两头。8em/20em = 14px 基准下的 112/280，与 Android / iOS / Vue
      // 同一组数；原来的 12em/22em 让两三个两字动作也撑出半屏宽。
      constraints: width == null
          ? BoxConstraints(minWidth: 8 * em, maxWidth: 20 * em)
          : BoxConstraints.tightFor(
              width: MediaQuery.textScalerOf(context).scale(width),
            ),
      child: IntrinsicWidth(
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: widget.style == FlareActionMenuStyle.launcher
                  ? colors.bgPrimary
                  : colors.bgElevated,
              border: Border.all(color: colors.borderPrimary),
              borderRadius: radius,
              boxShadow: _menuShadow(
                widget.style,
                _brightnessOf(context),
                widget.touch,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(
                widget.style == FlareActionMenuStyle.launcher ? 1 : 0,
              ),
              child: ClipRRect(borderRadius: radius, child: menu),
            ),
          ),
        ),
      ),
    );
  }

  /// The brightness [FlareColors.of] resolves for [context].
  static Brightness _brightnessOf(BuildContext context) {
    final mode = FlareTheme.maybeOf(context)?.mode ?? FlareThemeMode.system;
    return flareThemeIsDark(mode, systemDark: flareSystemDark(context))
        ? Brightness.dark
        : Brightness.light;
  }
}
