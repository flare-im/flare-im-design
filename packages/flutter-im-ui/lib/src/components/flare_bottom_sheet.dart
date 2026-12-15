import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_form_field.dart';
import 'flare_icon_button.dart';
import 'flare_input.dart';
import 'flare_modal.dart';
import 'flare_overlay.dart';
import 'flare_route_scope.dart';
import 'flare_screen_header.dart';

/// How a [FlareBottomSheet] appears (spec `presentation`).
enum FlareSheetPresentation {
  /// A bottom sheet on the phone form factor
  /// (`flareCapabilitiesOf(context).bottomSheet`); anywhere else the content
  /// is handed to a centered FlareModal. Resolved once when the sheet opens.
  auto,

  /// Like [auto], but switches surfaces while open. For stateless content.
  responsive,

  /// Always a bottom sheet.
  sheet,

  /// The message long-press sheet: always at the bottom, with the message
  /// sheet's handle (`messageSheetHandleWidth` × `messageSheetHandleHeight`)
  /// and top corners (`messageSheetRadius`), at most `messageSheetMaxWidth`
  /// wide (centred on a wide window) and `messageSheetMaxHeightRatio` of the
  /// available height tall.
  message,
}

/// Sheet content that draws its own header row (a title with Cancel, say).
///
/// On a [FlareBottomSheet] with `fill` whose child — or what
/// [FlareBottomSheet.show]'s builder returns — implements this, the sheet
/// keeps its title as the accessible name only, so the heading is not drawn
/// twice. `FlareLocationPicker` and `FlareContactPicker` implement it. Without
/// `fill` it changes nothing. Spec: BottomSheet notes ("Fill mode").
abstract interface class FlareSheetOwnHeader {}

/// The kit's surface for short, focused tasks — a confirm, a form, a picker,
/// a prompt. Spec: Overlay/BottomSheet (`FlareBottomSheet`).
///
/// On the phone form factor it is a bottom sheet: drag handle, optional
/// centered [title], [child] and the bottom safe area, lifted above the
/// keyboard. With [FlareSheetPresentation.auto] (the default) anywhere else it
/// hands the same content to a FlareModal — the centered form of the overlay
/// family — with the title leading and no close control, so hosts write one
/// sheet body for every form factor. Either way the surface caps its height at
/// [maxHeight] and hands [child] bounded loose constraints: the content owns
/// its scrolling.
///
/// Present it with [FlareBottomSheet.show], which owns the route, the scrim,
/// drag and dismissal, so hosts never build a sheet route of their own.
/// Long-lived secondary content belongs in FlareDrawer, not here.
///
/// With [fill] the surface takes its whole height cap and [child] fills what
/// is left under the handle (and the title) — content with its own header
/// that needs a definite height (a location or contact picker) goes straight
/// in, with no fixed-height wrapper; a child that is a [FlareSheetOwnHeader]
/// then keeps [title] as the accessible name only.
class FlareBottomSheet extends StatelessWidget {
  const FlareBottomSheet({
    super.key,
    this.title,
    this.titleHidden = false,
    this.maxHeight,
    this.maxHeightRatio,
    this.presentation = FlareSheetPresentation.auto,
    this.fill = false,
    this.showClose = false,
    this.inset = false,
    this.head = false,
    required this.child,
  });

  /// The header, also the surface's accessible name: centered on a sheet,
  /// leading when handed to a FlareModal.
  final String? title;

  /// Use [title] as the accessible name only, without drawing the heading
  /// (an action panel whose every row is already a whole action).
  final bool titleHidden;

  /// Height cap in logical pixels; defaults to 72% of the height left after
  /// the keyboard and the safe areas.
  final double? maxHeight;

  /// Fraction of the available height after safe areas and the keyboard.
  /// When [maxHeight] is also provided, the smaller cap wins.
  final double? maxHeightRatio;

  /// Sheet on the phone form factor and a FlareModal elsewhere (`auto`), or
  /// always a sheet. A FlareBottomSheet that [show] built keeps what [show]
  /// resolved when it opened.
  final FlareSheetPresentation presentation;

