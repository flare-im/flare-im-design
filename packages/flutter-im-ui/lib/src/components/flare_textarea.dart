import 'dart:ui' show SemanticsValidationResult;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/directory_data.dart';
import '../tokens/flare_tokens.dart';

/// A multi-line text input — auto-grows from [rows] up to [maxRows] (0 =
/// uncapped), with an optional character counter ([showCount] + [maxlength]) and
/// ⌘/Ctrl+Enter submit. Token-styled (bgSecondary → bgPrimary + focus ring on
/// focus). Custom-built from Flare tokens. Spec: Form/Textarea.
class FlareTextarea extends StatefulWidget {
  const FlareTextarea({
    super.key,
    this.value = '',
    this.placeholder,
    this.size = FlareControlSize.md,
    this.rows = 3,
    this.maxRows = 0,
    this.showCount = false,
    this.maxlength,
    this.disabled = false,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.error,
    this.onChanged,
    this.onSubmit,
  });

  final String value;
  final String? placeholder;
  final FlareControlSize size;

  /// Fixed visible rows before auto-grow kicks in.
  final int rows;

  /// Cap auto-grow at this many rows (0 = uncapped).
  final int maxRows;

  /// Show a character counter; requires [maxlength] for the "n / max" form.
  final bool showCount;
  final int? maxlength;
  final bool disabled;
  final bool autofocus;

  /// Optional focus managed by the host, for example when choosing a reply.
  final FocusNode? focusNode;

  /// Accessible field name when the visual label is drawn outside the input.
  final String? semanticLabel;

  /// The field's error (R6): an error border, and the text is read with the
  /// field as its hint, marked invalid.
  final String? error;
  final void Function(String)? onChanged;

  /// Raised on ⌘/Ctrl+Enter (the Vue `enter` event).
  final VoidCallback? onSubmit;

  @override
  State<FlareTextarea> createState() => _FlareTextareaState();
}

class _FlareTextareaState extends State<FlareTextarea> {
  late final TextEditingController _controller;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(FlareTextarea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      final sel = _controller.selection;
      _controller.value = _controller.value.copyWith(
        text: widget.value,
        selection: sel.baseOffset <= widget.value.length
            ? sel
            : TextSelection.collapsed(offset: widget.value.length),
        composing: TextRange.empty,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _fontSize => switch (widget.size) {
    FlareControlSize.sm => FlareSizes.fontSizeMd,
    FlareControlSize.md => FlareSizes.fontSizeLg,
    FlareControlSize.lg => FlareSizes.fontSizeXl,
  };

  EdgeInsets get _padding => switch (widget.size) {
    FlareControlSize.sm => const EdgeInsets.symmetric(
      horizontal: FlareSizes.spacing2sm,
      vertical: FlareSizes.spacingSm,
    ),
    FlareControlSize.md => const EdgeInsets.symmetric(
      horizontal: FlareSizes.spacingMd,
      vertical: FlareSizes.spacing2sm,
    ),
    FlareControlSize.lg => const EdgeInsets.symmetric(
      horizontal: FlareSizes.spacing2md,
      vertical: FlareSizes.spacingMd,
    ),
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
      final pressed = HardwareKeyboard.instance.logicalKeysPressed;
      final meta =
          pressed.contains(LogicalKeyboardKey.metaLeft) ||
          pressed.contains(LogicalKeyboardKey.metaRight) ||
          pressed.contains(LogicalKeyboardKey.controlLeft) ||
          pressed.contains(LogicalKeyboardKey.controlRight);
      final composing = _controller.value.composing;
      if (meta && !widget.disabled && composing.isCollapsed) {
        widget.onSubmit?.call();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final count = widget.value.characters.length;

    return Opacity(
      opacity: widget.disabled ? FlareOpacity.disabled : 1,
      child: AnimatedContainer(
        duration: FlareMotion.fast,
        decoration: BoxDecoration(
          color: _focused ? colors.bgPrimary : colors.bgSecondary,
          borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
          border: Border.all(
            color: widget.error != null
                ? colors.error
                : _focused
                ? colors.borderSelected
                : colors.borderPrimary,
          ),
          boxShadow: _focused
              ? [
                  BoxShadow(
                    color: colors.focusRing,
                    blurRadius: 0,
                    spreadRadius: FlareSizes.componentFocusRingWidth,
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            Padding(
              padding: _padding,
              child: MergeSemantics(
                child: Semantics(
                  label: widget.semanticLabel,
                  hint: widget.error,
                  validationResult: widget.error != null
                      ? SemanticsValidationResult.invalid
                      : SemanticsValidationResult.none,
                  child: Focus(
                    canRequestFocus: false,
                    onFocusChange: (focused) =>
                        setState(() => _focused = focused),
                    onKeyEvent: _onKey,
                    child: TextField(
                      controller: _controller,
                      focusNode: widget.focusNode,
                      enabled: !widget.disabled,
                      autofocus: widget.autofocus,
                      minLines: widget.rows,
                      maxLines: widget.maxRows > 0 ? widget.maxRows : null,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      maxLength: widget.maxlength,
                      cursorColor: colors.primary,
                      style: TextStyle(
                        fontSize: _fontSize,
                        height: FlareSizes.lineHeightNormal,
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        counterText: '',
                        border: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintText: widget.placeholder,
                        hintStyle: TextStyle(
                          fontSize: _fontSize,
                          color: colors.textTertiary,
                        ),
                      ),
                      onChanged: widget.onChanged,
                    ),
                  ),
                ),
              ),
            ),
            if (widget.showCount)
              Positioned(
                right: FlareSizes.spacing2sm,
                bottom: FlareSizes.spacing2xs,
                child: Text(
                  widget.maxlength != null
                      ? '$count / ${widget.maxlength}'
                      : '$count',
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeSm,
                    color: colors.textTertiary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
