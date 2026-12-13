part of 'flare_group_detail.dart';

extension _FlareGroupDetailSettings on _FlareGroupDetailState {
  String _joinPolicyLabel(FlareGroupJoinPolicy policy) => switch (policy) {
    FlareGroupJoinPolicy.open => _l.joinOpen,
    FlareGroupJoinPolicy.approval => _l.joinApproval,
    FlareGroupJoinPolicy.invite => _l.joinInvite,
  };

  /// The group's name, 18 semibold on one line; a button with the touch
  /// target when [onRename] is set (it replaces the 群名称 row).
  Widget _titleText(String name, FlareColors colors, VoidCallback? onRename) {
    final text = Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: colors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    );
    if (onRename == null) return Semantics(header: true, child: text);
    return Semantics(
      header: true,
      button: true,
      child: InkWell(
        onTap: onRename,
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FlareSizes.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingSm,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              child: text,
            ),
          ),
        ),
      ),
    );
  }

  // ── Settings model ─────────────────────────────────────────────────────────
  List<FlareSettingsSection> _sections() {
    final m = _m;
    if (m == null) return const [];
    final sections = <FlareSettingsSection>[
      FlareSettingsSection(
        title: _l.info,
        items: [
          // No 群名称 row: the title is the rename entry, so the name is
          // written once (Vue FlareGroupDetail).
          FlareSettingsItem(
            key: 'announcement',
            label: _l.announcement,
            icon: 'announcement',
            kind: _can(FlareGroupManagementEntry.editAnnouncement)
                ? FlareSettingKind.navigation
                : FlareSettingKind.value,
            detail: (m.announcement?.isNotEmpty ?? false)
                ? m.announcement!
                : _l.notSet,
          ),
        ],
      ),
      FlareSettingsSection(
        title: _l.myInGroup,
        items: [
          if (m.myRemarkName case final remark?)
            FlareSettingsItem(
              key: 'myRemarkName',
              label: _l.myRemarkName,
              icon: 'edit',
              kind: widget.submitRemarkName != null
                  ? FlareSettingKind.navigation
                  : FlareSettingKind.value,
              detail: remark.isEmpty ? _l.notSet : remark,
            ),
          FlareSettingsItem(
            key: 'myNickname',
            label: _l.myNickname,
            icon: 'edit',
            kind: _canEditNickname
                ? FlareSettingKind.navigation
                : FlareSettingKind.value,
            detail: (m.myNickname?.isNotEmpty ?? false)
                ? m.myNickname!
                : _l.notSet,
          ),
          // A setting that could not be read claims neither state: it shows
          // as information, not as a switch that is off.
          if (m.myMuted case final muted?)
            FlareSettingsItem(
              key: 'notif',
              label: _l.muteNotif,
              icon: 'mute',
              kind: FlareSettingKind.toggle,
              value: muted,
            )
          else
            FlareSettingsItem(
              key: 'notif',
              label: _l.muteNotif,
              icon: 'mute',
              kind: FlareSettingKind.value,
              detail: _settingUnavailable,
            ),
          if (m.myPinned case final pinned?)
            FlareSettingsItem(
              key: 'pin',
              label: _l.pinGroup,
              icon: 'pin',
              kind: FlareSettingKind.toggle,
              value: pinned,
            )
          else
            FlareSettingsItem(
              key: 'pin',
              label: _l.pinGroup,
              icon: 'pin',
              kind: FlareSettingKind.value,
              detail: _settingUnavailable,
            ),
        ],
      ),
    ];
    // Each row shows only when the host's capabilities name it; an empty
    // section is not drawn.
    final manage = [
      if (_can(FlareGroupManagementEntry.discoverable))
        FlareSettingsItem(
          key: 'discoverable',
          label: _l.discoverable == FlareStrings.groupDetailDiscoverableDefault
              ? FlareStrings.of(context).groupDetailDiscoverable
              : _l.discoverable,
          icon: 'search',
          kind: FlareSettingKind.toggle,
          value: m.discoverable,
        ),
      if (_can(FlareGroupManagementEntry.joinPolicy))
        FlareSettingsItem(
          key: 'joinPolicy',
          label: _l.joinMode,
          icon: 'lock',
          // The row is shown only to a viewer who may change it, and it
          // opens the picker.
          kind: FlareSettingKind.navigation,
          // An unknown policy is shown as not set, never as a guess.
          detail: switch (m.joinPolicy) {
            final policy? => _joinPolicyLabel(policy),
            null => _l.notSet,
          },
        ),
      if (_can(FlareGroupManagementEntry.joinRequests))
        FlareSettingsItem(
          key: 'joinRequests',
          label: _l.joinRequests,
          icon: 'join-request',
          kind: FlareSettingKind.navigation,
          detail: widget.joinRequests.isNotEmpty
              ? '${widget.joinRequests.length}'
              : null,
        ),
      if (_can(FlareGroupManagementEntry.muteAll))
        FlareSettingsItem(
          key: 'muteAll',
          label: _l.muteAll,
          icon: 'silence',
          kind: FlareSettingKind.toggle,
          value: m.muteAll,
        ),
      if (_can(FlareGroupManagementEntry.inviteLink))
        FlareSettingsItem(
          key: 'inviteLink',
          label: _l.inviteLink,
          icon: 'link',
          kind: FlareSettingKind.navigation,
        ),
    ];
    if (manage.isNotEmpty) {
      sections.add(FlareSettingsSection(title: _l.manage, items: manage));
    }
    final forbidGroupFriendRequests = m.forbidGroupFriendRequests;
    final perms = [
      if (m.capabilities.canManageInfo && forbidGroupFriendRequests != null)
        FlareSettingsItem(
          key: 'forbidGroupFriendRequests',
          label: FlareStringsScope.of(context).groupDetailForbidFriendRequests,
          icon: 'lock',
          kind: FlareSettingKind.toggle,
          value: forbidGroupFriendRequests,
        ),
      if (_can(FlareGroupManagementEntry.onlyAdminCanAtAll))
        FlareSettingsItem(
          key: 'atAll',
          label: _l.onlyAdminAtAll,
          icon: 'mention',
          kind: FlareSettingKind.toggle,
          value: m.onlyAdminCanAtAll,
        ),
      if (_can(FlareGroupManagementEntry.onlyAdminCanPin))
        FlareSettingsItem(
          key: 'pinPerm',
          label: _l.onlyAdminPin,
          icon: 'pin',
          kind: FlareSettingKind.toggle,
          value: m.onlyAdminCanPin,
        ),
      if (_can(FlareGroupManagementEntry.shareCardPermission))
        FlareSettingsItem(
          key: 'shareCard',
          label: _l.shareCard,
          icon: 'share',
          kind: FlareSettingKind.toggle,
          value: m.shareCardPermission,
        ),
    ];
    if (perms.isNotEmpty) {
      sections.add(FlareSettingsSection(title: _l.perms, items: perms));
    }
    return sections;
  }

  void _onSelect(FlareSettingsItem item) {
    final m = _m;
    if (m == null) return;
    switch (item.key) {
      case 'myRemarkName':
        _editRemarkName();
      case 'myNickname':
        if (_canEditNickname) _editNickname();
      case 'name':
        if (_can(FlareGroupManagementEntry.editName)) _editName();
      case 'announcement':
        if (_can(FlareGroupManagementEntry.editAnnouncement)) {
          _editAnnouncement();
        }
      case 'joinPolicy':
        if (_can(FlareGroupManagementEntry.joinPolicy)) _pickJoinPolicy();
      case 'joinRequests':
        if (_can(FlareGroupManagementEntry.joinRequests)) _showJoinRequests();
      case 'inviteLink':
        if (_can(FlareGroupManagementEntry.inviteLink)) _showInviteLink();
    }
  }

  void _onToggle(FlareSettingsItem item, bool value) {
    switch (item.key) {
      case 'discoverable':
        if (_can(FlareGroupManagementEntry.discoverable)) {
          widget.onToggleDiscoverable?.call(value);
        }
      case 'notif':
        widget.onToggleMyMuted?.call(value);
      case 'pin':
        widget.onToggleMyPinned?.call(value);
      case 'muteAll':
        if (_can(FlareGroupManagementEntry.muteAll)) {
          widget.onToggleMuteAll?.call(value);
        }
      case 'atAll':
        if (_can(FlareGroupManagementEntry.onlyAdminCanAtAll)) {
          widget.onSetFlag?.call('onlyAdminCanAtAll', value);
        }
      case 'pinPerm':
        if (_can(FlareGroupManagementEntry.onlyAdminCanPin)) {
          widget.onSetFlag?.call('onlyAdminCanPin', value);
        }
      case 'forbidGroupFriendRequests':
        if (_m?.capabilities.canManageInfo == true) {
          widget.onSetFlag?.call('forbidGroupFriendRequests', value);
        }
      case 'shareCard':
        if (_can(FlareGroupManagementEntry.shareCardPermission)) {
          widget.onSetFlag?.call('shareCardPermission', value);
        }
    }
  }

  // ── Edit dialogs ────────────────────────────────────────────────────────────
  /// One value through the kit's prompt presenter. With [FlareGroupDetail.submitEdit]
  /// the prompt waits for the host's write and resolves only once it succeeded;
  /// without it the value goes to [report] after the prompt closes.
  Future<void> _edit(
    FlareGroupEditKind kind,
    String title,
    String initial, {
    required ValueChanged<String>? report,
    String? placeholder,
    bool multiline = false,
    int? maxLength,
    bool allowEmpty = true,
  }) async {
    final submit = widget.submitEdit;
    final value = await FlareBottomSheet.prompt(
      context,
      title: title,
      initialValue: initial,
      placeholder: placeholder,
      multiline: multiline,
      maxLength: maxLength,
      allowEmpty: allowEmpty,
      confirmText: _l.save,
      cancelText: _l.cancel,
      onSubmit: submit == null ? null : (value) => submit(kind, value),
    );
    if (value != null && submit == null) report?.call(value);
  }

  Future<void> _editName() => _edit(
    FlareGroupEditKind.name,
    _l._editName ?? _strings.groupDetailEditName,
    _m?.name ?? '',
    report: widget.onUpdateName,
    placeholder: _l._name ?? _strings.groupDetailName,
    maxLength: 30,
    allowEmpty: false,
  );

  Future<void> _editAnnouncement() => _edit(
    FlareGroupEditKind.announcement,
    _l._editAnnouncement ?? _strings.groupDetailEditAnnouncement,
    _m?.announcement ?? '',
    report: widget.onUpdateAnnouncement,
    placeholder: _l.announcement,
    multiline: true,
    maxLength: 200,
  );

  Future<void> _editRemarkName() async {
    final submit = widget.submitRemarkName;
    if (submit == null) return;
    await FlareBottomSheet.prompt(
      context,
      title: _l.myRemarkName,
      initialValue: _m?.myRemarkName ?? '',
      placeholder: _l.remarkNamePlaceholder,
      maxLength: 20,
      allowEmpty: true,
      confirmText: _l.save,
      cancelText: _l.cancel,
      onSubmit: submit,
    );
  }

  Future<void> _editNickname() => _edit(
    FlareGroupEditKind.nickname,
    _l.myNickname,
    _m?.myNickname ?? '',
    report: widget.onUpdateMyNickname,
    placeholder:
        _l._nicknamePlaceholder ?? _strings.groupDetailNicknamePlaceholder,
    maxLength: 20,
  );
}
