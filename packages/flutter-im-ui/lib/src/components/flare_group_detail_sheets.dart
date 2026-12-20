part of 'flare_group_detail.dart';

/// The members sheet of [FlareGroupDetail] (the sheet's title carries the
/// member count): a search field and every member matching it.
class _GroupMembersSheet extends StatefulWidget {
  const _GroupMembersSheet({
    required this.model,
    required this.onSelect,
    this.onLoadMembers,
  });

  final FlareGroupDetailModel? model;
  final ValueChanged<FlareContact> onSelect;
  final Future<FlareGroupMemberPage> Function(String, String)? onLoadMembers;

  @override
  State<_GroupMembersSheet> createState() => _GroupMembersSheetState();
}

class _GroupMembersSheetState extends State<_GroupMembersSheet> {
  final _query = TextEditingController();
  final _extra = <String, FlareContact>{};
  final _matches = <String, FlareContact>{};
  late String _cursor = widget.model?.membersCursor ?? '';
  String _searchCursor = '';
  String _keyword = '';
  Timer? _debounce;
  bool _loading = false;
  bool _failed = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _query.addListener(_onQuery);
  }

  @override
  void didUpdateWidget(covariant _GroupMembersSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.model;
    final current = widget.model;
    if (previous?.groupId == current?.groupId &&
        previous?.membersRevision == current?.membersRevision) {
      return;
    }
    _extra.clear();
    _cursor = current?.membersCursor ?? '';
    _restartSearch();
  }

  void _onQuery() {
    final value = _query.value;
    if (!value.composing.isCollapsed || value.text.trim() == _keyword) return;
    setState(() {
      _keyword = value.text.trim();
      _restartSearch();
    });
  }

  void _restartSearch() {
    _debounce?.cancel();
    _generation++;
    _matches.clear();
    _searchCursor = '';
    _failed = false;
    _loading = false;
    if (_keyword.isNotEmpty &&
        widget.model != null &&
        widget.onLoadMembers != null) {
      _debounce = Timer(const Duration(milliseconds: 250), _loadPage);
    }
  }

  Future<void> _loadPage() async {
    final load = widget.onLoadMembers;
    if (_loading || load == null || widget.model == null) return;
    final generation = ++_generation;
    final searching = _keyword.isNotEmpty;
    final cursor = searching ? _searchCursor : _cursor;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await load(_keyword, cursor);
      if (!mounted || generation != _generation) return;
      final rows = searching ? _matches : _extra;
      for (final member in page.members) {
        rows[member.id] = member;
      }
      final next = page.nextCursor == cursor ? '' : page.nextCursor;
      if (searching) {
        _searchCursor = next;
      } else {
        _cursor = next;
      }
    } catch (_) {
      if (mounted && generation == _generation) _failed = true;
    } finally {
      if (mounted && generation == _generation)
        setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.removeListener(_onQuery);
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    final model = widget.model;
    final members = model?.members ?? const <FlareContact>[];
    final text = _keyword.toLowerCase();
    final searching = widget.onLoadMembers != null && text.isNotEmpty;
    final matches = searching
        ? _matches.values.toList()
        : {
            for (final member in members)
              if (text.isEmpty || member.name.toLowerCase().contains(text))
                member.id: member,
            ..._extra,
          }.values.toList();
    // A directory alphabetizes its entries; a roster preserves the server's
    // join order inside each rank and the relevance order of a search.
    final rows = text.isEmpty && model != null
        ? pinGroupMembers(matches, (m) => groupDetailMemberRole(model, m.id))
        : matches;
    final cursor = searching ? _searchCursor : _cursor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FlareSizes.spacingLg,
            vertical: FlareSizes.spacingSm,
          ),
          child: FlareSearchBar(
            controller: _query,
            placeholder: strings.groupDetailSearchMembers,
            loading: _loading,
          ),
        ),
        Expanded(
          child: rows.isNotEmpty
              ? ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final member = rows[i];
                    return FlareContactItem(
                      key: ValueKey(member.id),
                      item: member,
                      memberRole: model == null
                          ? null
                          : groupDetailMemberRole(model, member.id),
                      onSelect: () => widget.onSelect(member),
                    );
                  },
                )
              : _failed || _loading || (_debounce?.isActive ?? false)
              ? const SizedBox.shrink()
              : Center(child: Text(strings.groupDetailNoMatchingMembers)),
        ),
        if (_failed)
          FlareStatusBanner(
            text: searching
                ? FlareAppStrings.of(context).groupDetailMemberSearchFailed
                : strings.groupDetailMemberLoadFailed,
            tone: FlareStatusTone.warning,
            actionText: strings.retry,
            onAction: _loadPage,
          )
        else if (widget.onLoadMembers != null && cursor.isNotEmpty)
          FlareButton(
            label: strings.loadMore,
            loading: _loading,
            variant: FlareButtonVariant.secondary,
            onPressed: _loadPage,
          ),
      ],
    );
  }
}