  /// Fixed-height mode: the surface takes its whole cap ([maxHeight], else
  /// 72% of the available height) and [child] fills the rest and owns its
  /// scrolling. Handed to a FlareModal it is the modal's `fill`.
  final bool fill;

  /// A close control in the corner when handed to a FlareModal (the Vue kit's
  /// `show-close`, a modal-only control); a sheet keeps its handle and scrim.
  final bool showClose;

  /// Leave a small margin around the phone sheet and round all four corners.
  final bool inset;

  /// A page-like head (prototype `.sheet .head`): [title] in 24/600 leading
  /// with a close ✕, over a hairline, under a 32x4 handle on 22-rounded
  /// corners. Handed to a FlareModal it keeps the title and the close control.
  final bool head;
  final Widget child;

  /// The child draws its own header: in fill mode the title is not drawn.
  bool get _contentOwnsHeader => fill && child is FlareSheetOwnHeader;
  bool get _headingHidden => titleHidden || _contentOwnsHeader;

  /// Shows what [builder] returns in a kit sheet and resolves with the value
  /// the sheet pops (null when dismissed).
  ///
  /// [presentation] [FlareSheetPresentation.auto] (the default) is resolved
  /// here, once: a bottom sheet on the phone form factor, a centered FlareModal
  /// elsewhere; it stays that way until the sheet closes. Use
  /// [FlareSheetPresentation.responsive] for prompts that can switch live.
  ///
  /// [dismissible] false blocks the scrim, drag, Escape and back for the whole
  /// life of the sheet. [busy] locks it live while an operation owns it: while
  /// the listenable is true, the scrim, Escape and back do nothing. A sheet
  /// that can become busy never closes by drag (Material's drag-to-close pops
  /// the route directly, past any pop guard), so the lock cannot be bypassed.
  ///
  /// The route sits on the root navigator, so a sheet opened from a page
  /// inside a FlareDrawer covers the window. The sheet rises in
  /// [FlareMotion.slow] (§7). With reduced motion both forms appear in place,
  /// fully opaque, including when the preference changes mid-transition.
  ///
  /// [fill] makes the surface take its whole cap and hands what [builder]
  /// returns the rest of the height; when that widget is a
  /// [FlareSheetOwnHeader] the title is the accessible name only.
  ///
  /// [titleBuilder] takes precedence over [title]. It reads state from the
  /// route's context and rebuilds with [builder] when [listenable] notifies.
  ///
  /// [builder] runs once unless [listenable] is given: then it runs again
  /// every time [listenable] notifies, so content that takes changing host
  /// state — a picker's `sending` read from a `ValueNotifier` — stays current
  /// without a builder of the host's own around it. In fill mode the sheet
  /// looks at what each rebuild returns, so a [FlareSheetOwnHeader] keeps the
  /// title as the accessible name only. Pass the same notifier as [busy] to
  /// lock the sheet while it is true.
  ///
  /// [dialogWidth] sizes the dialog it becomes off the phone form factor
  /// (default the sheet dialog width).
  /// Revoking [scope] removes this sheet even during a pending action.
  static Future<T?> show<T>(
    BuildContext context, {
    FlareRouteScope? scope,
    String? title,
    String Function(BuildContext context)? titleBuilder,
    bool titleHidden = false,
    bool dismissible = true,
    ValueListenable<bool>? busy,
    double? maxHeight,
    double? maxHeightRatio,
    FlareSheetPresentation presentation = FlareSheetPresentation.auto,
    bool fill = false,
    bool showClose = false,
    bool inset = false,
    bool head = false,
    Listenable? listenable,
    double? dialogWidth,
    required WidgetBuilder builder,
  }) {
    final responsive = presentation == FlareSheetPresentation.responsive;
    final message = presentation == FlareSheetPresentation.message;
    final asModal =
        presentation != FlareSheetPresentation.sheet &&
        !message &&
        !flareCapabilitiesOf(context).bottomSheet;
    Widget content(BuildContext inner) => FlareBottomSheet(
      title: titleBuilder?.call(inner) ?? title,
      titleHidden: titleHidden,
      maxHeight: maxHeight,
      maxHeightRatio: maxHeightRatio,
      presentation: presentation,
      fill: fill,
      showClose: showClose,
      inset: inset,
      head: head,
      // The sheet inspects the content itself for an owned header in fill mode.
      child: fill ? builder(inner) : Builder(builder: builder),
    );
    Widget frame(BuildContext routeContext) {
      final currentModal = responsive
          ? !flareCapabilitiesOf(routeContext).bottomSheet
          : asModal;
      final resolution = FlareSheetResolution(
        asModal: currentModal,
        dismissible: dismissible,
        busy: busy,
        child: listenable == null
            ? Builder(builder: content)
            : ListenableBuilder(
                listenable: listenable,
                builder: (inner, _) => content(inner),
              ),
      );
      return scope?.guard(routeContext, resolution) ?? resolution;
    }

    // Keep one route across resize so the choice resolves once, on dismissal.
    if (asModal && !responsive) {
      return FlareModal.show<T>(
        context,
        dismissible: dismissible,
        framed: false,
        width: dialogWidth,
        builder: frame,
      );
    }
    return Navigator.of(context, rootNavigator: true).push(
      _SheetRoute<T>(
        context: context,
        responsive: responsive,
        asModal: asModal,
        isDismissible: dismissible,
        enableDrag: dismissible && busy == null,
        modalBarrierColor: message
            ? FlareColors.of(context).messageSheetScrim
            : FlareColors.of(context).scrim,
        constraints: BoxConstraints(
          maxWidth: message
              ? FlareSizes.componentMessageSheetMaxWidth
              : FlareSizes.bubbleMaxWidth,
        ),
        builder: (routeContext) => _PopGuard(
          dismissible: dismissible,
          busy: busy,
          child: frame(routeContext),
        ),
      ),
    );
  }

