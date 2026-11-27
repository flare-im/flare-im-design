part of 'application_composition.dart';

class FlareAdaptiveNavigation extends StatelessWidget {
  const FlareAdaptiveNavigation({
    super.key,
    required this.groups,
    required this.activeId,
    required this.responsiveMode,
    this.presentation,
    this.onNavigate,
    this.label,
    this.identity,
    this.actions = const [],
  });
  final List<FlareNavigationGroup> groups;
  final String activeId;
  final FlareApplicationResponsiveMode responsiveMode;
  final FlareNavigationPresentation? presentation;
  final ValueChanged<String>? onNavigate;
  final String? label;
  final FlareNavigationIdentity? identity;
  final List<FlareNavigationItem> actions;

  List<FlareNavigationItem> get _items => groups
      .expand((group) => group.items)
      .where((item) => item.visible)
      .toList(growable: false);
  int get _selectedIndex {
    final index = _items.indexWhere((item) => item.id == activeId);
    return index < 0 ? 0 : index;
  }

  Widget _icon(FlareNavigationItem item) {
    final badge = item.badge;
    final icon = Icon(
      flareIconGlyph(item.icon),
      semanticLabel: item.accessibilityLabel ?? item.label,
    );
    if (badge == null) return icon;
    final text = badge.kind == FlareNavigationBadgeKind.dot
        ? null
        : badge.kind == FlareNavigationBadgeKind.mention
        ? (badge.label ?? '@')
        : flareCountBadgeText(badge.count, more: badge.more);
    return Badge(label: text == null ? null : Text(text), child: icon);
  }

