import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../models/connection_notice.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'connection_follower.dart';
import 'flare_content_transition.dart';
import 'flare_icon_button.dart' show FlareHeaderIconScope;
import 'flare_overlay.dart' show flareReduceMotion;
import 'flare_status_banner.dart';

/// The connection strip (L2, L3) an app places once, at the top of the
/// conversation list. Spec: IM/ConnectionNotice (`FlareConnectionNotice`).
///
/// The host hands in the core SDK's connection status (`connection://status`)
/// as it arrives; what shows when is [FlareConnectionNoticeTracker]'s call
/// (`spec/connection-notice-vectors.json`, the same in every kit); the title
/// slot's label (L1) is [FlareConnectionLabel]. The strip is one line of fixed
/// height whatever its words and action, and opens and closes with a height
/// transition of [FlareMotion.normal] (none under reduced motion), so it moves
/// the list once per outage and never jumps. An action is drawn only when the
/// host passes its handler. The words are announced when they change.
class FlareConnectionNotice extends StatefulWidget {
  const FlareConnectionNotice({
    super.key,
    required this.status,
    this.floating = false,
    this.onRetry,
    this.onSignIn,
    this.onUpdate,
    this.onDiagnose,
  });

  /// The latest `connection://status`; null before the SDK has reported one.
  final FlareConnectionStatus? status;

  /// Hang the strip over the content ([FlareStatusBanner.floating]).
  final bool floating;

  /// Start a round now (the SDK's `connection.reconnectNow`), offered once
  /// rounds keep failing on a working network.
  final VoidCallback? onRetry;

  /// Sign in again, offered when the session was kicked or expired.
  final VoidCallback? onSignIn;

  /// Open the app update, offered when the server requires a newer app.
  final VoidCallback? onUpdate;

  /// Open the network diagnostics, offered while the service is unavailable.
  final VoidCallback? onDiagnose;

  /// The strip's one-line height: its action key (44 on a phone, 36 wider)
  /// and the strip's padding.
  static double stripHeight(BuildContext context) =>
      (FlareHeaderIconScope.phoneWidth(context)
          ? FlareSizes.touchTargetMin
          : FlareSizes.controlHeightMd) +
      2 * FlareSizes.spacingSm;

  @override
  State<FlareConnectionNotice> createState() => _FlareConnectionNoticeState();
}

class _FlareConnectionNoticeState extends State<FlareConnectionNotice>
    with FlareConnectionFollower<FlareConnectionNotice> {
  String? _announced;

  @override
  FlareConnectionStatus? get connectionStatus => widget.status;

  VoidCallback? _handler(FlareConnectionNoticeAction? action) =>
      switch (action) {
        FlareConnectionNoticeAction.retry => widget.onRetry,
        FlareConnectionNoticeAction.signIn => widget.onSignIn,
        FlareConnectionNoticeAction.update => widget.onUpdate,
        FlareConnectionNoticeAction.diagnose => widget.onDiagnose,
        null => null,
      };

  void _announce(String? message) {
    if (message == _announced) return;
    _announced = message;
    if (message == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          message != _announced ||
          !(MediaQuery.maybeSupportsAnnounceOf(context) ?? false)) {
        return;
      }
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    final colors = FlareColors.of(context);
    final model = connectionModel;
    final perform = _handler(model.action);
    final message = model.message(strings);
    _announce(model.visible ? message : null);
    final banner = FlareStatusBanner(
      text: message ?? '',
      tone: model.tone == FlareConnectionNoticeTone.danger
          ? FlareStatusTone.danger
          : FlareStatusTone.neutral,
      pulse: model.tone == FlareConnectionNoticeTone.neutral,
      actionText: perform == null || model.action == null
          ? null
          : flareConnectionActionLabel(model.action!, strings),
      onAction: perform,
      floating: widget.floating,
      // Above the list, the strip runs across the pane, not a card in it.
      strip: !widget.floating,
      maxLines: 1,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (model.badge)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Container(
              key: const ValueKey('flare-connection-notice-badge'),
              padding: const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingSm,
                vertical: FlareSizes.spacing3xs,
              ),
              decoration: BoxDecoration(
                color: colors.warning.withValues(alpha: FlareOpacity.tintWeak),
                borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
              ),
              child: Text(
                strings.connectionDevelopmentMode,
                style: TextStyle(
                  color: colors.warningText,
                  fontSize: FlareSizes.fontSizeXs,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        if (model.badge && model.visible)
          const SizedBox(height: FlareSizes.spacingXs),
        AnimatedSize(
          duration: flareReduceMotion(context)
              ? Duration.zero
              : FlareMotion.normal,
          curve: FlareMotion.normalCurve,
          alignment: AlignmentDirectional.topCenter,
          child: !model.visible
              ? const SizedBox(width: double.infinity)
              : FlareContentTransition(
                  changeKey: (model.text, model.action),
                  child: widget.floating
                      ? banner
                      : SizedBox(
                          key: const ValueKey('flare-connection-notice-strip'),
                          height: FlareConnectionNotice.stripHeight(context),
                          child: banner,
                        ),
                ),
        ),
      ],
    );
  }
}
