part of '../flare_composer.dart';

/// The Scaffold already paid for the IME. Only the uncovered fraction of
/// the measured tray belongs in the chat column. The editor stays mounted.
class _ComposerTray extends StatefulWidget {
  const _ComposerTray({
    required this.keyboard,
    this.maxHeight,
    required this.panel,
    required this.resume,
    required this.scope,
    required this.revision,
    required this.disabled,
    required this.editor,
    required this.content,
  });

  final double keyboard;
  final double? maxHeight;
  final _ComposerPanel? panel;
  final bool resume;
  final (TextEditingController, String) scope;
  final int revision;
  final bool disabled;
  final Widget editor;
  final Widget? content;

  @override
  State<_ComposerTray> createState() => _ComposerTrayState();
}

class _ComposerTrayState extends State<_ComposerTray>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, value: 1);
  double _keyboardHeight = 0;
  double? _fromKeyboard;
  bool _returning = false;
  bool _switching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((flareReduceMotion(context) || !TickerMode.valuesOf(context).enabled) &&
        _clock.value != 1) {
      _clock.value = 1;
    }
  }

  @override
  void didUpdateWidget(_ComposerTray oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ime = widget.keyboard;
    final changed = oldWidget.panel != widget.panel;
    final visible = widget.panel != null;
    final reset =
        widget.disabled ||
        oldWidget.scope != widget.scope ||
        (!changed && oldWidget.revision != widget.revision);
    if (reset) {
      _fromKeyboard = null;
      _returning = false;
      _keyboardHeight = 0;
    }
    if (changed) {
      if (oldWidget.panel == null) {
        _fromKeyboard = _returning
            ? _keyboardHeight
            : math.max(ime, oldWidget.keyboard);
      }
      _returning =
          !reset &&
          !visible &&
          widget.resume &&
          (oldWidget.keyboard == 0 || _fromKeyboard != null);
    }
    if (ime == 0) _fromKeyboard = null;
    if (_returning && (changed || ime != oldWidget.keyboard)) {
      _releaseAfterMetricsSettle();
    }
    if (!visible && !_returning && ime > 0) _keyboardHeight = ime;
    if (reset ||
        ime > 0 ||
        oldWidget.keyboard > 0 ||
        _returning ||
        flareReduceMotion(context) ||
        !TickerMode.valuesOf(context).enabled) {
      if (_clock.value != 1) _clock.value = 1;
    } else if (changed) {
      _switching = visible && oldWidget.panel != null;
      final opening = visible && !_switching;
      _clock.value = 0;
      _clock.animateTo(
        1,
        duration: opening ? FlareMotion.normal : FlareMotion.fast,
        curve: opening ? FlareMotion.normalCurve : FlareMotion.fastCurve,
      );
    }
  }

  // A display frame can repeat between IME updates. Confirm the pause once
  // before releasing the slot, including when no software keyboard arrives.
  void _releaseAfterMetricsSettle({bool confirming = false}) {
    final inset = widget.keyboard;
    final revision = widget.revision;
    WidgetsBinding.instance.scheduleFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_returning ||
            widget.revision != revision ||
            widget.keyboard != inset) {
          return;
        }
        if (!confirming) {
          _releaseAfterMetricsSettle(confirming: true);
          return;
        }
        setState(() {
          _returning = false;
          _keyboardHeight = inset;
        });
      });
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.panel != null;
    // Only the mention picker has its own input. Late editor insets still
    // count towards the measured height of the emoji and action trays.
    final keyboard = open
        ? _fromKeyboard ?? (widget.panel == _ComposerPanel.mention ? null : 0.0)
        : _returning
        ? _keyboardHeight
        : null;
    final editor = AnimatedBuilder(
      animation: _clock,
      child: widget.editor,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          0,
          _switching
              ? 0
              : (open ? 1 : -1) *
                    FlareSizes.componentTrayMaxOffset *
                    (1 - _clock.value),
        ),
        child: child,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: widget.maxHeight ?? double.infinity,
          ),
          child: SingleChildScrollView(
            reverse: true,
            physics: const ClampingScrollPhysics(),
            child: editor,
          ),
        ),
        Flexible(
          child: ClipRect(
            child: _TraySlot(
              inset: keyboard != null ? widget.keyboard : 0,
              target: keyboard,
              child: open ? _panel() : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _panel() {
    final actions = widget.panel == _ComposerPanel.more;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxHeight;
        // Preserve the paging grid and the search field even on a short window.
        final content = actions
            ? SingleChildScrollView(child: widget.content)
            : room < FlareComposerActionPanel.rowExtent * 2
            ? SingleChildScrollView(child: widget.content)
            : widget.content;
        final travel = room.clamp(
          FlareSizes.componentTrayMinOffset,
          FlareSizes.componentTrayMaxOffset,
        );
        return AnimatedBuilder(
          animation: _clock,
          child: content,
          builder: (context, child) {
            final remaining = 1 - _clock.value;
            return Transform.translate(
              offset: Offset(0, _switching ? 0 : remaining * travel),
              child: Opacity(
                opacity: 1 - remaining * (1 - FlareOpacity.tray),
                child: child,
              ),
            );
          },
        );
      },
    );
  }
}

