import 'dart:async';

import 'package:flutter/material.dart';

import '../models/invite_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'auth_scope.dart';
import 'flare_form_field.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'flare_input.dart';

/// The registration form's invite-code field. Spec: Form/InviteCodeField.
///
/// The app decides whether it exists ([mode]), the person types or pastes a
/// code, the field normalizes it the way the server reads it and — once the
/// code is complete — asks the host to pre-check it through [onCheck]. The host
/// owns the request: it sets [checking], then hands back [checkResult] (or an
/// [error] it has already localized). The field never touches the network.
/// With [onScan] it shows a scan button at the end of the input; the host scans
/// and writes the code back through [controller].
class FlareInviteCodeField extends StatefulWidget {
  const FlareInviteCodeField({
    super.key,
    this.controller,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
    this.hint,
    this.mode = FlareInviteCodeMode.optional,
    this.prefill,
    this.checking = false,
    this.checkResult,
    this.error,
    this.disabled = false,
    this.label,
    this.placeholder,
    this.onChanged,
    this.onCheck,
    this.onScan,
  });

  /// Holds the code; its text is kept normalized. Owned by the field when null.
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// Non-blocking host guidance (e.g. pre-check unavailable).
  final String? hint;

  /// App invite mode: `off` renders nothing.
  final FlareInviteCodeMode mode;

  /// Deep-link value applied once while the field is empty.
  final String? prefill;

  /// The host's pre-check is in flight.
  final bool checking;

  /// The host's pre-check result for the current code.
  final FlareInviteCodeCheckResult? checkResult;

  /// Host-localized error shown instead of the hint; wins over [checkResult].
  final String? error;
  final bool disabled;

  final String? label;
  final String? placeholder;

  /// The normalized code after every change.
  final ValueChanged<String>? onChanged;

  /// A complete, normalized code the host should pre-check; debounced after typing stops.
  final ValueChanged<String>? onCheck;

  /// Shows a scan button at the end of the input. The host opens its scanner
  /// and writes the code it reads into [controller]; the field normalizes and
  /// pre-checks it like a typed one.
  final VoidCallback? onScan;

  @override
  State<FlareInviteCodeField> createState() => _FlareInviteCodeFieldState();
}

class _FlareInviteCodeFieldState extends State<FlareInviteCodeField> {
  late TextEditingController _controller;
  bool _own = false;
  Timer? _timer;
  String? _lastValue;
  bool _prefillApplied = false;

  @override
  void initState() {
    super.initState();
    _bindController();
  }

  void _bindController() {
    _own = widget.controller == null;
    _controller = widget.controller ?? TextEditingController();
    _controller.addListener(_onText);
    _lastValue = null;
    _readInitialCode();
  }