/// A brand-styled multi-select row used by the invite picker (avatar + name +
/// [FlareCheckbox]). Private helper for [FlareGroupDetail].
class _CheckboxListTileLike extends StatelessWidget {
  const _CheckboxListTileLike({
    required this.contact,
    required this.checked,
    required this.onTap,
  });
  final FlareContact contact;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: FlareSizes.spacingLg,
          vertical: FlareSizes.spacingSm,
        ),
        child: Row(
          children: [
            FlareAvatar(
              userId: contact.id,
              displayName: contact.name,
              avatarUrl: contact.avatarUrl,
              localPath: contact.avatarLocalPath,
              size: FlareSizes.avatarSize,
            ),
            const SizedBox(width: FlareSizes.spacingMd),
            Expanded(
              child: Text(
                contact.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IgnorePointer(child: FlareCheckbox(value: checked)),
          ],
        ),
      ),
    );
  }
}

extension _FlareGroupDetailSheets on _FlareGroupDetailState {
  Future<void> _pickSetting<T extends Enum>(
    String title,
    T? current,
    List<T> options,
    String Function(T) label,
    ValueChanged<T> onSave,
  ) async {
    final groupId = _m?.groupId;
    var draft = current;
    final ok = await FlareBottomSheet.show<bool>(
      context,
      title: title,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SingleChildScrollView(
          padding: const EdgeInsets.all(FlareSizes.spacingLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FlareRadioGroup(
                vertical: true,
                value: draft?.name ?? '',
                options: [
                  for (final policy in options)
                    FlareSelectOption(value: policy.name, label: label(policy)),
                ],
                onSelect: (v) => setSheet(() => draft = options.byName(v)),
              ),
              const SizedBox(height: FlareSizes.spacingLg),
              Row(
                children: [
                  Expanded(
                    child: FlareButton(
                      label: _l.cancel,
                      variant: FlareButtonVariant.secondary,
                      onPressed: () => Navigator.pop(c, false),
                    ),
                  ),
                  const SizedBox(width: FlareSizes.spacingMd),
                  Expanded(
                    child: FlareButton(
                      label: _l.save,
                      disabled: draft == null,
                      onPressed: () => Navigator.pop(c, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    final picked = draft;
    if (mounted && _m?.groupId == groupId && ok == true && picked != null) {
      onSave(picked);
    }
  }

  // ── Join requests ─────────────────────────────────────────────────────────────
  Future<void> _showJoinRequests() async {
    widget.onLoadJoinRequests?.call();
    // A request the viewer just answered keeps its row, with its buttons off,
    // until the host's list changes: the host's reload drops it once the
    // answer landed, and a failed answer comes back usable.
    final answered = <String>{};
    List<FlareGroupJoinRequestView>? seen;
    await FlareBottomSheet.show<void>(
      context,
      title: _l.joinRequests,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => ValueListenableBuilder(
          valueListenable: _joinRequests,
          builder: (c, state, _) {
            final (requests, loading, failed) = state;
            if (!identical(requests, seen)) {
              seen = requests;
              answered.clear();
            }
            void answer(FlareGroupJoinRequestView r, bool accept) {
              if (answered.contains(r.requestId)) return;
              setSheet(() => answered.add(r.requestId));
              widget.onRespondRequest?.call(r.requestId, accept);
            }

            return Column(
              children: [
                if (failed)
                  FlareStatusBanner(
                    text: FlareAppStrings.of(
                      c,
                    ).groupDetailJoinRequestsLoadFailed,
                    tone: FlareStatusTone.warning,
                    actionText: _strings.retry,
                    onAction: widget.onLoadJoinRequests,
                  ),
                Expanded(
                  child: loading && requests.isEmpty
                      ? Center(child: Text(_l.loading))
                      : failed && requests.isEmpty
                      ? const SizedBox.shrink()
                      : requests.isEmpty
                      ? Center(
                          child: Text(
                            _l._noRequests ?? _strings.groupDetailNoRequests,
                          ),
                        )
                      : ListView(
                          children: requests
                              .map(
                                (r) => ListTile(
                                  leading: FlareAvatar(
                                    userId: r.applicantId,
                                    displayName: r.applicantName,
                                    avatarUrl: r.avatarUrl,
                                    localPath: r.avatarLocalPath,
                                    size: FlareSizes.avatarSize,
                                  ),
                                  title: Text(r.applicantName),
                                  subtitle: (r.message?.isNotEmpty ?? false)
                                      ? Text(r.message!)
                                      : null,
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      FlareButton(
                                        label: _l.reject,
                                        size: FlareControlSize.sm,
                                        variant: FlareButtonVariant.secondary,
                                        disabled: answered.contains(
                                          r.requestId,
                                        ),
                                        onPressed: () => answer(r, false),
                                      ),
                                      const SizedBox(
                                        width: FlareSizes.spacingSm,
                                      ),
                                      FlareButton(
                                        label: _l.approve,
                                        size: FlareControlSize.sm,
                                        disabled: answered.contains(
                                          r.requestId,
                                        ),
                                        onPressed: () => answer(r, true),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ── Invite link ───────────────────────────────────────────────────────────────
  Future<void> _showInviteLink() async {
    widget.onEnsureInviteLink?.call();
    await FlareBottomSheet.show<void>(
      context,
      title: _l.inviteLink,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.all(FlareSizes.spacingXl),
        child: ValueListenableBuilder(
          valueListenable: _invite,
          builder: (c, invite, _) {
            final (code, qrPayload, loading) = invite;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _l._inviteLinkHint ?? _strings.groupDetailInviteLinkHint,
                  style: TextStyle(
                    color: FlareColors.of(c).textSecondary,
                    fontSize: FlareSizes.fontSizeLg,
                  ),
                ),
                const SizedBox(height: FlareSizes.spacingLg),
                if (loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(FlareSizes.spacingLg),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (code != null && code.isNotEmpty) ...[
                  if (qrPayload != null) ...[
                    Center(
                      child: FlareQRCard(
                        name: _m?.name ?? _l.groupFallback,
                        avatarUrl: _m?.avatarUrl,
                        avatarLocalPath: _m?.avatarLocalPath,
                        qrPayload: qrPayload,
                        hint:
                            _l._inviteLinkHint ??
                            _strings.groupDetailInviteLinkHint,
                      ),
                    ),
                    const SizedBox(height: FlareSizes.spacingLg),
                  ],
                  Container(
                    padding: const EdgeInsets.all(FlareSizes.spacingLg),
                    decoration: BoxDecoration(
                      color: FlareColors.of(c).bgSecondary,
                      borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
                    ),
                    child: SelectableText(
                      code,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: FlareSizes.fontSize3xl,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: FlareSizes.spacingLg),
                  FlareButton(
                    block: true,
                    label: _l._copyCode ?? _strings.groupDetailCopyCode,
                    icon: 'copy',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: code));
                      if (c.mounted) Navigator.pop(c);
                    },
                  ),
                ] else
                  Text(
                    _l._cannotGenerate ?? _strings.groupDetailCannotGenerate,
                    style: TextStyle(color: FlareColors.of(c).textTertiary),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ── Members ────────────────────────────────────────────────────────────────────
  /// Every member, searchable by name. Choosing one opens the member actions
  /// when the host allows any on that member, once the sheet has closed.
  Future<void> _showMembers() async {
    if (_m == null) return;
    final chosen = await FlareBottomSheet.show<FlareContact>(
      context,
      listenable: _model,
      titleBuilder: (c) {
        final strings = FlareStrings.of(c);
        final count = _model.value?.memberCount;
        return count == null
            ? strings.groupMembers
            : strings.groupDetailMembersTitle(count);
      },
      builder: (c) {
        final m = _model.value;
        return _GroupMembersSheet(
          model: m,
          onLoadMembers: widget.onLoadMembers,
          onSelect: (member) {
            if (!_canOpenMember(member.id)) return;
            Navigator.pop(c, member);
          },
        );
      },
    );
    if (chosen != null && mounted) _onMemberSelect(chosen);
  }

  // ── Member actions ─────────────────────────────────────────────────────────────
  /// A member the host allows nothing on opens no sheet.
  bool _canOpenMember(String id) {
    final m = _m;
    return m != null &&
        (groupDetailMemberActions(m, id).isNotEmpty ||
            m.memberActions[id]?.canRequestFriend == true);
  }

  Future<void> _onMemberSelect(FlareContact member) async {
    if (!_canOpenMember(member.id)) return;
    await FlareBottomSheet.show<void>(
      context,
      title: _l.memberManage,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.all(FlareSizes.spacingLg),
        // Labels follow the current model, and each intent carries the state
        // its label names, so the host never re-derives the direction.
        child: ValueListenableBuilder(
          valueListenable: _model,
          builder: (c, m, _) => _memberActionList(c, member, m),
        ),
      ),
    );
  }

  Widget _memberActionList(
    BuildContext c,
    FlareContact member,
    FlareGroupDetailModel? m,
  ) {
    final id = member.id;
    // Exactly what the host allows on this member, labelled by its current
    // state (Vue `groupDetailMemberActions`).
    final entries = m == null
        ? const <FlareMemberRoleActionEntry>[]
        : groupDetailMemberActions(m, id);
    final buttons = <Widget>[
      if (m != null)
        groupMemberName(
          c,
          member.name,
          groupDetailMemberRole(m, id),
          style: TextStyle(
            color: FlareColors.of(c).textPrimary,
            fontSize: FlareSizes.fontSizeXl,
            fontWeight: FontWeight.w600,
          ),
        ),
      if (widget.onRequestFriend != null &&
          m?.memberActions[id]?.canRequestFriend == true) ...[
        const SizedBox(height: FlareSizes.spacingSm),
        FlareButton(
          block: true,
          variant: FlareButtonVariant.secondary,
          label: FlareStringsScope.of(context).groupDetailRequestFriend,
          onPressed: () {
            Navigator.pop(c);
            widget.onRequestFriend?.call(id);
          },
        ),
      ],
    ];
    for (final entry in entries) {
      if (buttons.isNotEmpty) {
        buttons.add(const SizedBox(height: FlareSizes.spacingSm));
      }
      buttons.add(
        FlareButton(
          block: true,
          variant: entry.action == FlareMemberRoleAction.remove
              ? FlareButtonVariant.danger
              : FlareButtonVariant.secondary,
          label: switch (entry.action) {
            FlareMemberRoleAction.promote => _l.setAdmin,
            FlareMemberRoleAction.demote => _l.unsetAdmin,
            FlareMemberRoleAction.mute => _l._mute ?? _strings.groupDetailMute,
            FlareMemberRoleAction.unmute =>
              _l._unmute ?? _strings.groupDetailUnmute,
            FlareMemberRoleAction.transferOwner => _l.transferOwner,
            FlareMemberRoleAction.remove => _l.removeMember,
          },
          onPressed: () {
            Navigator.pop(c);
            switch (entry.action) {
              case FlareMemberRoleAction.promote:
                widget.onPromoteMember?.call(id, true);
              case FlareMemberRoleAction.demote:
                widget.onPromoteMember?.call(id, false);
              case FlareMemberRoleAction.mute:
                widget.onMuteMember?.call(id, true);
              case FlareMemberRoleAction.unmute:
                widget.onMuteMember?.call(id, false);
              case FlareMemberRoleAction.transferOwner:
                _confirmTransfer(id, member.name);
              case FlareMemberRoleAction.remove:
                widget.onRemoveMember?.call(id);
            }
          },
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: buttons,
    );
  }

  Future<void> _confirmTransfer(String id, String name) async {
    final ok = await FlareDangerConfirm.show(
      context,
      title: _l.transferOwner,
      description: (_l._transferConfirm ?? _strings.groupDetailTransferConfirm)(
        name,
      ),
      confirmText: _l.confirmTransfer,
      cancelText: _l.cancel,
    );
    if (ok) widget.onTransferOwner?.call(id);
  }

  // ── Invite members ─────────────────────────────────────────────────────────────
  Future<void> _openInvite() async {
    widget.onLoadContacts?.call();
    final m = _m;
    final memberIds = m?.members.map((x) => x.id).toSet() ?? <String>{};
    final options = widget.invitableContacts
        .where((c) => !memberIds.contains(c.id))
        .toList();
    final picked = <String>{};
    final ok = await FlareBottomSheet.show<bool>(
      context,
      title: _l._invite ?? _strings.groupDetailInvite,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => Column(
          children: [
            Expanded(
              child: options.isEmpty
                  ? Center(
                      child: Text(
                        _l._inviteEmpty ?? _strings.groupDetailInviteEmpty,
                      ),
                    )
                  : ListView(
                      children: options
                          .map(
                            (ct) => _CheckboxListTileLike(
                              contact: ct,
                              checked: picked.contains(ct.id),
                              onTap: () => setSheet(() {
                                if (picked.contains(ct.id)) {
                                  picked.remove(ct.id);
                                } else {
                                  picked.add(ct.id);
                                }
                              }),
                            ),
                          )
                          .toList(),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(FlareSizes.spacingLg),
              child: FlareButton(
                block: true,
                disabled: picked.isEmpty,
                label: _l.inviteConfirm(picked.length),
                onPressed: () => Navigator.pop(c, true),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok == true && picked.isNotEmpty)
      widget.onInviteMembers?.call(picked.toList());
  }
}
