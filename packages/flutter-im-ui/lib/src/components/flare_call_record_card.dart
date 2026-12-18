import 'package:flutter/material.dart';

import '../models/call_record.dart';
import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_call_controls.dart';
import 'flare_icon.dart';
import 'flare_message_card_shell.dart';
import 'flare_modal.dart';

/// Trusted conversation and timeline labels around a plugin-rendered record.
/// The call payload supplies neither the peer's display name nor the timestamp.
class FlareCallRecordDetails extends InheritedWidget {
  const FlareCallRecordDetails({
    super.key,
    required this.peer,
    required this.timeLabel,
    required super.child,
  });

  final String peer;
  final String? timeLabel;

  @override
  bool updateShouldNotify(FlareCallRecordDetails oldWidget) =>
      peer != oldWidget.peer || timeLabel != oldWidget.timeLabel;
}

/// The call record in the chat timeline — the media icon, one
/// viewer-relative status line, the media name and at most one action.
/// Completed direct calls include direction. Joining and calling back both
/// require confirmation while the same action remains available.
/// Spec: Call/CallRecordCard (`FlareCallRecordCard`); the rules are the shared
/// table `spec/call-record-vectors.json` ([flareCallRecordStatus],
/// [flareCallRecordTone], [flareCallRecordAction]).
///
/// Presentational only: the host maps the call plugin's record and the
/// viewer's own facts onto these fields, and owns what [onJoin] and
/// [onCallBack] do. [canJoin] (a group call in progress the viewer is not in)
/// and [canCallBack] (calls available for this conversation) are the host's
/// decisions; [disabled] (the plugin is unavailable) keeps the record and
/// drops the action, and [busy] shows the action in progress without taking
/// another tap.
///
/// The card is the message's card surface ([FlareMessageCardShell], at most
/// `richCardWidth` like every card): the timeline draws no bubble around it,
/// and a quoted reply ([FlareCardQuote]) sits inside the shell.
class FlareCallRecordCard extends StatefulWidget {
  const FlareCallRecordCard({
    super.key,
    required this.media,
    required this.scope,
    required this.state,
    this.endReason,
    this.durationSeconds,
    this.joinedCount,
    this.initiatorName,
    required this.viewerIsInitiator,
    required this.canJoin,
    required this.canCallBack,
    this.disabled = false,
    this.busy = false,
    this.onJoin,
    this.onCallBack,
  });

  final FlareCallMode media;
  final FlareCallRecordScope scope;
  final FlareCallRecordState state;

  /// Why an ended call ended; null reads completed.
  final FlareCallEndReason? endReason;

  /// Talk time of a completed call, in seconds.
  final int? durationSeconds;

  /// People in a group call in progress.
  final int? joinedCount;
  final String? initiatorName;
  final bool viewerIsInitiator;
  final bool canJoin;
  final bool canCallBack;
  final bool disabled;
  final bool busy;
  final VoidCallback? onJoin;
  final VoidCallback? onCallBack;

  /// Key of the media icon disc, for tests.
  static const Key iconKey = Key('flare-call-record-card-icon');

  /// Key of the action button, for tests.
  static const Key actionKey = Key('flare-call-record-card-action');

  /// The status line this card shows.
  FlareCallRecordStatus get status => flareCallRecordStatus(
    scope: scope,
    state: state,
    viewerIsInitiator: viewerIsInitiator,
    endReason: endReason,
    durationSeconds: durationSeconds,
    joinedCount: joinedCount,
  );

  /// The action this card offers, or null.
  FlareCallRecordAction? get action => flareCallRecordAction(
    scope: scope,
    state: state,
    canJoin: canJoin,
    canCallBack: canCallBack,
    disabled: disabled,
  );

  /// The status line's copy in [strings].
  String statusFor(FlareStrings strings) => flareCallRecordStatusText(
    strings,
    status,
    joinedCount: joinedCount,
    durationSeconds: durationSeconds,
  );

  @override
  State<FlareCallRecordCard> createState() => _FlareCallRecordCardState();

  String _mediaName(FlareStrings strings) => media == FlareCallMode.video
      ? strings.callRecordVideo
      : strings.callRecordVoice;

  String _mediaLabel(FlareStrings strings) {
    final name = _mediaName(strings);
    final detail = scope == FlareCallRecordScope.single
        ? (viewerIsInitiator
              ? strings.callRecordDirectionOutgoing
              : strings.callRecordDirectionIncoming)
        : switch (initiatorName) {
            final value? when value.isNotEmpty =>
              strings.callRecordStartedBy.replaceFirst('{name}', value),
            _ => '',
          };
    return detail.isEmpty ? name : '$name · $detail';
  }

  bool get _inspectOnly =>
      scope == FlareCallRecordScope.group &&
      state == FlareCallRecordState.ended &&
      !disabled;

  Widget _buildCard(BuildContext context, VoidCallback? activate) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final text = statusFor(strings);
    final danger = flareCallRecordTone(status) == FlareCallRecordTone.danger;
    final action = this.action;
    final mediaText = _mediaLabel(strings);
    final accent = danger ? colors.error : colors.primary;
    final ink = danger ? colors.errorText : colors.primaryText;

