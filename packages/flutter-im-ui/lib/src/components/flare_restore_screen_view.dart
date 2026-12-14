import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../models/directory_data.dart';
import '../models/restore_screen.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_brand_logo.dart';
import 'flare_button.dart';
import 'flare_screen.dart';

/// The text of a restore status (app copy `restore.*`).
String flareRestoreStatusText(
  FlareRestoreStatus status,
  FlareAppStrings copy,
) => switch (status) {
  FlareRestoreStatus.restoreInProgress => copy.restoreInProgress,
  FlareRestoreStatus.restoreSlow => copy.restoreSlow,
  FlareRestoreStatus.restoreFailedTitle => copy.restoreFailedTitle,
  FlareRestoreStatus.sessionExpiredTitle => copy.restoreExpiredTitle,
};

/// The app's own account-restore pages (spec/restore-screen-vectors.json):
/// the waiting page (brand logo, product name, a small ring and one status
/// line), the retry page after a failed attempt and the sign-in-again page
/// once the session is no longer valid. The host replaces it with its
/// destination or sign-in page for [FlareRestoreScreenKind.none] and
/// [FlareRestoreScreenKind.signIn]; it draws nothing for those.
///
/// The waiting page offers nothing to do, even once its line says it is
/// slow. An error page puts focus on its title and reports its action; the
/// retry page also offers 「使用其他账号登录」, reported as
/// [FlareRestoreAction.signIn]: both lead to the host's normal sign-in.
/// [description] is an optional line under an error page's title (why the
/// session ended). A screen reader hears the status line when it appears and
/// when it changes; the logo and the ring stay out of the tree. Long copy
/// and large text wrap and scroll. Spec: App/RestoreScreen.
class FlareRestoreScreenView extends StatefulWidget {
  const FlareRestoreScreenView({
    super.key,
    required this.screen,
    this.onAction,
    this.description,
  });

  final FlareRestoreScreen screen;
  final ValueChanged<FlareRestoreAction>? onAction;
  final String? description;

  @override
  State<FlareRestoreScreenView> createState() => _FlareRestoreScreenViewState();
}

class _FlareRestoreScreenViewState extends State<FlareRestoreScreenView> {
  final FocusNode _title = FocusNode(debugLabel: 'restore title');
  String? _announced;
  FlareRestoreScreenKind? _focusedKind;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _afterFrame(String? waiting) {
    final kind = widget.screen.kind;
    final error = widget.screen.action != null;
    final announce = waiting != null && waiting != _announced;
    final focus = error && _focusedKind != kind;
    _announced = waiting;
    if (!error) _focusedKind = null;
    if (focus) _focusedKind = kind;
    if (!announce && !focus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (focus) _title.requestFocus();
      if (announce && (MediaQuery.maybeSupportsAnnounceOf(context) ?? false)) {
        SemanticsService.sendAnnouncement(
          View.of(context),
          waiting,
          Directionality.of(context),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.screen.status;
    if (status == null) return const SizedBox.shrink();
    final colors = FlareColors.of(context);
    final copy = FlareAppStrings.of(context);
    final action = widget.screen.action;
    final line = flareRestoreStatusText(status, copy);
    _afterFrame(action == null ? line : null);
    final description = widget.description?.trim() ?? '';
    final panel = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The prototype's 74 orb around the mark (its glow rings are not drawn).
        const ExcludeSemantics(
          child: SizedBox.square(
            dimension: 74,
            child: Center(
              child: FlareBrandLogo(size: FlareSizes.componentRestoreLogoSize),
            ),
          ),
        ),
        const SizedBox(height: FlareSizes.spacing2md),
        Focus(
          focusNode: _title,
          child: Semantics(
            header: true,
            child: Text(
              action == null ? copy.authBrandProduct : line,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: FlareSizes.fontSize4xl,
                fontWeight: FontWeight.w600,
                letterSpacing: -.45,
                color: colors.textPrimary,
              ),
            ),
          ),
        ),
        if (action != null && description.isNotEmpty) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: FlareSizes.fontSizeLg,
              color: colors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: FlareSizes.spacing2xl),
        if (action == null)
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: FlareSizes.spacingSm,
            children: [
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: FlareSizes.iconSizeMd,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.primary,
                    backgroundColor: colors.bgSelected,
                    // A still ring when motion is reduced.
                    value: MediaQuery.disableAnimationsOf(context)
                        ? 0.75
                        : null,
                  ),
                ),
              ),
              Text(
                line,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeMd,
                  height: 20 / FlareSizes.fontSizeMd,
                  color: colors.textSecondary,
                ),
              ),
            ],
          )
        else
          _buttons(action, copy),
      ],
    );
    return FlareScreen(
      surface: FlareScreenSurface.surface,
      scroll: false,
      child: LayoutBuilder(
        builder: (context, viewport) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: viewport.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(FlareSizes.spacingLg),
                child: panel,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buttons(FlareRestoreAction action, FlareAppStrings copy) {
    final report = widget.onAction;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FlareButton(
          label: switch (action) {
            FlareRestoreAction.retry => FlareStrings.of(context).retry,
            FlareRestoreAction.signIn => copy.restoreSignInAgain,
          },
          size: FlareControlSize.lg,
          onPressed: report == null ? null : () => report(action),
        ),
        if (action == FlareRestoreAction.retry) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          FlareButton(
            label: copy.restoreSwitchAccount,
            variant: FlareButtonVariant.text,
            maintainTouchTarget: true,
            onPressed: report == null
                ? null
                : () => report(FlareRestoreAction.signIn),
          ),
        ],
      ],
    );
  }
}