/// Measure once at the full available height. Clipping the already laid out
/// panel avoids relaying out the grid and the IME fighting over a shrinking
/// constraint. During the reverse handoff retain only its height, never UI.
class _TraySlot extends SingleChildRenderObjectWidget {
  const _TraySlot({required this.inset, required this.target, super.child});
  final double inset;
  final double? target;

  @override
  _RenderTraySlot createRenderObject(BuildContext context) =>
      _RenderTraySlot(inset, target);

  @override
  void updateRenderObject(BuildContext context, _RenderTraySlot renderObject) {
    if (renderObject.inset == inset && renderObject.target == target) return;
    renderObject
      ..inset = inset
      ..target = target
      ..markNeedsLayout();
  }
}

class _RenderTraySlot extends RenderProxyBox {
  _RenderTraySlot(this.inset, this.target);

  double inset;
  double? target;
  double _height = 0;

  @override
  void performLayout() {
    if (child case final panel?) {
      panel.layout(
        constraints.copyWith(maxHeight: constraints.maxHeight + inset),
        parentUsesSize: true,
      );
      _height = panel.size.height;
    }
    // With no previous IME measurement, hold the original total height as
    // a floor. On later swaps interpolate that total along the system inset.
    final extra = switch (target) {
      null => child == null ? 0.0 : _height,
      0 => _height - inset,
      final ime => _height * (1 - inset / ime),
    };
    size = constraints.constrain(
      Size(constraints.maxWidth, math.max(0, extra)),
    );
  }
}

/// Why the conversation takes no messages right now, over the field: a
/// warning dot and the reason, announced as a status (Vue
/// `.composer-status-hint`). A phone composer draws it full width, closed by a
/// hairline like the reply strip.
class _ComposerStatusHint extends StatelessWidget {
  const _ComposerStatusHint({required this.text, required this.flush});

