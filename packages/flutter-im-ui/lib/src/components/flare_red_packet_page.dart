import 'dart:async';

import 'package:flutter/material.dart';

import '../models/contact_picker.dart';
import '../models/directory_data.dart'
    show FlareButtonVariant, FlareControlSize;
import '../models/plugin_view.dart';
import '../models/red_packet.dart';
import '../models/red_packet_page.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_bottom_sheet.dart';
import 'flare_button.dart';
import 'flare_contact_picker.dart';
import 'flare_plugin_view.dart';
import 'flare_red_packet_composer.dart';
import 'flare_red_packet_detail.dart';
import 'flare_red_packet_open_sheet.dart';
import 'flare_red_packet_review.dart';
import 'flare_status_banner.dart';
import 'flare_icon.dart';
import 'flare_red_packet_card.dart';
import 'plugin_action_scope.dart';
import 'red_packet_summary.dart';

part 'red_packet_confirmation.dart';
part 'red_packet_compose.dart';

/// `redPacket.compose` reviews the draft before dispatching prepare. The
/// payment provider owns authorization. An uncertain send only offers the
/// bound recovery action. A claim settles when the host re-reads the packet.
///
/// The renderer and resolved actions determine which UI is available.
/// All operations leave through [onAction], including a confirmed refund.
class FlareRedPacketPage extends StatefulWidget {
  const FlareRedPacketPage({
    super.key,
    required this.view,
    this.busyActionId,
    this.refreshing = false,
    this.error,
    this.formErrors = const [],
    this.settleToken = 0,
    this.members = const [],
    this.memberCount,
    this.conversationName,
    this.conversationAvatar,
    this.membersLoading = false,
    this.membersError,
    this.membersRevision = 0,
    this.onMemberSearch,
    this.onMembersRetry,
    this.resolveUser,
    this.viewerId,
    this.nowMs,
    this.onAction,
    this.onRefresh,
    this.onBack,
  });

  final FlarePluginViewModel view;
  final String? busyActionId;
  final bool refreshing;

  /// The settled action's failure.
  final String? error;
  final List<FlarePluginFormError> formErrors;
  final int settleToken;

  /// Who an exclusive packet may go to; also names the people shown.
  final List<FlarePluginMember> members;

  /// The group's size counting the viewer, from the host's own group or
  /// conversation data (never the length of [members]).
  final int? memberCount;
  final String? conversationName;
  final String? conversationAvatar;
  final bool membersLoading;
  final String? membersError;
  final int membersRevision;
  final ValueChanged<String>? onMemberSearch;
  final VoidCallback? onMembersRetry;
  final FlarePluginResolveUser? resolveUser;
  final String? viewerId;

  /// The details' clock (tests); null reads the plugin view clock.
  final int? nowMs;
  final FlarePluginActionCallback? onAction;

  /// Read the page again (after a claim whose outcome is unknown).
  final VoidCallback? onRefresh;

  /// Close the page (the open sheet's close key).
  final VoidCallback? onBack;

  /// The exclusive recipient key (tests).
  static const Key recipientKey = ValueKey('flare-red-packet-page-recipient');

  @override
  State<FlareRedPacketPage> createState() => _FlareRedPacketPageState();
}

typedef _Issue = ({FlareRedPacketField field, String text});

class _FlareRedPacketPageState extends State<FlareRedPacketPage> {
  // Compose.
  FlareRedPacketKind _kind = FlareRedPacketKind.normal;
  String _amount = '';
  int _count = 1;
  String _greeting = '';
  FlarePluginMember? _recipient;
  bool _attempted = false;
  bool _hostErrors = true;
  FlareRedPacketField? _focus;
  final _memberRevision = ValueNotifier(0);
  // Detail.
  bool _claimSent = false;
  bool _confirming = false;

  Map<String, FlarePluginUser> _people = const {};
  String _peopleKey = '';
  int _peopleEpoch = 0;
  // Always on: the overlay child is empty until the sheet opens.
  final _sheet = OverlayPortalController()..show();