  void _readInitialCode() {
    // Applying a deep link may notify the host. Wait until the parent has
    // finished building, and never replace a value typed in the meantime.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.mode == FlareInviteCodeMode.off) return;
      _applyPrefill();
      if (_controller.text.isEmpty) return;
      if (_controller.text != normalizeInviteCode(_controller.text)) {
        _onText();
      } else if (_lastValue != _controller.text) {
        _lastValue = _controller.text;
        _scheduleCheck(_controller.text);
      }
    });
  }

  void _unbindController() {
    _timer?.cancel();
    _controller.removeListener(_onText);
    if (_own) _controller.dispose();
  }

  @override
  void didUpdateWidget(covariant FlareInviteCodeField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      _unbindController();
      _bindController();
    } else if (old.prefill != widget.prefill || old.mode != widget.mode) {
      _readInitialCode();
    }
    if (widget.disabled || widget.mode == FlareInviteCodeMode.off) {
      if (_timer?.isActive ?? false) _lastValue = null;
      _timer?.cancel();
    } else if (old.disabled && _lastValue == null) {
      _readInitialCode();
    }
  }

  @override
  void dispose() {
    _unbindController();
    super.dispose();
  }

  // Deep-link prefill: applied once, while the field is empty, and checked like
  // a paste. A person who clears the field afterwards is not re-filled.
  void _applyPrefill() {
    final prefill = widget.prefill;
    if (_prefillApplied || widget.mode == FlareInviteCodeMode.off) return;
    if (prefill == null || prefill.isEmpty || _controller.text.isNotEmpty) {
      return;
    }
    final next = normalizeInviteCode(prefill);
    if (!isInviteCodeShape(next)) return;
    _prefillApplied = true;
    _controller.text = next;
  }

  void _onText() {
    if (!_controller.value.composing.isCollapsed) return;
    final next = normalizeInviteCode(_controller.text);
    if (next != _controller.text) {
      // Normalize in place, cursor at the end: the person sees what the server reads.
      _controller.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
      return; // the listener runs again with the normalized text
    }
    if (next == _lastValue) return;
    _lastValue = next;
    widget.onChanged?.call(next);
    _scheduleCheck(next);
    if (mounted) setState(() {});
  }

  // Debounced pre-check: one request about 400 ms after the last keystroke, and
  // only for a complete code.
  void _scheduleCheck(String value) {
    _timer?.cancel();
    _timer = null;
    final code = inviteCodeToCheck(
      value: value,
      mode: widget.mode,
      disabled: widget.disabled,
    );
    if (code == null || widget.onCheck == null) return;
    _timer = Timer(flareInviteCheckDebounce, () {
      _timer = null;
      if (code == _controller.text && _controller.value.composing.isCollapsed) {
        widget.onCheck?.call(code);
      }
    });
  }

  Widget? _scanButton(FlareStrings strings, bool auth) {
    final onScan = widget.onScan;
    if (onScan == null) return null;
    return FocusableActionDetector(
      enabled: !widget.disabled,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            onScan();
            return null;
          },
        ),
      },
      child: FlareIconButton(
        icon: 'scan',
        semanticLabel: strings.inviteCodeScan,
        variant: auth
            ? FlareIconButtonVariant.plain
            : FlareIconButtonVariant.tinted,
        customSize: auth ? FlareSizes.touchTarget : null,
        disabled: widget.disabled,
        onPressed: onScan,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = inviteCodeFieldState(
      mode: widget.mode,
      value: _controller.text,
      checking: widget.checking,
      checkResult: widget.checkResult,
      error: widget.error,
      disabled: widget.disabled,
    );
    if (state == FlareInviteCodeFieldState.off) return const SizedBox.shrink();
    final strings = FlareStrings.of(context);
    final colors = FlareColors.of(context);
    final auth = FlareAuthScope.maybeOf(context) != null;
    final success = auth ? colors.authSuccess : colors.successText;
    // A stale result for another code must not be shown as this code's verdict.
    final value = _controller.text;
    final resultMatches = isInviteCodeShape(value);
    final malformed =
        value.length >= flareInviteCodeMinLength && !resultMatches;
    final inviter = widget.checkResult?.inviterDisplayName?.trim();
    final String? errorLine = widget.error != null && widget.error!.isNotEmpty
        ? widget.error
        : (malformed ||
                  (state == FlareInviteCodeFieldState.invalid && resultMatches)
              ? strings.inviteCodeInvalid
              : null);
    Widget? status;
    if (state == FlareInviteCodeFieldState.checking) {
      status = _StatusLine(
        leading: SizedBox(
          width: FlareSizes.iconSizeSm,
          height: FlareSizes.iconSizeSm,
          child: CircularProgressIndicator(
            value: MediaQuery.disableAnimationsOf(context) ? .75 : null,
            strokeWidth: 2,
            color: colors.textSecondary,
          ),
        ),
        text: strings.inviteCodeChecking,
        color: colors.textSecondary,
      );
    } else if (state == FlareInviteCodeFieldState.valid && resultMatches) {
      status = _StatusLine(
        leading: FlareIcon(
          'success',
          size: FlareSizes.iconSizeSm,
          color: success,
        ),
        text: inviter != null && inviter.isNotEmpty
            ? strings.inviteCodeInviter.replaceAll('{name}', inviter)
            : strings.inviteCodeValid,
        color: success,
      );
    }
    final scan = _scanButton(strings, auth);
    final input = FlareInput(
      controller: _controller,
      focusNode: widget.focusNode,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      placeholder: widget.placeholder ?? strings.inviteCodePlaceholder,
      disabled: widget.disabled,
      monospace: !auth,
      error: errorLine,
      suffix: scan,
    );
    return FlareFormField(
      label: widget.label ?? strings.inviteCodeLabel,
      required: widget.mode == FlareInviteCodeMode.required,
      error: errorLine,
      hint: status == null ? widget.hint : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          input,
          if (status != null) ...[
            const SizedBox(height: FlareSizes.spacing2xs),
            Semantics(liveRegion: true, child: status),
          ],
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.leading,
    required this.text,
    required this.color,
  });
  final Widget leading;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final auth = FlareAuthScope.maybeOf(context) != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        leading,
        SizedBox(width: auth ? 7 : FlareSizes.spacing2xs),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: auth ? FlareSizes.fontSizeLg : FlareSizes.fontSizeSm,
              height: auth ? 1.5 : null,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