  final String text;
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Semantics(
      key: const ValueKey('composer-status-hint'),
      container: true,
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: EdgeInsets.symmetric(
          horizontal: flush ? FlareSizes.spacingLg : FlareSizes.spacingSm,
          vertical: FlareSizes.spacingXs,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.borderPrimary)),
        ),
        child: Row(
          children: [
            Container(
              width: FlareSizes.spacingSm,
              height: FlareSizes.spacingSm,
              decoration: BoxDecoration(
                color: colors.warning,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: FlareSizes.spacingSm),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: colors.warningText,
                  fontSize: FlareSizes.fontSizeSm,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact inline reply / edit indicator used inside the single-row tight
/// landscape IME bar so the timeline retains operable height while keeping
/// quote identity and cancel action visible, tappable and announced.
class _CompactTargetPill extends StatelessWidget {
  const _CompactTargetPill({
    required this.maxWidth,
    required this.label,
    required this.senderName,
    required this.summary,
    required this.cancelLabel,
    required this.onCancel,
    required this.focusGroupId,
  });

  final double maxWidth;
  final String label;
  final String senderName;
  final String summary;
  final String cancelLabel;
  final VoidCallback? onCancel;
  final Object focusGroupId;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final header = senderName.isEmpty ? label : '$label $senderName';
    final text = summary.isEmpty ? header : '$header: $summary';
    return TapRegion(
      groupId: focusGroupId,
      child: Semantics(
        key: const ValueKey('composer-compact-target'),
        container: true,
        label: text,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 36),
          child: Container(
            margin: const EdgeInsetsDirectional.only(
              end: FlareSizes.spacing2xs,
            ),
            padding: const EdgeInsetsDirectional.only(
              start: FlareSizes.spacingXs,
            ),
            decoration: BoxDecoration(
              color: colors.messageReplyBackground,
              borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
              border: Border(
                left: BorderSide(color: colors.messageReplyBorder, width: 3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: FlareSizes.fontSizeXs,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('composer-compact-target-cancel'),
                  tooltip: cancelLabel,
                  onPressed: onCancel,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 36,
                  ),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(30, 36),
                    maximumSize: const Size(30, 36),
                  ),
                  icon: FlareIcon(
                    'close',
                    size: FlareSizes.iconSizeSm,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The two shapes a composer takes, resolved once from the width it is given so
/// build() reads as one composer with values in it rather than two layouts
/// interleaved.
///
/// [wide] follows the same container breakpoint as the Web composer. A wide
/// chat puts the field and compact tools on one flat footer row; a narrower
/// chat keeps full touch targets on a second row.
class _Metrics {
  const _Metrics({
    required this.width,
    required this.wide,
    required this.mobile,
    required this.tight,
    required this.text,
    required this.stripHeight,
    required this.stripInset,
    required this.toolInset,
  });

  /// The phone band's side inset (C1).
  static const double phoneInset = 6;

  final double width;
  final bool wide;
  final bool mobile;
  final bool tight;
  final EdgeInsets text;
  final double stripHeight;
  final double stripInset;
  final double toolInset;

  factory _Metrics.of(
    double width,
    int keys, {
    required bool mobile,
    required double micExtra,
    bool tight = false,
  }) {
    if (tight) {
      return _Metrics(
        width: width,
        wide: true,
        mobile: mobile,
        tight: true,
        text: const EdgeInsets.symmetric(
          horizontal: FlareSizes.spacingSm,
          vertical: FlareSizes.spacing2xs,
        ),
        stripHeight: 32,
        stripInset: 0,
        toolInset: 0,
      );
    }
    // The Web kit's FLARE_BREAKPOINT_TABLET_MIN is the same 600px boundary.
    if (width >= FlareSizes.navigationRailMinWidth) {
      return _Metrics(
        width: width,
        wide: true,
        mobile: mobile,
        tight: false,
        text: const EdgeInsets.symmetric(
          horizontal: FlareSizes.spacingLg,
          vertical: FlareSizes.spacing2sm,
        ),
        stripHeight: 32,
        stripInset: 0,
        toolInset: 0,
      );
    }
    // The prototype's phone field: a 16/24 line with 10 above and below, the
    // text 9 in from the band's 6 inset (C2). The keys spread edge to edge
    // inside that inset (C4); seven 44px targets already fill a 320px screen,
    // so the inset gives way first — the targets must not shrink.
    return _Metrics(
      width: width,
      wide: false,
      mobile: mobile,
      tight: false,
      text: const EdgeInsets.fromLTRB(
        9,
        FlareSizes.spacing2sm,
        0,
        FlareSizes.spacing2sm,
      ),
      stripHeight: FlareSizes.componentComposerActionWidth,
      stripInset: 6,
      toolInset: ((width - keys * 44.0 - micExtra) / 2).clamp(0.0, phoneInset),
    );
  }
}
