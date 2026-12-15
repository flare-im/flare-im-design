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
            onAction: widget.refreshing || widget.onRefresh == null
                ? null
                : () => widget.onRefresh!(FlarePluginRefreshReason.key),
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
}
