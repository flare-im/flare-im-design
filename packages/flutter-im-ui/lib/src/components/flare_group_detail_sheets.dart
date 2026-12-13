part of 'flare_group_detail.dart';

/// The members sheet of [FlareGroupDetail] (the sheet's title carries the
/// member count): a search field and every member matching it.
class _GroupMembersSheet extends StatefulWidget {
  const _GroupMembersSheet({
    required this.model,
    required this.onSelect,
    this.onSearchMembers,
  });

  final FlareGroupDetailModel? model;
  final ValueChanged<FlareContact> onSelect;
  final Future<List<FlareContact>> Function(String keyword)? onSearchMembers;

  @override
  State<_GroupMembersSheet> createState() => _GroupMembersSheetState();
}

class _GroupMembersSheetState extends State<_GroupMembersSheet> {
  final _query = TextEditingController();
  Timer? _debounce;
  var _remoteLoading = false;
  String? _remoteError;
  List<FlareContact>? _remoteMembers;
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
    _debounce?.cancel();
    _generation++;
    _remoteLoading = false;
    _remoteError = null;
    _remoteMembers = null;
    if (current != null && _query.text.trim().isNotEmpty) _onQuery();
  }

  void _onQuery() {
    final search = widget.onSearchMembers;
    if (search == null) {
      setState(() {});
      return;
    }
    final text = _query.text.trim();
    _debounce?.cancel();
    if (text.isEmpty || widget.model == null) {
      _generation++;
      setState(() {
        _remoteLoading = false;
        _remoteError = null;
        _remoteMembers = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), () {
      _runRemoteSearch(text, search);
    });
  }

  Future<void> _runRemoteSearch(
    String text,
    Future<List<FlareContact>> Function(String keyword) search,
  ) async {
    final generation = ++_generation;
    setState(() {
      _remoteLoading = true;
      _remoteError = null;
    });
    try {
      final found = await search(text);
      if (!mounted || generation != _generation) return;
      setState(() => _remoteMembers = found);
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() => _remoteError = e.toString());
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _remoteLoading = false);
      }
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
    final colors = FlareColors.of(context);
    final members = widget.model?.members ?? const <FlareContact>[];
    final text = _query.text.trim().toLowerCase();
    final search = widget.onSearchMembers;
    final matching = search != null && text.isNotEmpty
        ? _remoteMembers ?? const <FlareContact>[]
        : text.isEmpty
        ? members
        : [
            for (final member in members)
              if (member.name.toLowerCase().contains(text)) member,
          ];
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
            loading: _remoteLoading,
          ),
        ),
        Expanded(
          child: _remoteError != null
              ? Center(
                  child: Text(
                    _remoteError!,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: FlareSizes.fontSizeLg,
                    ),
                  ),
                )
              : matching.isEmpty && !_remoteLoading
              ? Center(
                  child: Text(
                    strings.groupDetailNoMatchingMembers,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: FlareSizes.fontSizeLg,
                    ),
                  ),
                )
              : matching.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : FlareContactList(
                  items: matching,
                  indexed: false,
                  onSelect: widget.onSelect,
                ),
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
  // ── Join policy ─────────────────────────────────────────────────────────────
  Future<void> _pickJoinPolicy() async {
    // An unknown policy opens with nothing selected; saving waits for a pick.
    var draft = _m?.joinPolicy;
    final ok = await FlareBottomSheet.show<bool>(
      context,
      title: _l.joinMode,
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
                  for (final policy in FlareGroupJoinPolicy.values)
                    FlareSelectOption(
                      value: policy.name,
                      label: _joinPolicyLabel(policy),
                    ),
                ],
                onSelect: (v) => setSheet(
                  () => draft = FlareGroupJoinPolicy.values.byName(v),
                ),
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
    if (ok == true && picked != null) widget.onSetJoinPolicy?.call(picked);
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
            final (requests, loading) = state;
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
                Expanded(
                  child: loading
                      ? Center(child: Text(_l.loading))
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
    final chosen = await FlareBottomSheet.show<String>(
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
          onSearchMembers: widget.onSearchMembers,
          onSelect: (member) {
            if (m == null || groupDetailMemberActions(m, member.id).isEmpty) {
              return;
            }
            Navigator.pop(c, member.id);
          },
        );
      },
    );
    if (chosen != null && mounted) _onMemberSelect(chosen);
  }

  // ── Member actions ─────────────────────────────────────────────────────────────
  /// A member the host allows nothing on opens no sheet.
  void _onMemberSelect(String id) {
    final m = _m;
    if (m == null ||
        (groupDetailMemberActions(m, id).isEmpty &&
            m.memberActions[id]?.canRequestFriend != true)) {
      return;
    }
    _memberActions(id);
  }

  Future<void> _memberActions(String id) async {
    await FlareBottomSheet.show<void>(
      context,
      title: _l.memberManage,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.all(FlareSizes.spacingLg),
        // Labels follow the current model, and each intent carries the state
        // its label names, so the host never re-derives the direction.
        child: ValueListenableBuilder(
          valueListenable: _model,
          builder: (c, m, _) => _memberActionList(c, id, m),
        ),
      ),
    );
  }

  Widget _memberActionList(
    BuildContext c,
    String id,
    FlareGroupDetailModel? m,
  ) {
    // Exactly what the host allows on this member, labelled by its current
    // state (Vue `groupDetailMemberActions`).
    final entries = m == null
        ? const <FlareMemberRoleActionEntry>[]
        : groupDetailMemberActions(m, id);
    final buttons = <Widget>[
      if (widget.onRequestFriend != null &&
          m?.memberActions[id]?.canRequestFriend == true)
        FlareButton(
          block: true,
          variant: FlareButtonVariant.secondary,
          label: FlareStringsScope.of(context).groupDetailRequestFriend,
          onPressed: () {
            Navigator.pop(c);
            widget.onRequestFriend?.call(id);
          },
        ),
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
                _confirmTransfer(id);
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

  Future<void> _confirmTransfer(String id) async {
    var name = '';
    for (final x in _m?.members ?? const <FlareContact>[]) {
      if (x.id == id) {
        name = x.name;
        break;
      }
    }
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
