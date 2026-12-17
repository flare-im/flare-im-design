part of 'flare_red_packet_page.dart';

extension _PacketCompose on _FlareRedPacketPageState {
  int? get _memberCount {
    final fromView = _props['memberCount'];
    final fromHost = widget.memberCount;
    if (fromView is! int || fromView <= 0) return fromHost;
    return fromHost != null && fromHost > 0 && fromHost < fromView
        ? fromHost
        : fromView;
  }

  String? _totalMinor(FlareRedPacketComposePlan plan) {
    final minor = flareRedPacketAmountMinor(_amount, plan.scale);
    if (minor == null) return null;
    if (_kind != FlareRedPacketKind.normal || plan.kinds.length == 1) {
      return minor;
    }
    return (BigInt.parse(minor) * BigInt.from(_count > 0 ? _count : 0))
        .toString();
  }

  Map<String, Object?> _draft(FlareRedPacketComposePlan plan) {
    final greeting = _greeting.trim();
    return {
      'kind': _kind.name,
      'amount': _amount,
      'shareCount':
          _kind == FlareRedPacketKind.exclusive || plan.kinds.length == 1
          ? 1
          : _count,
      'greeting': greeting.isEmpty ? plan.greetingDefault : _greeting,
      'designatedUserIds': [?_recipient?.userId],
    };
  }

  static FlareRedPacketField _fieldFor(String input) => switch (input) {
    'amount' => FlareRedPacketField.amount,
    'shareCount' => FlareRedPacketField.count,
    'greeting' => FlareRedPacketField.greeting,
    'designatedUserIds' => FlareRedPacketField.recipient,
    _ => FlareRedPacketField.form,
  };

  String _issueText(
    FlareRedPacketComposePlan plan,
    FlarePluginFormIssue issue,
    String inputId,
    FlareStrings strings,
  ) {
    // §4.2: a missing exclusive recipient reads 请选择发给谁, not "<label>: 必填" (as Vue, Compose).
    if (_fieldFor(inputId) == FlareRedPacketField.recipient &&
        (issue == FlarePluginFormIssue.required ||
            issue == FlarePluginFormIssue.tooFewItems)) {
      return strings.packetChooseRecipient;
    }
    final input = plan.inputs.where((i) => i.id == inputId).firstOrNull;
    final text = flarePluginIssueText(issue, input, strings);
    return input == null ? text : '${input.label}: $text';
  }

  String _rangeText(FlareRedPacketComposePlan plan, FlareStrings strings) {
    final rules = plan.money.money;
    return strings.pluginFormMoneyRange
        .replaceAll('{min}', rules?.min ?? '')
        .replaceAll('{max}', rules?.max ?? '')
        .replaceAll('{currency}', plan.currency);
  }

  _Issue? _validation(FlareRedPacketComposePlan plan, FlareStrings strings) {
    final draft = _draft(plan);
    for (final input in flarePluginVisibleInputs(plan.inputs, draft)) {
      final value = draft[input.id];
      final count =
          input.id == 'shareCount' && input.kind == FlarePluginInputKind.number;
      if (count && value is int) {
        final limits = [
          if (input.max case final max? when max > 0) max.toInt(),
          ?plan.maxRecipients,
          if (_memberCount case final n? when n > 0) n,
        ];
        if (limits.isNotEmpty) {
          final max = limits.reduce((a, b) => a < b ? a : b);
          if (value > max) {
            return (
              field: FlareRedPacketField.count,
              text: strings.packetCountLimit.replaceAll('{n}', '$max'),
            );
          }
        }
      }
      // The composer's empty count is 0; the generic check only asks for a
      // number, so the declared range is checked here before any payment.
      final issue = count
          ? (value is! int || value <= 0
                ? FlarePluginFormIssue.required
                : (input.min != null && value < input.min!) ||
                      (input.max != null && value > input.max!)
                ? FlarePluginFormIssue.outOfRange
                : null)
          : flarePluginCheckInput(input, value);
      if (issue == null) continue;
      if (input.kind == FlarePluginInputKind.money &&
          input.money?.min != null &&
          input.money?.max != null) {
        return (field: _fieldFor(input.id), text: _rangeText(plan, strings));
      }
      return (
        field: _fieldFor(input.id),
        text: _issueText(plan, issue, input.id, strings),
      );
    }
    if (_greeting.characters.length > 64)
      return (field: FlareRedPacketField.greeting, text: strings.packetTooLong);
    final max = plan.money.money?.max;
    final maxMinor = max == null
        ? null
        : flareRedPacketAmountMinor(max, plan.scale);
    final total = _totalMinor(plan);
    if (total == null ||
        BigInt.parse(total) <
            BigInt.from(_kind == FlareRedPacketKind.lucky ? _count : 1)) {
      return (
        field: FlareRedPacketField.amount,
        text: strings.packetMinimum.replaceAll(
          '{money}',
          flareRedPacketMoney('1', plan.scale, plan.currency)!,
        ),
      );
    }
    if (maxMinor != null && BigInt.parse(total) > BigInt.parse(maxMinor)) {
      return (
        field: FlareRedPacketField.amount,
        text: '${strings.packetFieldTotal}: ${_rangeText(plan, strings)}',
      );
    }
    return null;
  }