  FlareRedPacketComposePlan? get _compose =>
      flareRedPacketComposePlan(widget.view);
  FlareRedPacketDetailPlan? get _detail =>
      flareRedPacketDetailPlan(widget.view);
  bool get _busy => widget.busyActionId != null || widget.refreshing;

  @override
  void initState() {
    super.initState();
    _reset();
    _resolvePeople();
  }

  @override
  void didUpdateWidget(FlareRedPacketPage old) {
    super.didUpdateWidget(old);
    final before = flareRedPacketComposePlan(old.view)?.action.id;
    final props = old.view.presentation?['props'];
    if (old.viewerId != widget.viewerId ||
        (props is Map && props['conversationId'] != _prop('conversationId'))) {
      _peopleKey = '';
      _people = {};
      _reset();
    } else if (_compose?.action.id != before) {
      _reset();
    }
    if (old.settleToken != widget.settleToken ||
        old.busyActionId != null && widget.busyActionId == null ||
        old.view != widget.view) {
      _claimSent = false;
    }
    if (old.membersRevision != widget.membersRevision) _recipient = null;
    if (old.settleToken != widget.settleToken) _hostErrors = true;
    if (!identical(old.members, widget.members) ||
        old.membersLoading != widget.membersLoading ||
        old.membersRevision != widget.membersRevision ||
        old.membersError != widget.membersError) {
      // The open picker reads current props.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _memberRevision.value++;
      });
    }
    _resolvePeople();
  }

  @override
  void dispose() {
    _peopleEpoch++;
    _memberRevision.dispose();
    super.dispose();
  }

  void _reset() {
    final plan = _compose;
    _kind = plan?.kinds.first ?? FlareRedPacketKind.normal;
    _amount = '';
    _count = 1;
    _greeting = plan?.greetingDefault ?? '';
    _recipient = null;
    _attempted = false;
    _focus = null;
  }

  void _edit(VoidCallback change) => setState(() {
    change();
    _hostErrors = false;
  });

  void _change(VoidCallback change) => setState(change);

  /// The plugin's own warnings (a danger or warning note) above the page.
  Widget? _notes() {
    final notes = [
      for (final block in widget.view.blocks)
        if (block is FlarePluginNoteBlock &&
            (block.tone == FlarePluginTone.danger ||
                block.tone == FlarePluginTone.warning))
          block,
    ];
    return notes.isEmpty
        ? null
        : FlarePluginView(
            view: FlarePluginViewModel(
              available: true,
              title: '',
              blocks: notes,
            ),
            embedded: true,
            showError: false,
          );
  }

  // ── review ────────────────────────────────────────────────────────────────

  Widget _review(FlareRedPacketReviewPlan plan, FlareStrings strings) {
    final kind = switch (plan.kind) {
      FlareRedPacketKind.lucky => strings.packetKindLucky,
      FlareRedPacketKind.normal => strings.packetKindNormal,
      FlareRedPacketKind.exclusive => strings.packetKindExclusive,
      null => null,
    };
    final shares = plan.shareCount;
    final kindLabel =
        plan.kindLabel ??
        (kind == null
            ? null
            : shares == null
            ? kind
            : '$kind · ${'$shares ${strings.packetCountUnit}'.trim()}');
    final error = widget.error ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?_notes(),
        FlareRedPacketReview(
          amount:
              flareCurrencyAmountText(plan.amount, plan.currency ?? '') ??
              plan.amount,
          kindLabel: kindLabel,
          recipientName: _target(strings),
          blessing: plan.blessing,
          submitLabel: plan.action.label.isEmpty ? null : plan.action.label,
          busy: _busy,
          error: plan.action.disabledReason ?? (error.isEmpty ? null : error),
          onSubmit: plan.action.disabledReason == null
              ? () => _run(plan.action)
              : null,
        ),
      ],
    );
  }

  // ── detail ────────────────────────────────────────────────────────────────

  void _resolvePeople() {
    final plan = _detail;
    final recipients = _props['designatedUserIds'];
    final ids = <String>{
      if (plan != null) ...[
        if (plan.senderId.isNotEmpty) plan.senderId,
        if (plan.details.claimsListed)
          for (final claim in plan.claims) claim.id,
        if (plan.details.viewerRole != FlareRedPacketViewerRole.ineligible)
          ...plan.designatedUserIds,
      ] else if (recipients is List)
        ...recipients.whereType<String>(),
    };
    final key = ids.join('\u0000');
    if (key == _peopleKey) return;
    _peopleKey = key;
    final epoch = ++_peopleEpoch;
    unawaited(() async {
      final found = <String, FlarePluginUser>{};
      for (final id in ids) {
        final local = widget.members.where((m) => m.userId == id).firstOrNull;
        if (local != null) {
          found[id] = FlarePluginUser(
            name: local.name,
            avatarUrl: local.avatarUrl,
          );
          continue;
        }
        try {
          final user = await widget.resolveUser?.call(id);
          if (user != null) found[id] = user;
        } catch (_) {
          // An unknown name reads as the kit's unknown user.
        }
      }
      if (mounted && epoch == _peopleEpoch) setState(() => _people = found);
    }());
  }

  String _name(String id, FlareStrings strings) =>
      _people[id]?.name ?? strings.displayNameUnknownUser;

  void _run(FlarePluginAction action) {
    if (!_busy && action.disabledReason == null)
      widget.onAction?.call(action.id, const FlarePluginActionPayload());
  }

  Widget _envelope(
    FlareRedPacketDetailPlan plan,
    FlareStrings strings,
    FlareRedPacketOpenState state,
  ) {
    final error = widget.error ?? '';
    final observe = plan.observeAction;
    final blocked = plan.claimAction?.disabledReason;
    final pending =
        plan.claimPending ||
        (error.isNotEmpty || blocked != null) &&
            state == FlareRedPacketOpenState.ready;
    final opening = _busy || _claimSent;
    final phase = pending
        ? FlareRedPacketOpenState.error
        : opening && state == FlareRedPacketOpenState.ready
        ? FlareRedPacketOpenState.opening
        : state;
    return OverlayPortal(
      controller: _sheet,
      overlayChildBuilder: (_) => Positioned.fill(
        child: FlareRedPacketOpenSheet(
          senderName: _name(plan.senderId, strings),
          senderAvatar: _people[plan.senderId]?.avatarUrl,
          blessing: plan.details.greeting,
          kindLabel: _kindTitle(strings, plan.details.kind),
          state: phase,
          message: switch (phase) {
            FlareRedPacketOpenState.error => blocked ?? strings.packetWaiting,
            FlareRedPacketOpenState.refunded
                when plan.details.status == FlareRedPacketStatus.closing =>
              strings.packetClosing,
            FlareRedPacketOpenState.notEligible => strings.packetPrivate,
            FlareRedPacketOpenState.expired => strings.packetLate,
            FlareRedPacketOpenState.finished => strings.packetEmpty,
            _ => null,
          },
          reviewOnError: pending,
          canViewDetails: false,
          onOpen: () {
            final action = plan.claimAction;
            if (phase != FlareRedPacketOpenState.ready ||
                _busy ||
                _claimSent ||
                action == null ||
                widget.onAction == null)
              return;
            setState(() => _claimSent = true);
            _run(action);
          },
          onViewDetails: opening || observe?.disabledReason != null
              ? null
              : observe == null
              ? widget.onRefresh
              : () => _run(observe),
          onClose: widget.onBack,
        ),
      ),
      child: const SizedBox.shrink(),
    );
  }

  Widget _details(FlareRedPacketDetailPlan plan, FlareStrings strings) {
    if (plan.envelope case final phase?) return _envelope(plan, strings, phase);
    final details = plan.details;
    final error = widget.error ?? '';
    final wallet = plan.walletAction;
    final sender = _people[plan.senderId];
    final designated = plan.designatedUserIds.firstOrNull;
    final owner = details.viewerRole == FlareRedPacketViewerRole.sender;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error.isNotEmpty) ...[
            FlareStatusBanner(
              text: plan.paidClaimPending
                  ? strings.packetClaimPendingReview
                  : error,
              tone: plan.paidClaimPending
                  ? FlareStatusTone.warning
                  : FlareStatusTone.danger,
            ),
            const SizedBox(height: FlareSizes.spacingMd),
          ],
          FlareRedPacketDetail(
            senderName: _name(plan.senderId, strings),
            senderAvatar: sender?.avatarUrl,
            details: details,
            designatedName: designated == null
                ? null
                : _people[designated]?.name,
            claims: [
              for (final row in plan.claims)
                FlareRedPacketClaim(
                  id: row.id,
                  name: _name(row.id, strings),
                  avatar: _people[row.id]?.avatarUrl,
                  amountMinor: row.amountMinor,
                  claimedAtMs: row.claimedAtMs,
                  best: row.best,
                ),
            ],
            nowMs: widget.nowMs,
            onDeposited:
                wallet == null || _busy || wallet.disabledReason != null
                ? null
                : () => _run(wallet),
          ),
          if (owner &&
              plan.cancelAction != null &&
              details.status == FlareRedPacketStatus.open &&
              details.remainingMinor != null &&
              details.claimedMinor != null &&
              details.totalMinor != null) ...[
            const SizedBox(height: FlareSizes.spacingLg),
            FlareButton(
              label: strings.packetRefund,
              variant: FlareButtonVariant.secondary,
              block: true,
              loading: _busy,
              disabled:
                  widget.onAction == null ||
                  plan.cancelAction?.disabledReason != null,
              onPressed: () => unawaited(_refund(plan, strings)),
            ),
            if (plan.cancelAction?.disabledReason case final reason?)
              Text(reason),
          ],
          if (owner && details.status == FlareRedPacketStatus.closing) ...[
            const SizedBox(height: FlareSizes.spacingLg),
            FlareButton(
              label: strings.packetRefreshReturn,
              variant: FlareButtonVariant.secondary,
              block: true,
              loading: _busy,
              disabled: widget.onRefresh == null,
              onPressed: widget.onRefresh,
            ),
          ],
        ],
      ),
    );
  }

  /// The actions this page does not run itself, as the generic list.
  Widget? _rest(List<String> owned) {
    final view = widget.view;
    final actions = view.actions.where((a) => !owned.contains(a.id)).toList();
    final menu = view.menuActions.where((a) => !owned.contains(a.id)).toList();
    if (actions.isEmpty && menu.isEmpty) return null;
    return FlarePluginView(
      view: FlarePluginViewModel(
        available: view.available,
        title: '',
        actions: actions,
        menuActions: menu,
        inputs: view.inputs,
        unavailableReason: view.unavailableReason,
      ),
      embedded: true,
      actionLayout: FlarePluginActionLayout.list,
      showError: false,
      busyActionId: widget.busyActionId,
      formErrors: widget.formErrors,
      settleToken: widget.settleToken,
      resolveUser: widget.resolveUser,
      viewerId: widget.viewerId,
      members: widget.members,
      membersLoading: widget.membersLoading,
      membersRevision: widget.membersRevision,
      membersError: widget.membersError,
      onMemberSearch: widget.onMemberSearch,
      onMembersRetry: widget.onMembersRetry,
      onAction: widget.onAction,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    if (flareRedPacketSendPending(widget.view)) return _pendingSend(strings);
    final compose = _compose;
    final review = compose == null
        ? flareRedPacketReviewPlan(widget.view)
        : null;
    final detail = compose == null && review == null ? _detail : null;
    final Widget body;
    final List<String> owned;
    if (compose != null) {
      body = _composer(compose, strings);
      owned = [compose.action.id];
    } else if (review != null) {
      body = _review(review, strings);
      owned = review.ownedActionIds;
    } else if (detail != null) {
      body = _details(detail, strings);
      if (detail.envelope != null ||
          detail.details.status == FlareRedPacketStatus.closing)
        return body;
      owned = detail.ownedActionIds;
    } else {
      // Not a red packet page: the host draws the generic document instead.
      return const SizedBox.shrink();
    }
    final rest = _rest(owned);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        body,
        if (rest != null) ...[
          const SizedBox(height: FlareSizes.spacingLg),
          rest,
        ],
      ],
    );
  }
}