  Widget _railIcon(
    BuildContext context,
    FlareNavigationItem item, {
    double size = FlareSizes.iconSizeLg,
  }) {
    final colors = FlareColors.of(context);
    final badge = item.badge;
    final badgeText = switch (badge?.kind) {
      FlareNavigationBadgeKind.count => flareCountBadgeText(
        badge?.count,
        more: badge?.more ?? false,
      ),
      FlareNavigationBadgeKind.mention => badge?.label ?? '@',
      _ => null,
    };
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(child: Icon(flareIconGlyph(item.icon), size: size)),
          if (badge != null)
            PositionedDirectional(
              top: badge.kind == FlareNavigationBadgeKind.dot ? -2 : -7,
              end: badge.kind == FlareNavigationBadgeKind.dot ? -4 : -11,
              child: Container(
                constraints: BoxConstraints(
                  minWidth: badge.kind == FlareNavigationBadgeKind.dot ? 8 : 16,
                ),
                height: badge.kind == FlareNavigationBadgeKind.dot ? 8 : 16,
                padding: badge.kind == FlareNavigationBadgeKind.dot
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badge.kind == FlareNavigationBadgeKind.mention
                      ? colors.important
                      : colors.errorText,
                  borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
                ),
                child: badgeText == null
                    ? null
                    : Text(
                        badgeText,
                        style: TextStyle(
                          color: colors.messageOutgoingForeground,
                          fontSize: FlareSizes.fontSize2xs,
                          height: 1,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _railDestination(BuildContext context, FlareNavigationItem item) {
    final colors = FlareColors.of(context);
    final active = item.id == activeId;
    final foreground = active ? colors.primaryText : colors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
      child: Semantics(
        selected: active,
        button: true,
        label: item.accessibilityLabel ?? item.label,
        child: Tooltip(
          message: item.label,
          child: Material(
            color: active ? colors.bgSelected : Colors.transparent,
            borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
            child: InkWell(
              borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
              onTap: item.disabled ? null : () => onNavigate?.call(item.id),
              child: SizedBox(
                width: FlareSizes.navigationRailWidth - FlareSizes.spacingSm,
                height: 60,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconTheme(
                      data: IconThemeData(color: foreground),
                      child: _railIcon(context, item),
                    ),
                    const SizedBox(height: FlareSizes.spacingXs),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: FlareSizes.fontSizeSm,
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w400,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _railActionButton(
    BuildContext context,
    FlareNavigationItem item,
    VoidCallback? onPressed,
  ) {
    final colors = FlareColors.of(context);
    return Semantics(
      button: true,
      label: item.accessibilityLabel ?? item.label,
      child: Tooltip(
        message: item.label,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
          child: InkWell(
            borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
            onTap: item.disabled ? null : onPressed,
            child: SizedBox(
              width: FlareSizes.touchTarget,
              height: FlareSizes.touchTarget,
              child: IconTheme(
                data: IconThemeData(color: colors.textSecondary),
                child: Center(
                  child: _railIcon(context, item, size: FlareSizes.iconSizeMd),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _railAction(BuildContext context, FlareNavigationItem item) {
    final menu =
        item.menu?.where((entry) => entry.visible).toList() ??
        const <FlareActionItem>[];
    if (menu.isEmpty) {
      return _railActionButton(context, item, () => onNavigate?.call(item.id));
    }
    return FlareActionMenu(
      items: menu,
      label: item.label,
      presentation: FlareActionMenuPresentation.anchored,
      onSelected: (id) => onNavigate?.call(id),
      builder: (context, open) => _railActionButton(context, item, open),
    );
  }

  Widget _rail(BuildContext context) {
    final colors = FlareColors.of(context);
    final visibleActions = actions.where((item) => item.visible).toList();
    final showLeading = identity != null || visibleActions.isNotEmpty;
    return Semantics(
      container: true,
      label: label,
      child: Material(
        color: colors.bgSecondary,
        child: SizedBox(
          width: FlareSizes.navigationRailWidth,
          // A rail inside a Row otherwise shrink-wraps its scroll content and the Row
          // vertically centres that shorter box. On tall desktop windows this leaves a
          // large bgPrimary band above the avatar. Fill the shell height so identity,
          // actions and the rail surface all start at the same top edge as Web.
          height: double.infinity,
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              FlareSizes.spacingXs,
              FlareSizes.spacingLg,
              FlareSizes.spacingXs,
              FlareSizes.spacingMd,
            ),
            child: Column(
              children: [
                if (showLeading) ...[
                  if (identity case final identity?)
                    Semantics(
                      button: true,
                      label:
                          identity.accessibilityLabel ?? identity.displayName,
                      child: ExcludeSemantics(
                        child: FlareAvatar(
                          userId: identity.userId,
                          displayName: identity.displayName,
                          avatarUrl: identity.avatarUrl,
                          size: FlareSizes.avatarSize,
                          onTap: () => onNavigate?.call('profile'),
                        ),
                      ),
                    ),
                  for (final action in visibleActions) ...[
                    const SizedBox(height: FlareSizes.spacingSm),
                    _railAction(context, action),
                  ],
                  const SizedBox(height: FlareSizes.spacingMd),
                  Divider(height: 1, color: colors.borderPrimary),
                  const SizedBox(height: FlareSizes.spacingMd),
                ],
                for (final group in groups)
                  for (final item in group.items)
                    if (item.visible) _railDestination(context, item),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final mode = presentation ?? flareNavigationPresentation(responsiveMode);
    if (mode == FlareNavigationPresentation.bottom) {
      final colors = FlareColors.of(context);
      // NavigationBar 不暴露 selectedIconColor / selectedTextColor,只能经 theme 下发 ——
      // 光把 indicatorColor 关掉还不够:图标和文字仍会落回 Material 的 onSecondaryContainer
      // 之类的默认色,活跃态就不是 Flare 的 primaryText 了。
      return NavigationBarTheme(
        data: NavigationBarThemeData(
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? colors.primaryText
                  : colors.textSecondary,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: FlareSizes.fontSizeSm,
              color: states.contains(WidgetState.selected)
                  ? colors.primaryText
                  : colors.textSecondary,
            ),
          ),
        ),
        child: NavigationBar(
          // 活跃态只由图标和文字的颜色表达。Material 默认会在活跃项外面画一块胶囊指示器 ——
          // 那是 Material 的语言不是 Flare 的,一行四项里只有一项带色块,比它要标示的图标还显眼。
          // iOS 一直是只用颜色。
          indicatorColor: Colors.transparent,
          backgroundColor: colors.bgPrimary,
          surfaceTintColor: Colors.transparent,
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            final item = items[index];
            if (!item.disabled) onNavigate?.call(item.id);
          },
          destinations: [
            for (final item in items)
              NavigationDestination(
                icon: _icon(item),
                label: item.label,
                enabled: !item.disabled,
              ),
          ],
        ),
      );
    }
    if (mode == FlareNavigationPresentation.rail) {
      return _rail(context);
    }
    final colors = FlareColors.of(context);
    // Material, not ColoredBox: ListTile paints its selection and ink on the
    // nearest Material, so a plain colored box would swallow both.
    return Semantics(
      container: true,
      label: label,
      child: Material(
        color: colors.bgSecondary,
        child: SizedBox(
          width: mode == FlareNavigationPresentation.expandedSidebar
              ? FlareSizes.primaryPaneDefaultWidth
              : FlareSizes.primaryPaneMinWidth,
          child: ListView(
            padding: const EdgeInsets.all(FlareSizes.spacingSm),
            children: [
              for (final group in groups) ...[
                if (group.label != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      FlareSizes.spacingSm,
                      FlareSizes.spacingLg,
                      FlareSizes.spacingSm,
                      FlareSizes.spacingXs,
                    ),
                    child: Text(
                      group.label!,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: FlareSizes.fontSizeSm,
                      ),
                    ),
                  ),
                for (final item in group.items)
                  ListTile(
                    minTileHeight: FlareSizes.touchTarget,
                    leading: _icon(item),
                    title: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    selected: item.id == activeId,
                    enabled: !item.disabled,
                    onTap: item.disabled
                        ? null
                        : () => onNavigate?.call(item.id),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The application frame: navigation beside (or under) the panes the host supplies.
///
/// Inside a shell it takes the shell's responsive mode ([FlareShellScope]); on its own it resolves the
/// mode from its own box. It measures **its own box**, not the window, and decides from that width
/// how many panes fit ([flareWorkspacePresentation]): below navigation + list + a usable chat
/// ([flarePaneModeMinWidth], 752 with the tablet rail and the default list) it shows **one
/// pane at a time** — the host's [activePane] — and keeps the navigation rail; a detail is then a
/// page the host routes to, not an overlay over a screen-wide pane. A phone always shows one pane,
/// and a pane other than the list is a page beyond the destination's root ([FlareDestinationDepth]).
///
/// [onLayoutChange] hands the host the presentation actually in use (pane mode + detail mode) on
/// the first resolution and whenever it changes, so a host never has to guess it back from a width.
class FlareAppLayout extends StatelessWidget {
  const FlareAppLayout({
    super.key,
    required this.content,
    this.navigation,
    this.primary,
    this.detail,
    this.overlay,
    this.floating,
    this.command,
    this.activePane = FlareWorkspacePane.content,
    this.hasDetail = false,
    this.primaryWidth = FlareSizes.primaryPaneDefaultWidth,
    this.detailWidth = FlareSizes.detailPaneDefaultWidth,
    this.onLayoutChange,
    this.label,
  });
  final Widget content;
  final Widget? navigation, primary, detail, overlay, floating, command;
  final FlareWorkspacePane activePane;
  final bool hasDetail;
  final double primaryWidth, detailWidth;

  /// The presentation this frame settled on, reported after the first layout
  /// and on every change.
  final ValueChanged<FlareWorkspacePresentation>? onLayoutChange;
  final String? label;

  @override
  Widget build(BuildContext context) {
    Widget active() => switch (activePane) {
      FlareWorkspacePane.primary => primary ?? content,
      FlareWorkspacePane.detail => detail ?? content,
      FlareWorkspacePane.content => content,
    };
    final body = LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : null;
        // Inside a shell the mode is the shell's: it measured the box the whole
        // app lives in. On its own the frame resolves the mode from its box.
        final mode =
            FlareShellScope.responsiveModeOf(context) ??
            (width == null
                ? FlareApplicationResponsiveMode.desktop
                : flareApplicationResponsiveModeForWidth(
                    width,
                    textScale: textScale,
                  ));
        final mobile = mode == FlareApplicationResponsiveMode.mobile;
        final presentation = flareWorkspacePresentation(
          mode,
          hasDetail: hasDetail && detail != null,
          width: width,
          textScale: textScale,
          navigationWidth: navigation == null ? 0 : null,
          primaryWidth: primaryWidth,
          detailWidth: detailWidth,
        );
        final onePane =
            presentation.paneMode == FlareWorkspacePaneMode.singlePane;
        Widget row;
        if (mobile) {
          // A phone shows the host's active pane; its navigation is the shell's.
          row = active();
        } else {
          row = Row(
            children: [
              if (navigation != null) ...[
                navigation!,
                const VerticalDivider(width: 1),
              ],
              // One pane: the host's active pane fills what is left of the rail.
              if (onePane)
                Expanded(child: active())
              else ...[
                if (primary != null) ...[
                  SizedBox(width: primaryWidth, child: primary),
                  const VerticalDivider(width: 1),
                ],
                Expanded(child: content),
                if (presentation.detail ==
                    FlareWorkspaceDetailPresentation.inline) ...[
                  const VerticalDivider(width: 1),
                  SizedBox(width: detailWidth, child: detail),
                ],
              ],
            ],
          );
          if (presentation.detail == FlareWorkspaceDetailPresentation.overlay &&
              activePane == FlareWorkspacePane.detail) {
            row = Stack(
              fit: StackFit.expand,
              children: [
                row,
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: SizedBox(
                    width: detailWidth,
                    child: Material(
                      elevation: FlareSizes.spacingSm,
                      child: detail!,
                    ),
                  ),
                ),
              ],
            );
          }
        }
        // One pane showing something other than the list is a page beyond the
        // destination's root.
        return FlareDestinationDepth(
          active:
              onePane &&
              primary != null &&
              activePane != FlareWorkspacePane.primary,
          child: FlareWorkspacePresentationReport(
            presentation: presentation,
            onLayoutChange: onLayoutChange,
            child: row,
          ),
        );
      },
    );
    return Semantics(
      container: true,
      label: label,
      child: Stack(
        fit: StackFit.expand,
        children: [
          body,
          if (overlay != null) overlay!,
          if (floating != null) floating!,
          if (command != null) command!,
        ],
      ),
    );
  }
}

class FlareMobileAppShell extends StatelessWidget {
  const FlareMobileAppShell({
    super.key,
    required this.navigation,
    required this.activeNavigationId,
    required this.child,
    this.appBar,
    this.overlay,
    this.floating,
    this.toast,
    this.hideNavigation = false,
    this.onNavigate,
    this.label,
  });
  final List<FlareNavigationGroup> navigation;
  final String activeNavigationId;
  final Widget child;
  final PreferredSizeWidget? appBar;
  final Widget? overlay, floating, toast;
  final bool hideNavigation;
  final ValueChanged<String>? onNavigate;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    child: Scaffold(
      appBar: appBar,
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(bottom: hideNavigation, child: child),
          if (overlay != null) overlay!,
          if (floating != null) floating!,
          if (toast != null) toast!,
        ],
      ),
      bottomNavigationBar: hideNavigation
          ? null
          : SafeArea(
              top: false,
              child: FlareAdaptiveNavigation(
                groups: navigation,
                activeId: activeNavigationId,
                responsiveMode: FlareApplicationResponsiveMode.mobile,
                onNavigate: onNavigate,
              ),
            ),
    ),
  );
}

/// Spec: Layout/DesktopAppShell (`FlareDesktopAppShell`). Adaptive navigation
/// plus the AppLayout pane regions, with the desktop keyboard commands (Escape,
/// ⌘/Ctrl+K, ⌘/Ctrl+F, ⌘/Ctrl+N, ⌘/Ctrl+Shift+D, ⌘/Ctrl+, and Alt+/) emitted as
/// one [onCommand] callback. The shell never decides what a command does.
class FlareDesktopAppShell extends StatelessWidget {
  const FlareDesktopAppShell({
    super.key,
    required this.navigation,
    required this.activeNavigationId,
    required this.content,
    this.primary,
    this.detail,
    this.overlay,
    this.floating,
    this.command,
    this.responsiveMode = FlareApplicationResponsiveMode.desktop,
    this.hasDetail = false,
    this.activePane = FlareWorkspacePane.content,
    this.onNavigate,
    this.onCommand,
    this.onLayoutChange,
    this.label,
  });
  final List<FlareNavigationGroup> navigation;
  final String activeNavigationId;
  final Widget content;
  final Widget? primary, detail, overlay, floating, command;
  final FlareApplicationResponsiveMode responsiveMode;
  final bool hasDetail;

  /// The pane the frame shows when it fits only one (see [FlareAppLayout]).
  final FlareWorkspacePane activePane;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<FlareDesktopShellCommand>? onCommand;

  /// See [FlareAppLayout.onLayoutChange].
  final ValueChanged<FlareWorkspacePresentation>? onLayoutChange;
  final String? label;

  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
    SingleActivator(LogicalKeyboardKey.keyK, control: true):
        FlareOpenCommandPaletteIntent(),
    SingleActivator(LogicalKeyboardKey.keyK, meta: true):
        FlareOpenCommandPaletteIntent(),
    SingleActivator(LogicalKeyboardKey.keyF, control: true):
        FlareOpenSearchIntent(),
    SingleActivator(LogicalKeyboardKey.keyF, meta: true):
        FlareOpenSearchIntent(),
    SingleActivator(LogicalKeyboardKey.keyN, control: true):
        FlareNewConversationIntent(),
    SingleActivator(LogicalKeyboardKey.keyN, meta: true):
        FlareNewConversationIntent(),
    SingleActivator(LogicalKeyboardKey.keyD, control: true, shift: true):
        FlareToggleDetailsIntent(),
    SingleActivator(LogicalKeyboardKey.keyD, meta: true, shift: true):
        FlareToggleDetailsIntent(),
    SingleActivator(LogicalKeyboardKey.comma, control: true):
        FlareOpenSettingsIntent(),
    SingleActivator(LogicalKeyboardKey.comma, meta: true):
        FlareOpenSettingsIntent(),
    SingleActivator(LogicalKeyboardKey.slash, alt: true):
        FlareOpenMoreActionsIntent(),
  };

  CallbackAction<T> _emit<T extends Intent>(FlareDesktopShellCommand value) =>
      CallbackAction<T>(
        onInvoke: (_) {
          onCommand?.call(value);
          return null;
        },
      );

  @override
  Widget build(BuildContext context) {
    // A desktop shell is told its presentation rather than measuring for it;
    // the layout inside reads it from the scope.
    final layout = FlareShellScope(
      responsiveMode: responsiveMode,
      child: FlareAppLayout(
        navigation: FlareAdaptiveNavigation(
          groups: navigation,
          activeId: activeNavigationId,
          responsiveMode: responsiveMode,
          onNavigate: onNavigate,
        ),
        primary: primary,
        content: content,
        detail: detail,
        hasDetail: hasDetail,
        activePane: activePane,
        overlay: overlay,
        floating: floating,
        command: command,
        onLayoutChange: onLayoutChange,
        label: label,
      ),
    );
    if (onCommand == null) return layout;
    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Shortcuts(
        shortcuts: _shortcuts,
        child: Actions(
          actions: {
            DismissIntent: _emit<DismissIntent>(
              FlareDesktopShellCommand.closeOverlay,
            ),
            FlareOpenCommandPaletteIntent: _emit<FlareOpenCommandPaletteIntent>(
              FlareDesktopShellCommand.openCommandPalette,
            ),
            FlareOpenSearchIntent: _emit<FlareOpenSearchIntent>(
              FlareDesktopShellCommand.openSearch,
            ),
            FlareNewConversationIntent: _emit<FlareNewConversationIntent>(
              FlareDesktopShellCommand.newConversation,
            ),
            FlareToggleDetailsIntent: _emit<FlareToggleDetailsIntent>(
              FlareDesktopShellCommand.toggleDetails,
            ),
            FlareOpenSettingsIntent: _emit<FlareOpenSettingsIntent>(
              FlareDesktopShellCommand.openSettings,
            ),
            FlareOpenMoreActionsIntent: _emit<FlareOpenMoreActionsIntent>(
              FlareDesktopShellCommand.moreActions,
            ),
          },
          child: Focus(autofocus: true, child: layout),
        ),
      ),
    );
  }
}