  _Issue? _shownIssue(FlareRedPacketComposePlan plan, FlareStrings strings) {
    final error = widget.error;
    if (error != null && error.isNotEmpty) {
      return (field: FlareRedPacketField.form, text: error);
    }
    if (_hostErrors && widget.formErrors.isNotEmpty) {
      final first = widget.formErrors.first;
      return (
        field: _fieldFor(first.input),
        text: _issueText(plan, first.issue, first.input, strings),
      );
    }
    if (_kind == FlareRedPacketKind.exclusive && _recipient == null) {
      return (
        field: FlareRedPacketField.recipient,
        text: strings.packetChooseRecipient,
      );
    }
    return _attempted || _amount.isNotEmpty ? _validation(plan, strings) : null;
  }

  void _submit(FlareRedPacketComposePlan plan, FlareStrings strings) {
    if (_busy || plan.action.disabledReason != null) return;
    final issue = _validation(plan, strings);
    _change(() {
      _attempted = true;
      if (issue != null && issue.field != FlareRedPacketField.form) {
        _focus = issue.field;
      }
    });
    if (issue != null) return;
    unawaited(_reviewDraft(plan, strings));
  }

  Future<void> _pickRecipient(FlareStrings strings) async {
    if (_busy) return;
    final revision = widget.membersRevision;
    widget.onMemberSearch?.call('');
    final picked = await FlareBottomSheet.show<List<FlareContactPickerEntry>>(
      context,
      title: strings.packetPick,
      scope: FlarePluginActionScope.of(context),
      fill: true,
      listenable: _memberRevision,
      builder: (sheetContext) => FlareContactPicker(
        groups: [
          FlareContactPickerGroup(
            id: 'members',
            entries: [
              for (final m in widget.members)
                if (m.userId != widget.viewerId)
                  FlareContactPickerEntry(
                    subtitle: m.userId == _recipient?.userId
                        ? strings.selectedSuffix
                        : null,
                    userId: m.userId,
                    name: m.name,
                    avatarUrl: m.avatarUrl,
                  ),
            ],
          ),
        ],
        title: strings.packetPick,
        loading: widget.membersLoading,
        error: widget.membersError,
        onSearch: widget.onMemberSearch,
        onRetry: widget.onMembersRetry,
        onSelect: (chosen) => Navigator.of(sheetContext).pop(chosen),
        onCancel: () => Navigator.of(sheetContext).pop(),
      ),
    );
    final entry = picked?.firstOrNull;
    if (entry == null ||
        !mounted ||
        revision != widget.membersRevision ||
        entry.userId == widget.viewerId ||
        _kind != FlareRedPacketKind.exclusive)
      return;
    _edit(
      () => _recipient = FlarePluginMember(
        userId: entry.userId,
        name: entry.name,
        avatarUrl: entry.avatarUrl,
      ),
    );
  }

  Widget _composer(FlareRedPacketComposePlan plan, FlareStrings strings) {
    final issue = _shownIssue(plan, strings);
    final total =
        flareRedPacketMoney(
          _totalMinor(plan) ?? '0',
          plan.scale,
          plan.currency,
        ) ??
        '';
    final symbol = flareRedPacketCurrencySymbols[plan.currency.toUpperCase()];
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?_notes(),
        FlareRedPacketComposer(
          conversationName: _conversation,
          conversationAvatar: widget.conversationAvatar,
          kinds: plan.kinds,
          kind: _kind,
          amount: _amount,
          currencyExponent: plan.scale,
          currencySymbol: symbol,
          count: _count,
          greeting: _greeting,
          // A group's head count under the count row (packetGroupMembers).
          memberCount: plan.kinds.length > 1 ? _memberCount : null,
          total: total,
          busy: _busy,
          locked: plan.action.disabledReason != null,
          error: plan.action.disabledReason ?? issue?.text,
          errorField: plan.action.disabledReason != null
              ? FlareRedPacketField.form
              : issue?.field,
          focusField: _focus,
          submitLabel: plan.action.label.isEmpty ? null : plan.action.label,
          recipient: FlareButton(
            key: FlareRedPacketPage.recipientKey,
            label: _recipient?.name ?? strings.packetMember,
            size: FlareControlSize.sm,
            variant: FlareButtonVariant.text,
            disabled: _busy,
            onPressed: () => unawaited(_pickRecipient(strings)),
          ),
          onKindChange: (kind) => _edit(() {
            if (_kind == kind) return;
            _kind = kind;
            _amount = '';
            _recipient = null;
            _attempted = false;
            _focus = null;
            if (kind == FlareRedPacketKind.exclusive) _count = 1;
          }),
          onAmountChange: (amount) => _edit(() => _amount = amount),
          onCountChange: (count) => _edit(() => _count = count),
          onGreetingChange: (greeting) => _edit(() => _greeting = greeting),
          onSubmit: () => _submit(plan, strings),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 830) return body;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: body),
            const SizedBox(width: FlareSizes.spacing2xl),
            SizedBox(
              width: FlareSizes.componentRedPacketEnvelopeWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: FlareSizes.spacingLg),
                  Text(strings.packetPreview),
                  const SizedBox(height: FlareSizes.spacingLg),
                  FlareRedPacketCard(
                    blessing: _greeting.trim().isEmpty
                        ? strings.packetDefaultGreeting
                        : _greeting.trim(),
                    kind: _kind,
                    brandName: _prop('brandName'),
                    statusLabel: strings.packetReady,
                  ),
                  const SizedBox(height: FlareSizes.spacingMd),
                  Text(strings.packetHidden),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
