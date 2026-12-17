part of 'flare_plugin_page.dart';

extension _FlarePluginPageContent on _FlarePluginPageState {
  Widget _loaded(
    FlareColors colors,
    FlareStrings strings,
    FlarePluginPageViewModel view, {
    required bool account,
    bool redPacket = false,
    required String? inline,
    required bool pinBar,
  }) {
    final cursor = view.nextPageCursor;
    final busy =
        cursor != null && _cursor.busy(cursor, loadingMore: widget.loadingMore);
    final pagingDisabled = busy || _filtersBusy || widget.onLoadMore == null;
    final error = widget.error;
    final actionError = widget.actionError;
    final filters = flarePluginPageFilters(
      view,
      widget.filters,
      strings.pluginViewAll,
    );
    final empty =
        view.fields.isEmpty &&
        view.blocks.isEmpty &&
        view.actions.isEmpty &&
        view.presentation == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // A refresh that failed keeps the shown view under the failure.
        if (!widget.offline && error != null && error.isNotEmpty) ...[
          FlareStatusBanner(
            key: FlarePluginPage.bannerKey,
            text: error,
            tone: FlareStatusTone.danger,
            actionText: widget.onRefresh != null && !widget.refreshing
                ? strings.retry
                : null,
            onAction: _refreshKey,
          ),
          const SizedBox(height: FlareSizes.spacingMd),
        ],
        // R8: an action failure, at the top, with a close key (the account
        // layout and the red packet page draw their own).
        if (!account &&
            !redPacket &&
            actionError != null &&
            actionError.isNotEmpty &&
            actionError != _dismissedError) ...[
          FlareStatusBanner(
            key: FlarePluginPage.actionErrorKey,
            text: actionError,
            tone: FlareStatusTone.danger,
            dismissible: true,
            onDismiss: () => _dismiss(actionError),
          ),
          const SizedBox(height: FlareSizes.spacingMd),
        ],
        for (final filter in filters) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
            child: Text(
              filter.input.label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: FlareSizes.fontSizeSm,
              ),
            ),
          ),
          Semantics(
            container: true,
            label: filter.input.label,
            child: FlareFilterTabs(
              key: FlarePluginPage.filterKey(filter.input.id),
              options: [
                for (final tab in filter.tabs)
                  FlareFilterTabOption(
                    value: tab.value ?? '',
                    label: tab.label,
                  ),
              ],
              selected: filter.selected ?? '',
              enabled: !_filtersBusy,
              onSelect: (key) => _choose(filter, key),
            ),
          ),
          const SizedBox(height: FlareSizes.spacingXs),
        ],
        if (filters.isNotEmpty) const SizedBox(height: FlareSizes.spacingSm),
        if (widget.providerName?.isNotEmpty == true)
          Text(
            strings.scanProvidedBy.replaceAll('{name}', widget.providerName!),
          ),
        if (view.presentation?['renderer'] == 'flare.qr') _qr(view),
        if (empty)
          FlareEmptyState(title: strings.pluginViewEmpty, icon: 'info')
        else if (redPacket)
          FlareRedPacketPage(
            key: ValueKey(widget.page),
            view: view,
            busyActionId: widget.busyActionId,
            refreshing: widget.refreshing,
            error: widget.actionError,
            formErrors: widget.formErrors,
            settleToken: widget.settleToken,
            members: widget.members,
            memberCount: widget.memberCount,
            conversationName: widget.conversationName,
            conversationAvatar: widget.conversationAvatar,
            membersLoading: widget.membersLoading,
            membersError: widget.membersError,
            membersRevision: widget.membersRevision,
            onMemberSearch: widget.onMemberSearch,
            onMembersRetry: widget.onMembersRetry,
            resolveUser: widget.resolveUser,
            viewerId: widget.viewerId,
            onAction: widget.onAction == null || widget.offline
                ? null
                : _runAction,
            onRefresh: widget.offline || widget.onRefresh == null
                ? null
                : () => widget.onRefresh!(FlarePluginRefreshReason.key),
            onBack: widget.onBack,
          )
        else if (FlareRedPacketRecords.draws(view))
          FlareRedPacketRecords(
            key: ValueKey((widget.page, widget.viewerId)),
            view: view,
            visible: widget.visible && !widget.offline,
            resolveUser: widget.resolveUser,
            busyActionId: widget.busyActionId,
            onAction: widget.onAction == null || widget.offline
                ? null
                : _runAction,
          )
        else if (account)
          FlareAccountView(
            visible: widget.visible,
            onRevealBalance: widget.onRevealBalance,
            fileStates: widget.fileStates,
            onFileAction: widget.onFileAction,
            view: view,
            busyActionId: widget.busyActionId,
            error: widget.actionError,
            formErrors: widget.formErrors,
            members: widget.members,
            membersLoading: widget.membersLoading,
            membersRevision: widget.membersRevision,
            membersError: widget.membersError,
            onMemberSearch: widget.onMemberSearch,
            onMembersRetry: widget.onMembersRetry,
            settleToken: widget.settleToken,
            offline: widget.offline,
            resolveUser: widget.resolveUser,
            viewerId: widget.viewerId,
            onAction: widget.onAction == null ? null : _runAction,
          )
        else
          FlarePluginView(
            key: _viewKey,
            onInteractionChanged: (active) => _interacting = active,
            fileStates: widget.fileStates,
            protectedMedia: widget.offline ? const {} : widget.protectedMedia,
            onProtectedMediaRead: widget.onProtectedMediaRead,
            onFileAction: widget.onFileAction,
            locationStates: widget.locationStates,
            onLocationAction: widget.onLocationAction,
            view: view,
            embedded: true,
            actionLayout: FlarePluginActionLayout.roles,
            inlineFormActionId: inline,
            pinBar: pinBar,
            offline: widget.offline,
            showError: false,
            onDone: widget.onDone ?? widget.onBack,
            // §5.8: an empty list under a chosen filter offers "all" again.
            onClearFilters:
                widget.onFilter == null ||
                    _filtersBusy ||
                    filters.every((filter) => filter.selected == null)
                ? null
                : () => widget.onFilter!({
                    for (final MapEntry(:key, :value) in widget.filters.entries)
                      if (!filters.any((filter) => filter.input.id == key))
                        key: value,
                  }),
            resolveUser: widget.resolveUser,
            viewerId: widget.viewerId,
            busyActionId: widget.busyActionId,
            error: widget.actionError,
            formErrors: widget.formErrors,
            members: widget.members,
            membersLoading: widget.membersLoading,
            membersRevision: widget.membersRevision,
            membersError: widget.membersError,
            onMemberSearch: widget.onMemberSearch,
            onMembersRetry: widget.onMembersRetry,
            settleToken: widget.settleToken,
            resolveImage: widget.resolveImage,
            onQrRefresh: widget.onQrRefresh,
            onAction: widget.onAction == null ? null : _runAction,
          ),
        if (cursor != null) ...[
          const SizedBox(height: FlareSizes.spacingMd),
          FlareButton(
            key: FlarePluginPage.loadMoreKey,
            label: strings.pluginViewLoadMore,
            variant: FlareButtonVariant.secondary,
            size: FlareControlSize.md,
            block: true,
            loading: busy,
            disabled: pagingDisabled,
            onPressed: pagingDisabled ? null : () => _loadMore(cursor),
          ),
        ] else if (view.blocks.any(
              (b) => b is FlarePluginRowsBlock && b.rows.isNotEmpty,
            ) &&
            widget.pagingToken > 0) ...[
          // §5.8: the end of a paged list says so.
          const SizedBox(height: FlareSizes.spacingMd),
          Text(
            strings.pluginViewEndOfList,
            key: const ValueKey('flare-plugin-page-end'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: FlareTextRoles.caption.fontSize,
              color: colors.textTertiary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _page(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final view = widget.view;
    final pointer = flareCapabilitiesOf(context).hover;
    final width = MediaQuery.maybeSizeOf(context)?.width ?? 0;
    // The kit's one PC breakpoint (breakpoints.md), as the view, the task
    // bar, the result and the radio cards read it.
    final phone = width < FlareSizes.appShellCompactMinWidth;
    final title = (view?.title.isNotEmpty ?? false)
        ? view!.title
        : (widget.title ?? '');
    final state = flarePluginPageState(
      view,
      loading: widget.loading,
      error: widget.error,
    );
    final loaded = state == FlarePluginPageState.loaded ? view! : null;
    if (widget.offline && loaded == null) {
      return FlareScreen(
        title: title,
        onBack: widget.onBack,
        scroll: false,
        surface: FlareScreenSurface.surface,
        child: FlarePluginPage.offlineState(
          context,
          onReconnect: widget.onReconnect,
        ),
      );
    }
    // §11: a red packet renderer draws the kit's red packet page.
    final redPacket = loaded != null && flareRedPacketPageDraws(loaded);
    final account =
        loaded != null &&
        !redPacket &&
        _appearance(loaded) == FlarePluginPageAppearance.account;
    // Keep local form state, but do not expose balances or stale codes.
    final hideContent =
        widget.offline &&
        (account ||
            redPacket ||
            loaded?.presentation?['renderer'] == 'flare.qr');
    final inline = loaded == null || account || redPacket
        ? null
        : _inlineFormId(loaded);
    // R1: the refresh key and the pull belong to data pages only.
    final canRefresh =
        widget.onRefresh != null &&
        loaded != null &&
        (account ||
            flarePluginShowsRefreshKey(loaded, inlineFormActionId: inline));
    // A result view and a status card draw their own keys (R7, §6.1).
    final places =
        loaded == null ||
            account ||
            redPacket ||
            !loaded.available ||
            flarePluginResultOf(loaded) != null ||
            flarePluginShowsStatusCard(loaded)
        ? null
        : flarePluginActionPlaces(
            loaded,
            embedded: true,
            inlineFormActionId: inline,
          );
    final header = places?.header.firstOrNull;
    final result = loaded == null ? null : flarePluginResultOf(loaded);
    final done = widget.onDone ?? widget.onBack;
    // R7: a phone pins the result's done key to the bottom.
    final pinDone = phone && result != null && done != null;
    final phoneTask =
        phone && places?.archetype == FlarePluginPageArchetype.task;
    // R2.2 / R6: a phone pins a task's primary; the page's own form pins
    // its submit through the form itself.
    final pinInline = phoneTask && inline != null;
    final pinBar =
        phoneTask &&
        inline == null &&
        (places!.bar.isNotEmpty || places.barSecondary.isNotEmpty);

    final body = _body(
      colors,
      strings,
      state,
      view,
      account: account,
      redPacket: redPacket,
      inline: inline,
      pinBar: pinBar || pinDone || pinInline,
    );
    if (redPacket &&
        !hideContent &&
        flareRedPacketDetailPlan(loaded)?.envelope != null) {
      // The envelope paints the only scrim, over the host conversation.
      return body;
    }
    final scroll = _scroll(title, phone, loaded != null, body);
    return _frame(
      title,
      strings,
      phone: phone,
      pointer: pointer,
      canRefresh: canRefresh,
      header: header,
      done: pinDone ? done : null,
      bar: pinBar ? places : null,
      child: _workspace(
        colors,
        strings,
        scroll,
        phone: phone,
        pointer: pointer,
        canRefresh: canRefresh,
        hideContent: hideContent,
        ready: loaded != null,
      ),
    );
  }

  Widget _body(
    FlareColors colors,
    FlareStrings strings,
    FlarePluginPageState state,
    FlarePluginPageViewModel? view, {
    required bool account,
    required bool redPacket,
    required String? inline,
    required bool pinBar,
  }) {
    return switch (state) {
      FlarePluginPageState.loading => Semantics(
        key: FlarePluginPage.loadingKey,
        label: strings.pluginViewLoading,
        liveRegion: true,
        // R8: nothing for 300 ms, then the records skeleton (no view yet).
        child: _skeleton
            ? FlareSkeleton(
                key: FlarePluginPage.skeletonKey,
                variant: FlareSkeletonVariant.list,
                rows: 6,
              )
            : const SizedBox(height: FlareSizes.touchTarget),
      ),
      FlarePluginPageState.error => FlareEmptyState(
        key: FlarePluginPage.errorKey,
        icon: 'error',
        title: strings.pluginViewLoadFailedTitle,
        description: widget.error,
        actions: [_retry(strings)],
      ),
      FlarePluginPageState.unavailable
          when view?.unavailableReason ==
              FlarePluginUnavailableReason.upgradeRequired =>
        FlarePluginUpgradeNotice(
          key: FlarePluginPage.unavailableKey,
          variant: FlarePluginUpgradeVariant.page,
          title: view!.title.isEmpty ? null : view.title,
          status: widget.upgradeStatus,
          onUpdate: widget.onUpdate,
          busy: widget.upgradeBusy,
        ),
      FlarePluginPageState.unavailable => Semantics(
        liveRegion: true,
        child: FlareEmptyState(
          key: FlarePluginPage.unavailableKey,
          title: flarePluginPageUnavailableText(view!, strings),
          icon: 'info',
          actions: [
            // Only an unreachable catalog is worth asking again.
            if (view.unavailableReason ==
                FlarePluginUnavailableReason.catalogUnreachable)
              _retry(strings),
          ],
        ),
      ),
      FlarePluginPageState.loaded => _loaded(
        colors,
        strings,
        view!,
        account: account,
        redPacket: redPacket,
        inline: inline,
        pinBar: pinBar,
      ),
    };
  }

  Widget _scroll(String title, bool phone, bool ready, Widget body) {
    final view = widget.view;
    // The packet composer owns its inset and measures its preview at the pane width.
    final inset = view?.presentation?['renderer'] == 'redPacket.compose'
        ? 0.0
        : phone
        ? FlareSizes.spacingLg
        : FlareSizes.spacing2xl;
    return SingleChildScrollView(
      key: _scrollKey,
      controller: _scrollController,
      // A short page still pulls.
      physics: const AlwaysScrollableScrollPhysics(),
      // R1: 24 at the sides on PC, 16 on a phone.
      padding: EdgeInsets.fromLTRB(
        inset,
        FlareSizes.spacingMd,
        inset,
        FlareSizes.spacingXl,
      ),
      child: FlareContentTransition(
        changeKey: ready ? (widget.page.pluginId, widget.page.page) : null,
        motion: FlareContentMotion.peer,
        child: FlarePluginDayHeadings(
          keys: _dayKeys,
          child: switch (flarePluginPageTabs(
            view,
            widget.page.page,
            _lastTabs,
          )) {
            final tabs when tabs.isNotEmpty => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // §4.7: sibling pages as a tablist above everything else.
                Semantics(
                  container: true,
                  label: title,
                  child: FlareSegmentedControl(
                    key: FlarePluginPage.tabsKey,
                    options: [for (final tab in tabs) tab.label],
                    selectedIndex: tabs.indexWhere((tab) => tab.selected),
                    onSelect: widget.offline
                        ? null
                        : (index) {
                            final page = flarePluginPageTabChoice(tabs, index);
                            if (page != null) widget.onTab?.call(page);
                          },
                  ),
                ),
                const SizedBox(height: FlareSizes.spacingLg),
                body,
              ],
            ),
            _ => body,
          },
        ),
      ),
    );
  }

  Widget _frame(
    String title,
    FlareStrings strings, {
    required bool phone,
    required bool pointer,
    required bool canRefresh,
    required FlarePluginAction? header,
    required VoidCallback? done,
    required FlarePluginActionPlaces? bar,
    required Widget child,
  }) {
    return Semantics(
      container: true,
      label: title,
      explicitChildNodes: true,
      child: FlareScreen(
        title: title,
        onBack: widget.onBack,
        scroll: false,
        surface: FlareScreenSurface.surface,
        contentMaxWidth: widget.contentMaxWidth,
        actions: [
          // R2.3: a records page's primary sits in the header.
          if (header != null)
            FlareButton(
              key: FlarePluginPage.headerActionKey,
              label: header.label,
              variant: phone
                  ? FlareButtonVariant.primary
                  : FlareButtonVariant.secondary,
              appearance: phone
                  ? FlareButtonAppearance.text
                  : FlareButtonAppearance.standard,
              size: FlareControlSize.sm,
              maintainTouchTarget: true,
              loading: widget.busyActionId == header.id,
              disabled: _keysOff,
              onPressed: () => _viewKey.currentState?.runAction(header.id),
            ),
          if (pointer && canRefresh)
            FlareIconButton(
              key: FlarePluginPage.refreshKey,
              icon: 'refresh',
              semanticLabel: strings.pluginPageRefresh,
              disabled: widget.offline || widget.refreshing,
              onPressed: _refreshKey,
            ),
        ],
        footer: done != null
            ? FlarePluginPinnedBar(
                child: FlareButton(
                  key: FlareResultView.doneKey,
                  label: strings.pluginViewDone,
                  size: FlareControlSize.lg,
                  block: true,
                  loading: widget.busyActionId != null,
                  disabled: widget.busyActionId != null,
                  onPressed: done,
                ),
              )
            : bar != null
            ? FlarePluginTaskBar(
                key: FlarePluginPage.barKey,
                primary: bar.bar.firstOrNull,
                secondary: bar.barSecondary,
                pinned: true,
                busyActionId: widget.busyActionId,
                disabled:
                    widget.onAction == null || widget.busyActionId != null,
                offline: widget.offline,
                onRun: (action) => _viewKey.currentState?.runAction(action.id),
              )
            : null,
        child: child,
      ),
    );
  }

  Widget _workspace(
    FlareColors colors,
    FlareStrings strings,
    Widget scroll, {
    required bool phone,
    required bool pointer,
    required bool canRefresh,
    required bool hideContent,
    required bool ready,
  }) {
    final still = MediaQuery.disableAnimationsOf(context);
    final pinnedDay = ready ? _pinnedDay : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.offline && !hideContent)
          FlareStatusBanner(
            key: FlarePluginPage.offlineKey,
            text: strings.pluginViewOffline,
            tone: FlareStatusTone.warning,
            actionText: strings.connectionRetry,
            onAction: widget.onReconnect,
          ),
        // R1: a 2-high bar under the header while a refresh runs; the
        // body stays. A pull shows its own spinner instead.
        if (widget.refreshing && !_automaticRefresh && _pull == null && ready)
          _RefreshBar(
            key: FlarePluginPage.refreshBarKey,
            color: colors.primary,
            still: still,
          ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                // R1: a touch page pulls; a pointer has the header key.
                child: Visibility(
                  visible: !hideContent,
                  maintainState: true,
                  child: canRefresh && !pointer
                      ? RefreshIndicator.adaptive(
                          notificationPredicate: (notification) =>
                              !widget.offline &&
                              defaultScrollNotificationPredicate(notification),
                          onRefresh: _refresh,
                          child: scroll,
                        )
                      : scroll,
                ),
              ),
              if (hideContent)
                Positioned.fill(
                  child: FlarePluginPage.offlineState(
                    context,
                    onReconnect: widget.onReconnect,
                  ),
                ),
              if (!hideContent && pinnedDay != null)
                Positioned(
                  key: const ValueKey('flare-plugin-page-pinned-day'),
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ExcludeSemantics(
                    child: ColoredBox(
                      color: colors.bgPrimary,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: phone
                              ? FlareSizes.spacingLg
                              : FlareSizes.spacing2xl,
                          vertical: FlareSizes.spacingXs,
                        ),
                        child: Text(
                          pinnedDay,
                          style: TextStyle(
                            fontSize: FlareSizes.fontSizeSm,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _retry(FlareStrings strings) => FlareButton(
    key: FlarePluginPage.retryKey,
    label: strings.retry,
    variant: FlareButtonVariant.secondary,
    onPressed: _request(widget.onRetry),
  );
}