  /// Asks for one value — a remark, a group name, a comment — with a field,
  /// confirm and cancel, on the sheet surface (a FlareModal off the phone form
  /// factor). Resolves with the trimmed value once it is confirmed and
  /// [onSubmit], when given, has succeeded; null when cancelled or dismissed.
  ///
  /// While [onSubmit] runs the prompt is busy: the field and the buttons are
  /// disabled and neither the scrim, drag, Escape nor back closes it. A
  /// failure keeps it open with the error under the field and the draft as
  /// typed, so confirming again retries. Confirm waits for a non-blank value
  /// unless [allowEmpty] (clearing a remark, for example). [confirmText] and
  /// [cancelText] default to the strings table's confirm and cancel.
  ///
  /// [label] and [hint] put the field in a [FlareFormField] (a label above,
  /// a hint below, [required] marks it), as a form sheet's single field;
  /// [message] stays the sheet's description. After a failed submit the
  /// confirm key reads [retryText] when given. [clearable] adds the field's
  /// clear key.
  static Future<String?> prompt(
    BuildContext context, {
    FlareRouteScope? scope,
    required String title,
    String? message,
    String initialValue = '',
    String? placeholder,
    int? maxLength,
    bool multiline = false,
    bool ephemeral = false,
    bool allowEmpty = false,
    String? confirmText,
    String? cancelText,
    FlareSheetPresentation presentation = FlareSheetPresentation.auto,
    Future<void> Function(String value)? onSubmit,
    String? label,
    String? hint,
    bool required = false,
    String? retryText,
    bool clearable = false,
  }) async {
    final busy = ValueNotifier<bool>(false);
    try {
      return await show<String>(
        context,
        scope: scope,
        title: title,
        busy: busy,
        presentation: presentation,
        builder: (_) => _FlarePrompt(
          busy: busy,
          message: message,
          initialValue: initialValue,
          placeholder: placeholder,
          maxLength: maxLength,
          multiline: multiline,
          ephemeral: ephemeral,
          allowEmpty: allowEmpty,
          confirmText: confirmText,
          cancelText: cancelText,
          onSubmit: onSubmit,
          label: label,
          hint: hint,
          required: required,
          retryText: retryText,
          clearable: clearable,
        ),
      );
    } finally {
      busy.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolution = FlareSheetResolution.maybeOf(context);
    final asModal =
        resolution?.asModal ??
        (presentation != FlareSheetPresentation.sheet &&
            presentation != FlareSheetPresentation.message &&
            !flareCapabilitiesOf(context).bottomSheet);
    if (!asModal) return _sheet(context);
    final busy = resolution?.busy;
    final dismissible = resolution?.dismissible ?? true;
    final title = this.title;
    final headed = title != null && title.isNotEmpty && !_headingHidden;
    // Without a header row the content would start at the box's edge; the
    // sheet's handle gives it that room, so the Modal form keeps it.
    final body = headed
        ? child
        : Padding(
            padding: const EdgeInsets.only(top: FlareSizes.spacingXl),
            child: child,
          );
    Widget modal(bool isBusy) => FlareModal(
      title: title,
      titleHidden: _headingHidden,
      maxHeight: maxHeight,
      maxHeightRatio: maxHeightRatio,
      fill: fill,
      dismissible: dismissible,
      busy: isBusy,
      showClose: showClose || head,
      scrollable: false,
      child: body,
    );
    if (busy == null) return modal(false);
    return ValueListenableBuilder<bool>(
      valueListenable: busy,
      builder: (_, isBusy, _) => modal(isBusy),
    );
  }

  Widget _sheet(BuildContext context) {
    final colors = FlareColors.of(context);
    final title = this.title;
    final named = title != null && title.isNotEmpty;
    final message = presentation == FlareSheetPresentation.message;
    final radius = Radius.circular(
      message
          ? FlareSizes.componentMessageSheetRadius
          : head
          ? FlareSizes.radiusSheet
          : FlareSizes.radius2xl,
    );
    final headingHidden = _headingHidden;
    Widget frame = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bgPrimary,
        borderRadius: inset
            ? BorderRadius.all(radius)
            : BorderRadius.vertical(top: radius),
      ),
      child: SafeArea(
        top: false,
        child: flareOverlaySized(
          context,
          maxHeight: maxHeight,
          maxHeightRatio: maxHeightRatio,
          defaultRatio: message
              ? FlareSizes.componentMessageSheetMaxHeightRatio
              : flareOverlayHeightRatio,
          builder: (cap) => ConstrainedBox(
            // Fill mode takes the whole cap (never more than the route allows).
            constraints: fill
                ? BoxConstraints.tightFor(height: cap)
                : BoxConstraints(maxHeight: cap),
            child: FlareOverlaySurface(
              kind: FlareOverlayKind.sheet,
              child: Column(
                mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      margin: head
                          ? const EdgeInsets.only(
                              top: FlareSizes.spacing2sm,
                              bottom: FlareSizes.spacingXs,
                            )
                          : const EdgeInsets.symmetric(
                              vertical: FlareSizes.spacingSm,
                            ),
                      width: message
                          ? FlareSizes.componentMessageSheetHandleWidth
                          : FlareSizes.iconSizeXl,
                      height: message
                          ? FlareSizes.componentMessageSheetHandleHeight
                          : FlareSizes.spacingXs,
                      decoration: BoxDecoration(
                        // The message sheet's handle is the darker one
                        // (prototype ≈#B7BAC1); a 4-high pill reads as its r6.
                        color: message
                            ? colors.textDisabled
                            : head
                            ? colors.borderPrimary
                            : colors.borderHover,
                        borderRadius: BorderRadius.circular(
                          FlareSizes.radiusFull,
                        ),
                      ),
                    ),
                  ),
                  if (named && !headingHidden && head)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: colors.borderPrimary),
                        ),
                      ),
                      child: Semantics(
                        namesRoute: true,
                        container: true,
                        child: FlareScreenHeader(
                          title: title,
                          actions: [
                            FlareIconButton(
                              icon: 'close',
                              semanticLabel: FlareStrings.of(context).close,
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (named && !headingHidden)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        FlareSizes.spacingLg,
                        0,
                        FlareSizes.spacingLg,
                        FlareSizes.spacingSm,
                      ),
                      child: Semantics(
                        header: true,
                        namesRoute: true,
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          // 面板名比它里面的每一行都轻一档 —— 说明这块界面「是什么」的那行字
                          // 不该盖过界面里的内容。iOS / Android / web 手机档都是 13/500/tertiary,
                          // 这份从前写的是 15/600/primary,同一个 prop 在四端落在两个层级上。
                          style: TextStyle(
                            color: colors.textTertiary,
                            fontSize: FlareSizes.fontSizeMd,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  if (fill) Expanded(child: child) else Flexible(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (named && headingHidden) {
      frame = Semantics(
        container: true,
        explicitChildNodes: true,
        namesRoute: true,
        label: title,
        child: frame,
      );
    }
    final margin = inset ? FlareSizes.spacingSm : 0.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        margin,
        0,
        margin,
        MediaQuery.viewInsetsOf(context).bottom + margin,
      ),
      child: frame,
    );
  }
}

class _SheetRoute<T> extends ModalBottomSheetRoute<T>
    with FlareOverlayMotion<T> {
  _SheetRoute({
    required BuildContext context,
    required this.responsive,
    required bool asModal,
    required super.builder,
    required super.isDismissible,
    required super.enableDrag,
    required super.modalBarrierColor,
    required super.constraints,
  }) : reduceMotion = flareReduceMotion(context),
       _scopes = flareOverlayScopes(context),
       super(
         isScrollControlled: true,
         useSafeArea: true,
         backgroundColor: Colors.transparent,
         elevation: 0,
         barrierLabel: MaterialLocalizations.of(context).scrimLabel,
         barrierOnTapHint: MaterialLocalizations.of(
           context,
         ).scrimOnTapHint(MaterialLocalizations.of(context).bottomSheetLabel),
         sheetAnimationStyle: AnimationStyle(
           duration: asModal ? FlareMotion.fast : FlareMotion.slow,
           reverseDuration: FlareMotion.fast,
           curve: FlareMotion.slowCurve,
           reverseCurve: FlareMotion.fastCurve.flipped,
         ),
       );

  @override
  final bool reduceMotion;
  final bool responsive;
  final Widget Function(Widget) _scopes;

  // Keep one route across resize. On phones Material owns the drag and
  // settles the very same clock as the scrim, even for responsive prompts.
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _scopes(
    Builder(
      builder: (inner) {
        if (!responsive || flareCapabilitiesOf(inner).bottomSheet) {
          return super.buildPage(inner, animation, secondaryAnimation);
        }
        return SafeArea(
          child: FadeTransition(
            opacity: animation.drive(CurveTween(curve: FlareMotion.fastCurve)),
            child: Material(
              type: MaterialType.transparency,
              child: Builder(builder: builder),
            ),
          ),
        );
      },
    ),
  );

  @override
  Curve get barrierCurve => Interval(
    0,
    FlareMotion.fast.inMilliseconds / transitionDuration.inMilliseconds,
    curve: FlareMotion.fastCurve,
  );
}

/// Blocks the scrim, Escape and back while the sheet is not dismissible or
/// while the host's busy flag is up. Material routes the scrim through
/// `Navigator.maybePop`, so this guard holds for it too.
class _PopGuard extends StatelessWidget {
  const _PopGuard({
    required this.dismissible,
    required this.busy,
    required this.child,
  });

  final bool dismissible;
  final ValueListenable<bool>? busy;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final busy = this.busy;
    if (busy == null) return PopScope(canPop: dismissible, child: child);
    return ValueListenableBuilder<bool>(
      valueListenable: busy,
      builder: (_, isBusy, child) =>
          PopScope(canPop: dismissible && !isBusy, child: child!),
      child: child,
    );
  }
}

/// The body [FlareBottomSheet.prompt] presents: it owns the draft, the busy
/// state while the host's submit runs (mirrored into the sheet's lock), and
/// the error that keeps the prompt open.
class _FlarePrompt extends StatefulWidget {
  const _FlarePrompt({
    required this.busy,
    required this.message,
    required this.initialValue,
    required this.placeholder,
    required this.maxLength,
    required this.multiline,
    required this.ephemeral,
    required this.allowEmpty,
    required this.confirmText,
    required this.cancelText,
    required this.onSubmit,
    this.label,
    this.hint,
    this.required = false,
    this.retryText,
    this.clearable = false,
  });

  final ValueNotifier<bool> busy;
  final String? message;
  final String initialValue;
  final String? placeholder;
  final int? maxLength;
  final bool multiline;
  final bool ephemeral;
  final bool allowEmpty;
  final String? confirmText;
  final String? cancelText;
  final Future<void> Function(String value)? onSubmit;
  final String? label;
  final String? hint;
  final bool required;
  final String? retryText;
  final bool clearable;

  @override
  State<_FlarePrompt> createState() => _FlarePromptState();
}

class _FlarePromptState extends State<_FlarePrompt> {
  late final _draft = TextEditingController(text: widget.initialValue)
    ..addListener(_onDraft);
  bool _busy = false;
  String? _error;

  bool get _canConfirm =>
      !_busy && (widget.allowEmpty || _draft.text.trim().isNotEmpty);

  void _onDraft() => setState(() {});

  void _setBusy(bool value) {
    _busy = value;
    widget.busy.value = value;
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_canConfirm) return;
    final value = _draft.text.trim();
    final submit = widget.onSubmit;
    if (submit == null) {
      Navigator.of(context).pop(value);
      return;
    }
    setState(() {
      _setBusy(true);
      _error = null;
    });
    try {
      await submit(value);
      if (!mounted || ModalRoute.of(context)?.isActive == false) return;
      _setBusy(false);
      Navigator.of(context).pop(value);
    } catch (error) {
      if (!mounted || ModalRoute.of(context)?.isActive == false) return;
      setState(() {
        _setBusy(false);
        _error = '$error';
      });
    }
  }

  Widget _field(Widget input) => widget.label == null && widget.hint == null
      ? input
      : FlareFormField(
          label: widget.label,
          hint: widget.hint,
          required: widget.required,
          child: input,
        );

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final message = widget.message;
    final error = _error;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        FlareSizes.spacingLg,
        FlareSizes.spacingXs,
        FlareSizes.spacingLg,
        FlareSizes.spacingLg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (message != null && message.isNotEmpty) ...[
            Text(
              message,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: FlareSizes.fontSizeLg,
              ),
            ),
            const SizedBox(height: FlareSizes.spacingMd),
          ],
          _field(
            FlareInput(
              controller: _draft,
              placeholder: widget.placeholder,
              maxLength: widget.maxLength,
              multiline: widget.multiline,
              ephemeral: widget.ephemeral,
              autofocus: true,
              disabled: _busy,
              clearable: widget.clearable,
              onSubmitted: widget.multiline ? null : (_) => _confirm(),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: FlareSizes.spacingSm),
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: TextStyle(
                  color: colors.errorText,
                  fontSize: FlareSizes.fontSizeMd,
                ),
              ),
            ),
          ],
          const SizedBox(height: FlareSizes.spacingLg),
          Row(
            children: [
              Expanded(
                child: FlareButton(
                  label: widget.cancelText ?? strings.cancel,
                  variant: FlareButtonVariant.secondary,
                  size: FlareControlSize.lg,
                  block: true,
                  disabled: _busy,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: FlareSizes.spacingMd),
              Expanded(
                child: FlareButton(
                  label: error != null && widget.retryText != null
                      ? widget.retryText!
                      : widget.confirmText ?? strings.confirm,
                  size: FlareControlSize.lg,
                  block: true,
                  loading: _busy,
                  disabled: !_canConfirm,
                  onPressed: _confirm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
