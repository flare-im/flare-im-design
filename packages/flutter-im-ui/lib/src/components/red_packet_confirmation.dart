part of 'flare_red_packet_page.dart';

extension _PacketConfirmation on _FlareRedPacketPageState {
  String get _conversation => widget.conversationName?.trim().isNotEmpty == true
      ? widget.conversationName!.trim()
      : _prop('conversationName') ?? '';

  Map get _props {
    final props = widget.view.presentation?['props'];
    return props is Map ? props : const {};
  }

  String? _prop(String key) {
    final value = _props[key];
    return value is String && value.trim().isNotEmpty ? value : null;
  }

  String _target(FlareStrings strings) {
    final ids = _props['designatedUserIds'];
    if (ids is List && ids.firstOrNull is String)
      return _name(ids.first as String, strings);
    final target = _prop('conversationName') ?? _conversation;
    return target.isEmpty ? strings.displayNameUnknownUser : target;
  }

  String _kindTitle(FlareStrings strings, FlareRedPacketKind kind) =>
      switch (kind) {
        FlareRedPacketKind.lucky => strings.packetKindLucky,
        FlareRedPacketKind.normal => strings.packetKindNormal,
        FlareRedPacketKind.exclusive => strings.packetKindExclusive,
      };

  Future<bool> _confirm(String title, WidgetBuilder builder) async {
    if (_busy || _confirming || widget.onAction == null) return false;
    final scope = FlarePluginActionScope.of(context);
    final original = widget.view;
    final revision = widget.membersRevision;
    final viewer = widget.viewerId;
    final target = _conversation;
    _confirming = true;
    try {
      final approved = await FlareBottomSheet.show<bool>(
        context,
        scope: scope,
        title: title,
        showClose: true,
        maxHeightRatio: 0.95,
        builder: (sheet) => SingleChildScrollView(child: builder(sheet)),
      );
      return approved == true &&
          mounted &&
          scope?.revoked != true &&
          !_busy &&
          original == widget.view &&
          revision == widget.membersRevision &&
          viewer == widget.viewerId &&
          target == _conversation;
    } finally {
      _confirming = false;
    }
  }

  Future<void> _reviewDraft(
    FlareRedPacketComposePlan plan,
    FlareStrings strings,
  ) async {
    final draft = _draft(plan);
    final count = draft['shareCount'] as int;
    final shares = strings.packetShares.replaceAll('{count}', '$count');
    String money(String? minor) =>
        flareRedPacketMoney(minor, plan.scale, plan.currency) ?? '';
    final total = money(_totalMinor(plan));
    if (total.isEmpty) return;
    final recipient = _recipient?.name ?? _target(strings);
    final placeholder = plan.inputs
        .where((i) => i.id == 'greeting')
        .firstOrNull
        ?.placeholder;
    final approved = await _confirm(
      strings.packetPayTitle,
      (sheet) => FlareRedPacketReview(
        recipientName: recipient,
        amount: total,
        amountEach: _kind == FlareRedPacketKind.normal && count > 1
            ? money(flareRedPacketAmountMinor(_amount, plan.scale))
            : null,
        groupName: _kind == FlareRedPacketKind.exclusive ? _conversation : null,
        fundingLabel: _prop('fundingLabel') ?? strings.packetFunds,
        blessing: _greeting.trim().isEmpty
            ? placeholder ?? strings.packetDefaultGreeting
            : _greeting,
        kindLabel: '${_kindTitle(strings, _kind)} · $shares',
        submitLabel: strings.packetCheckout.replaceAll('{amount}', total),
        onSubmit: () => Navigator.of(sheet).pop(true),
        onEdit: () => Navigator.of(sheet).pop(false),
      ),
    );
    if (!approved || _validation(plan, strings) != null) return;

    widget.onAction?.call(
      plan.action.id,
      FlarePluginActionPayload(
        formValues: flarePluginFormValues(plan.inputs, draft),
      ),
    );
  }

  Widget _pendingSend(FlareStrings strings) {
    final observe = flareRedPacketObserve(widget.view)!;
    final journal = _props['journal'] as Map;
    final matches = _prop('commandId') == journal['commandId'];
    final raw = matches ? _prop('amount') : null;
    final amount = raw == null
        ? null
        : flareCurrencyAmountText(raw, _prop('currency') ?? '');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlareIcon(
          'clock',
          size: FlareSizes.componentMessageAvatarSize,
          color: FlareColors.of(context).textSecondary,
        ),
        const SizedBox(height: FlareSizes.spacingMd),
        Text(
          strings.packetUnknown,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: FlareSizes.fontSize4xl,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: FlareSizes.spacingSm),
        Text(strings.packetCheckSend, textAlign: TextAlign.center),
        const SizedBox(height: FlareSizes.spacingLg),
        if (amount != null)
          flareRedPacketSummary([
            (strings.packetDestination, _target(strings)),
            (strings.packetPaymentAmount, amount),
          ]),
        if (widget.error case final failure? when failure.isNotEmpty)
          FlareStatusBanner(text: failure, tone: FlareStatusTone.danger),
        const SizedBox(height: FlareSizes.spacingLg),
        FlareButton(
          label: observe.label,
          loading: _busy,
          disabled: widget.onAction == null || observe.disabledReason != null,
          onPressed: () => _run(observe),
        ),
        if (observe.disabledReason case final reason?) Text(reason),
      ],
    );
  }

  Future<void> _refund(
    FlareRedPacketDetailPlan plan,
    FlareStrings strings,
  ) async {
    final d = plan.details;
    String? money(String? minor) =>
        flareRedPacketMoney(minor, d.currencyExponent, d.currency);
    final expected = money(d.remainingMinor);
    final total = money(d.totalMinor);
    final paid = money(d.claimedMinor);
    final action = plan.cancelAction;
    if (action == null || expected == null || total == null || paid == null)
      return;
    final approved = await _confirm(
      strings.packetRefund,
      (sheet) => Padding(
        padding: const EdgeInsets.all(FlareSizes.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FlareIcon(
              'red-packet',
              size: FlareSizes.componentMessageAvatarSize,
              color: FlareColors.of(context).redPacketEnd,
            ),
            const SizedBox(height: FlareSizes.spacingMd),
            Text(
              strings.packetReturnTitle.replaceAll('{amount}', expected),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: FlareSizes.fontSize5xl,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: FlareSizes.spacingMd),
            Text(strings.packetReturnEstimate),
            const SizedBox(height: FlareSizes.spacingLg),
            flareRedPacketSummary([
              (strings.packetSent, total),
              (strings.packetPaid, paid),
              (strings.packetReturnTo, strings.packetOrigin),
            ]),
            const SizedBox(height: FlareSizes.spacingLg),
            Row(
              children: [
                Expanded(
                  child: FlareButton(
                    label: strings.packetStay,
                    variant: FlareButtonVariant.secondary,
                    onPressed: () => Navigator.of(sheet).pop(false),
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingMd),
                Expanded(
                  child: FlareButton(
                    label: strings.packetConfirmReturn,
                    variant: FlareButtonVariant.danger,
                    onPressed: () => Navigator.of(sheet).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (approved) _run(action);
  }
}
