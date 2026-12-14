import 'dart:ui' show SemanticsValidationResult;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'auth_scope.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'icon_control.dart';

/// General text input — single/multi-line, char limit, clearable, disabled.
/// Spec: General/Input (`FlareInput`).
class FlareInput extends StatefulWidget {
  const FlareInput({
    super.key,
    this.controller,
    this.placeholder,
    this.semanticLabel,
    this.multiline = false,
    this.size = FlareControlSize.md,
    this.secure = false,
    this.ephemeral = false,
    this.revealable = false,
    this.maxLength,
    this.disabled = false,
    this.clearable = false,
    this.autofocus = false,
    this.keyboardType,
    this.focusNode,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.prefix,
    this.suffix,
    this.monospace = false,
    this.error,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final String? placeholder;

  /// Accessible field name when the visual label is drawn outside the input.
  final String? semanticLabel;
  final bool multiline;
  final FlareControlSize size;

  /// Optional leading widget rendered inside the field (e.g. a search icon).
  final Widget? prefix;

  /// Action within the outline. A text action wraps beneath the editor on
  /// narrow or enlarged auth forms, leaving both controls fully reachable.
  final Widget? suffix;

  /// Host-owned editor focus for returning to a failed field and advancing
  /// through fields without stopping at auxiliary controls.
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;

  /// Mask the value (password entry). Mutually exclusive with [multiline].
  final bool secure;

  /// Disable clipboard actions and IME personalization for sensitive input.
  final bool ephemeral;

  /// A secure field the person can unmask: the field draws the reveal key itself, named by the kit.
  final bool revealable;
  final int? maxLength;
  final bool disabled;
  final bool clearable;

  /// Request focus when first shown (e.g. the primary field in a dialog).
  final bool autofocus;

  /// The platform keyboard best suited to this input's content.
  final TextInputType? keyboardType;

  /// Semantic autofill roles such as username, password, or one-time code.
  final Iterable<String>? autofillHints;

  /// Optional platform input constraints such as digits-only entry.
  final List<TextInputFormatter>? inputFormatters;

  /// Draw the value in the platform's monospaced face (codes, identifiers);
  /// the field's geometry does not change.
  final bool monospace;

  /// The field's error (R6): an error border, and the text is read with the
  /// field as its hint, marked invalid.
  final String? error;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<FlareInput> createState() => _FlareInputState();
}

class _FlareInputState extends State<FlareInput> {
  // 不能是 final:元素被复用到另一个 FlareInput 时 widget.controller 会换,
  // 不跟着换就会出现两个输入框共用一个 controller、内容互相镜像(注册页昵称/密码曾这样)。
  late TextEditingController _controller =
      widget.controller ?? TextEditingController();
  late String _previousText = _controller.text;
  bool _auth = false;
  bool _own = false;
  bool _focused = false;

  /// Unmasking is the person's own, momentary choice: it lives in the field and is never reported.
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _own = widget.controller == null;
    _previousText = _controller.text;
    _controller.addListener(_onChange);
  }

  void _onChange() {
    if (_auth && _previousText == _controller.text) return;
    _previousText = _controller.text;
    widget.onChanged?.call(_controller.text);
    if (widget.maxLength != null || widget.clearable) setState(() {});
  }

  // The default onEditingComplete clears the composing range before
  // onSubmitted and advances to the next focusable (possibly the eye).
  // Let the host pick the next editor and ignore IME confirmation.
  void _completeAuthInput() {
    if (_controller.value.composing.isCollapsed && !widget.disabled) {
      widget.onSubmitted?.call(_controller.text);
    }
  }

  @override
  void didUpdateWidget(covariant FlareInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    _controller.removeListener(_onChange);
    if (_own) _controller.dispose();
    _own = widget.controller == null;
    _revealed = false;
    _controller = widget.controller ?? TextEditingController();
    _previousText = _controller.text;
    _controller.addListener(_onChange);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    if (_own) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final scope = FlareAuthScope.maybeOf(context);
    _auth = scope != null;
    final field = FlareAuthField.maybeOf(context);
    final error = widget.error ?? field?.error;
    final touch = switch (Theme.of(context).platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    final minHeight = _auth
        ? FlareAuthScope.controlHeight
        : switch (widget.size) {
            FlareControlSize.sm =>
              touch ? FlareSizes.touchTargetMin : FlareSizes.controlHeightSm,
            FlareControlSize.md =>
              touch ? FlareSizes.touchTargetMin : FlareSizes.controlHeightMd,
            FlareControlSize.lg => FlareSizes.controlHeightLg,
          };
    final actionWidth = _auth
        ? FlareSizes.touchTarget
        : touch
        ? FlareSizes.touchTargetMin
        : FlareSizes.controlHeightSm;
    final actions = _actions(context, colors, minHeight, actionWidth);
    final editor = _editor(colors, field, error);
    final textAction = _auth && widget.suffix is FlareButton;
    final stack =
        textAction &&
        (scope!.viewport.width <= 320 * scope.scale || scope.scale > 1.4);
    final radius = BorderRadius.circular(
      _auth ? FlareSizes.radiusCard : FlareSizes.radiusLg,
    );
    final outline = error != null
        ? (_auth ? colors.errorText : colors.error)
        : _focused
        ? colors.borderSelected
        : _auth
        ? colors.authOutline
        : colors.borderPrimary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (value) => setState(() => _focused = value),
          child: Container(
            decoration: BoxDecoration(
              color: _auth ? colors.bgPrimary : colors.bgSecondary,
              borderRadius: radius,
              boxShadow: _focused && !_auth
                  ? [
                      BoxShadow(
                        color: colors.focusRing,
                        spreadRadius: FlareSizes.componentFocusRingWidth,
                      ),
                    ]
                  : null,
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: outline,
                width: _auth && _focused ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _controlRow(editor, actions, minHeight, textAction, stack),
                if (stack) ...[
                  Divider(height: 1, thickness: 1, color: colors.authOutline),
                  FlareAuthInputAction(child: widget.suffix!),
                ],
              ],
            ),
          ),
        ),
        if (widget.maxLength case final limit?) _counter(colors, limit),
      ],
    );
  }

  Widget _controlRow(
    Widget editor,
    List<Widget> actions,
    double minHeight,
    bool textAction,
    bool stack,
  ) {
    final pad = _auth ? FlareSizes.spacing2md + 1 : FlareSizes.spacingMd;
    final trailing = actions.isNotEmpty || (widget.suffix != null && !stack);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: pad,
          end: trailing ? 0 : pad,
        ),
        child: Row(
          children: [
            if (widget.prefix != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  end: FlareSizes.spacingSm,
                ),
                child: widget.prefix!,
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: _auth
                      ? FlareSizes.spacing2sm
                      : widget.multiline
                      ? FlareSizes.spacingSm
                      : FlareSizes.spacingXs,
                ),
                child: editor,
              ),
            ),
            ...actions,
            if (widget.suffix != null && !stack)
              if (textAction)
                FlareAuthInputAction(child: widget.suffix!)
              else
                widget.suffix!,
          ],
        ),
      ),
    );
  }

  Widget _editor(FlareColors colors, FlareAuthField? field, String? error) {
    final label = widget.semanticLabel ?? field?.label;
    final handleCompletion = _auth && widget.onSubmitted != null;
    final sensitive = widget.ephemeral || (_auth && widget.secure);
    return MergeSemantics(
      child: Semantics(
        label: label ?? widget.placeholder,
        identifier: label,
        isRequired: field?.required,
        hint: error,
        validationResult: error != null
            ? SemanticsValidationResult.invalid
            : SemanticsValidationResult.none,
        child: TextField(
          obscureText: widget.secure && !widget.multiline && !_revealed,
          controller: _controller,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          autofillHints: widget.ephemeral ? null : widget.autofillHints,
          enableInteractiveSelection: !widget.ephemeral,
          enableIMEPersonalizedLearning: !sensitive,
          autocorrect: !widget.ephemeral && !_auth,
          enableSuggestions: !sensitive,
          inputFormatters: widget.inputFormatters,
          enabled: !widget.disabled,
          minLines: 1,
          maxLines: widget.multiline ? 6 : 1,
          maxLength: widget.maxLength,
          onEditingComplete: handleCompletion ? _completeAuthInput : null,
          onSubmitted: handleCompletion ? null : widget.onSubmitted,
          scrollPadding: _auth
              ? const EdgeInsets.fromLTRB(
                  FlareSizes.spacingXl,
                  52,
                  FlareSizes.spacingXl,
                  72,
                )
              : const EdgeInsets.all(FlareSizes.spacingXl),
          buildCounter:
              (
                _, {
                required currentLength,
                required maxLength,
                required isFocused,
              }) => null,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: _auth ? FlareAuthScope.inputSize : FlareSizes.fontSizeLg,
            height: _auth ? 1.4 : null,
            fontFamily: widget.monospace ? 'monospace' : null,
            fontFamilyFallback: widget.monospace
                ? const ['Menlo', 'Roboto Mono', 'Courier New']
                : null,
            letterSpacing: widget.monospace
                ? 1.2
                : _auth
                ? 0
                : null,
          ),
          cursorColor: _auth ? colors.primaryText : null,
          decoration: InputDecoration(
            isCollapsed: true,
            border: InputBorder.none,
            hintText: widget.placeholder,
            hintStyle: TextStyle(
              color: _auth ? colors.textSecondary : colors.textTertiary,
              fontSize: _auth ? FlareSizes.fontSize2xl : null,
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _actions(
    BuildContext context,
    FlareColors colors,
    double minHeight,
    double actionWidth,
  ) {
    if (widget.disabled && !_auth) return const [];
    final reveal = widget.secure && widget.revealable && !widget.multiline;
    final clear =
        widget.clearable && !widget.secure && _controller.text.isNotEmpty;
    if (!reveal && !clear) return const [];
    final strings = FlareStrings.of(context);
    return [
      FlareIconControl(
        enabled: !widget.disabled,
        minHeight: minHeight,
        minWidth: actionWidth,
        label: clear
            ? strings.clear
            : _revealed
            ? strings.inputHide
            : strings.inputReveal,
        onTap: clear
            ? _controller.clear
            : () => setState(() => _revealed = !_revealed),
        child: FlareIcon(
          clear
              ? 'close'
              : _revealed
              ? 'eye-off'
              : 'eye',
          size: _auth ? FlareSizes.iconSizeMd : 18,
          color: _auth ? colors.textSecondary : colors.textTertiary,
        ),
      ),
    ];
  }

  Widget _counter(FlareColors colors, int limit) => Padding(
    padding: const EdgeInsets.only(top: FlareSizes.spacingXs),
    child: Align(
      alignment: Alignment.centerRight,
      child: Text(
        '${_controller.text.characters.length}/$limit',
        style: TextStyle(
          fontSize: FlareSizes.fontSizeXs,
          color: _controller.text.characters.length >= limit
              ? colors.error
              : colors.textTertiary,
        ),
      ),
    ),
  );
}
