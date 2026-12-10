import 'dart:ui' show SemanticsValidationResult;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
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
    this.autofillHints,
    this.inputFormatters,
    this.prefix,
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
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);
  bool _own = false;
  bool _focused = false;

  /// Unmasking is the person's own, momentary choice: it lives in the field and is never reported.
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _own = widget.controller == null;
    _controller.addListener(_onChange);
  }

  void _onChange() {
    widget.onChanged?.call(_controller.text);
    if (widget.maxLength != null || widget.clearable) setState(() {});
  }

  void _onFocus() => setState(() => _focused = _focus.hasFocus);

  @override
  void didUpdateWidget(covariant FlareInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    _controller.removeListener(_onChange);
    if (_own) _controller.dispose();
    _own = widget.controller == null;
    _controller = widget.controller ?? TextEditingController();
    _controller.addListener(_onChange);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    _focus.removeListener(_onFocus);
    _focus.dispose();
    if (_own) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final atLimit =
        widget.maxLength != null &&
        _controller.text.characters.length >= widget.maxLength!;
    final showClear =
        widget.clearable &&
        !widget.secure &&
        _controller.text.isNotEmpty &&
        !widget.disabled;
    final showReveal =
        widget.secure &&
        widget.revealable &&
        !widget.multiline &&
        !widget.disabled;
    final touch = switch (Theme.of(context).platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    final minHeight = switch (widget.size) {
      FlareControlSize.sm =>
        touch ? FlareSizes.touchTargetMin : FlareSizes.controlHeightSm,
      FlareControlSize.md =>
        touch ? FlareSizes.touchTargetMin : FlareSizes.controlHeightMd,
      FlareControlSize.lg => FlareSizes.controlHeightLg,
    };
    final actionWidth = touch
        ? FlareSizes.touchTargetMin
        : FlareSizes.controlHeightSm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: colors.bgSecondary,
            borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
            boxShadow: _focused
                ? [
                    BoxShadow(
                      color: colors.focusRing,
                      spreadRadius: FlareSizes.componentFocusRingWidth,
                    ),
                  ]
                : null,
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
            border: Border.all(
              color: widget.error != null
                  ? colors.error
                  : _focused
                  ? colors.borderSelected
                  : colors.borderPrimary,
              width: 1,
            ),
          ),
          padding: EdgeInsetsDirectional.only(
            start: FlareSizes.spacingMd,
            end: showClear || showReveal ? 0 : FlareSizes.spacingMd,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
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
                    padding: const EdgeInsets.symmetric(
                      vertical: FlareSizes.spacingSm,
                    ),
                    child: MergeSemantics(
                      child: Semantics(
                        label: widget.semanticLabel ?? widget.placeholder,
                        identifier: widget.semanticLabel,
                        hint: widget.error,
                        validationResult: widget.error != null
                            ? SemanticsValidationResult.invalid
                            : SemanticsValidationResult.none,
                        child: TextField(
                          obscureText:
                              widget.secure && !widget.multiline && !_revealed,
                          controller: _controller,
                          focusNode: _focus,
                          autofocus: widget.autofocus,
                          keyboardType: widget.keyboardType,
                          autofillHints: widget.ephemeral
                              ? null
                              : widget.autofillHints,
                          enableInteractiveSelection: !widget.ephemeral,
                          enableIMEPersonalizedLearning: !widget.ephemeral,
                          autocorrect: !widget.ephemeral,
                          enableSuggestions: !widget.ephemeral,
                          inputFormatters: widget.inputFormatters,
                          enabled: !widget.disabled,
                          minLines: 1,
                          maxLines: widget.multiline ? 6 : 1,
                          maxLength: widget.maxLength,
                          onSubmitted: widget.onSubmitted,
                          buildCounter:
                              (
                                _, {
                                required currentLength,
                                maxLength,
                                required isFocused,
                              }) => null,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: FlareSizes.fontSizeLg,
                            fontFamily: widget.monospace ? 'monospace' : null,
                            fontFamilyFallback: widget.monospace
                                ? const ['Menlo', 'Roboto Mono', 'Courier New']
                                : null,
                            letterSpacing: widget.monospace ? 1.2 : null,
                          ),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: widget.placeholder,
                            hintStyle: TextStyle(color: colors.textTertiary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (showClear)
                  FlareIconControl(
                    minHeight: minHeight,
                    minWidth: actionWidth,
                    label: FlareStrings.of(context).clear,
                    onTap: () => _controller.clear(),
                    child: FlareIcon(
                      'close',
                      size: 18,
                      color: colors.textTertiary,
                    ),
                  ),
                if (showReveal)
                  FlareIconControl(
                    minHeight: minHeight,
                    minWidth: actionWidth,
                    label: _revealed
                        ? FlareStrings.of(context).inputHide
                        : FlareStrings.of(context).inputReveal,
                    onTap: () => setState(() => _revealed = !_revealed),
                    child: FlareIcon(
                      _revealed ? 'eye-off' : 'eye',
                      size: 18,
                      color: colors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (widget.maxLength != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${_controller.text.characters.length}/${widget.maxLength}',
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeXs,
                  color: atLimit ? colors.error : colors.textTertiary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