    final card = Semantics(
      container: true,
      label: mediaText,
      value: text,
      button: activate != null,
      hint: activate != null && action == FlareCallRecordAction.callBack
          ? strings.callRecordCallBack
          : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: action == FlareCallRecordAction.callBack ? actionKey : null,
          onTap: activate,
          borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
          child: FlareMessageCardShell(
            padding: EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingSm,
              vertical:
                  activate != null && action == FlareCallRecordAction.callBack
                  ? FlareSizes.spacing2xs
                  : FlareSizes.spacingXs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Container(
                    key: iconKey,
                    width: FlareSizes.controlHeightSm,
                    height: FlareSizes.controlHeightSm,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: FlareOpacity.tintWeak),
                      shape: BoxShape.circle,
                    ),
                    child: FlareIcon(
                      media == FlareCallMode.video ? 'video' : 'phone',
                      size: FlareSizes.iconSizeMd,
                      color: ink,
                    ),
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingSm),
                Flexible(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          text,
                          softWrap: true,
                          style: TextStyle(
                            color: danger
                                ? colors.errorText
                                : colors.textPrimary,
                            fontSize: FlareSizes.fontSizeXl,
                            fontWeight: FontWeight.w700,
                            height: FlareSizes.lineHeightSnug,
                          ),
                        ),
                        const SizedBox(height: FlareSizes.spacing3xs),
                        Text(
                          mediaText,
                          style: TextStyle(
                            color: colors.textTertiary,
                            fontSize: FlareSizes.fontSizeSm,
                            height: FlareSizes.lineHeightSnug,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (action == FlareCallRecordAction.join && onJoin != null) ...[
                  const SizedBox(width: FlareSizes.spacingSm),
                  FlareTheme(
                    colors: colors.copyWith(
                      bgSecondary: Color.alphaBlend(
                        colors.primary.withValues(alpha: .12),
                        colors.bgPrimary,
                      ),
                      borderPrimary: Colors.transparent,
                      textPrimary: colors.primaryText,
                    ),
                    child: FlareButton(
                      key: actionKey,
                      label: strings.callRecordJoin,
                      variant: FlareButtonVariant.secondary,
                      size: FlareControlSize.sm,
                      loading: busy,
                      onPressed: activate,
                    ),
                  ),
                ] else if (action == FlareCallRecordAction.callBack ||
                    _inspectOnly) ...[
                  const SizedBox(width: FlareSizes.spacingSm),
                  FlareIcon(
                    'chevron-right',
                    size: FlareSizes.iconSizeSm,
                    color: colors.textSecondary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return action == FlareCallRecordAction.callBack
        ? ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: FlareSizes.touchTarget,
            ),
            child: card,
          )
        : card;
  }
}

class _FlareCallRecordCardState extends State<FlareCallRecordCard> {
  bool _confirming = false;
  ModalRoute<dynamic>? _dialog;

  @override
  void dispose() {
    _closeDialog();
    super.dispose();
  }

  // A revoked record can disappear underneath its root navigator dialog.
  void _closeDialog() {
    final route = _dialog;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
  }

  Future<bool?> _ask(WidgetBuilder builder) => FlareModal.show<bool>(
    context,
    builder: (ctx) {
      _dialog = ModalRoute.of(ctx);
      if (!mounted) {
        _closeDialog();
        return const SizedBox.shrink();
      }
      return builder(ctx);
    },
  );

  Future<bool?> _details(FlareCallRecordDetails info, FlareStrings strings) =>
      _ask(
        (ctx) => FlareModal(
          title: '${strings.callRecordDetails} · ${widget._mediaName(strings)}',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(info.peer),
              if (info.timeLabel case final time?) Text(time),
              Text(widget.statusFor(strings)),
            ],
          ),
          footer: [
            FlareButton(
              label: strings.cancel,
              variant: FlareButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            FlareButton(
              label: strings.callRecordCallBack,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      );

  VoidCallback? get _handler => widget.busy
      ? null
      : switch (widget.action) {
          FlareCallRecordAction.join => widget.onJoin,
          FlareCallRecordAction.callBack => widget.onCallBack,
          null => null,
        };

  Future<void> _activate() async {
    if (_confirming || (_handler == null && !widget._inspectOnly)) return;
    _confirming = true;
    final strings = FlareStrings.of(context);
    final action = widget.action;
    final join = action == FlareCallRecordAction.join;
    final title = join ? strings.callRecordDetails : strings.callRecordCallBack;
    final media = widget._mediaName(strings);
    final detail = join
        ? widget.statusFor(strings)
        : strings.callRecordConfirmCallBack;
    try {
      if (widget._inspectOnly) {
        await _ask(
          (ctx) => FlareModal(
            title: '${strings.callRecordDetails} · $media',
            child: Text(widget.statusFor(strings)),
            footer: [
              FlareButton(
                label: strings.close,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        );
        return;
      }
      final info = context
          .getInheritedWidgetOfExactType<FlareCallRecordDetails>();
      if (!join && info != null) {
        final proceed = await _details(info, strings);
        if (!mounted ||
            proceed != true ||
            widget.action != action ||
            _handler == null)
          return;
      }
      final confirmed = await _ask(
        (routeContext) => FlareModal(
          title: '$title · $media',
          child: Text(detail),
          footer: [
            FlareButton(
              label: strings.cancel,
              variant: FlareButtonVariant.secondary,
              onPressed: () => Navigator.of(routeContext).pop(false),
            ),
            FlareButton(
              label: join ? strings.callRecordJoinCall : strings.confirm,
              onPressed: () => Navigator.of(routeContext).pop(true),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted && widget.action == action) {
        _handler?.call();
      }
    } finally {
      _confirming = false;
      _dialog = null;
    }
  }

  @override
  Widget build(BuildContext context) => widget._buildCard(
    context,
    _handler != null || (widget._inspectOnly && !widget.busy)
        ? _activate
        : null,
  );
}
