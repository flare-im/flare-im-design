import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'composer/flare_composer_parts.dart';
import 'flare_button.dart';
import 'flare_textarea.dart';

/// The comment box under a moment opened on its own (an inbox's detail view):
/// an optional reply strip naming the comment being answered, the host's
/// error, a one-to-three-line field and Send. Spec: Moments/CommentComposer
/// (`FlareCommentComposer`), the Vue kit's component of the same name.
///
/// Controlled: the host owns [value] (a draft per moment survives closing the
/// view), [replyTo], [error] and [busy]. Send — or ⌘/Ctrl+Enter; Enter alone
/// is a new line — reports [onSubmit] when the trimmed text is not empty and
/// nothing is [busy] or [disabled]. After a failure the key reads Retry. The
/// count appears from 80% of [maxLength].
class FlareCommentComposer extends StatefulWidget {
  const FlareCommentComposer({
    super.key,
    required this.value,
    required this.onChanged,
    this.onSubmit,
    this.replyTo,
    this.onCancelReply,
    this.error,
    this.busy = false,
    this.disabled = false,
    this.maxLength = 500,
    this.placeholder,
  }) : _onCancel = null,
       _replyDescription = null;

  /// A focused two-to-five-line form for a feed's comment sheet. The reply
  /// target is fixed when opening. Cancel closes the entire form.
  const FlareCommentComposer.sheet({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onSubmit,
    required VoidCallback onCancel,
    String? replyDescription,
    this.error,
    this.busy = false,
    this.disabled = false,
    this.maxLength = 500,
    this.placeholder,
  }) : _onCancel = onCancel,
       _replyDescription = replyDescription,
       replyTo = null,
       onCancelReply = null;

  final VoidCallback? _onCancel;
  final String? _replyDescription;

  final String value;
  final ValueChanged<String> onChanged;
  final VoidCallback? onSubmit;
  final FlareMomentComment? replyTo;
  final VoidCallback? onCancelReply;
  final String? error;
  final bool busy;
  final bool disabled;
  final int maxLength;

  /// The empty field's hint; the host's "Comment…".
  final String? placeholder;

  @override
  State<FlareCommentComposer> createState() => _FlareCommentComposerState();
}

class _FlareCommentComposerState extends State<FlareCommentComposer> {
  final _focus = FocusNode();
  bool get _locked => widget.busy || widget.disabled;
  bool get _canSubmit => !_locked && widget.value.trim().isNotEmpty;

  @override
  void didUpdateWidget(FlareCommentComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reply = widget.replyTo;
    if (!_locked && reply != null && reply.id != oldWidget.replyTo?.id) {
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    if (_canSubmit) widget.onSubmit?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final sheet = widget._onCancel != null;
    final reply = widget.replyTo;
    final error = widget.error;
    final field = FlareTextarea(
      focusNode: _focus,
      autofocus: !_locked && (sheet || reply != null),
      value: widget.value,
      placeholder: widget.placeholder,
      semanticLabel: reply == null
          ? widget._replyDescription ?? strings.comment
          : strings.momentReplyToComment(reply.author.name, reply.text),
      size: FlareControlSize.sm,
      rows: sheet ? 2 : 1,
      maxRows: sheet ? 5 : 3,
      maxlength: widget.maxLength,
      showCount: widget.value.characters.length >= widget.maxLength * 0.8,
      disabled: _locked,
      onChanged: widget.onChanged,
      onSubmit: _submit,
    );
    final failed = error != null && error.isNotEmpty;
    final status = failed
        ? Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: TextStyle(
                fontSize: sheet ? FlareSizes.fontSizeLg : FlareSizes.fontSizeSm,
                color: colors.errorText,
              ),
            ),
          )
        : null;
    final send = FlareButton(
      size: sheet ? FlareControlSize.md : FlareControlSize.sm,
      block: sheet,
      loading: widget.busy,
      disabled: !_canSubmit,
      label: failed ? strings.retry : strings.send,
      onPressed: _submit,
    );
    return Semantics(
      container: true,
      label: strings.comment,
      liveRegion: widget.busy,
      value: widget.busy ? strings.messageSending : null,
      child: sheet
          ? _sheet(strings, colors, field, status, send)
          : _inline(strings, field, status, send),
    );
  }

  Widget _inline(
    FlareStrings strings,
    Widget field,
    Widget? status,
    Widget send,
  ) {
    final reply = widget.replyTo;
    return Padding(
      padding: const EdgeInsets.only(bottom: FlareSizes.spacingSm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (reply != null)
            FlareComposerReplyStrip(
              senderName: reply.author.name,
              summary: reply.text,
              label: strings.momentReplyTo,
              onCancel: _locked ? null : widget.onCancelReply,
            ),
          if (status != null) ...[
            status,
            const SizedBox(height: FlareSizes.spacingXs),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: FlareSizes.spacingSm,
            children: [
              Expanded(child: field),
              send,
            ],
          ),
        ],
      ),
    );
  }

  Widget _sheet(
    FlareStrings strings,
    FlareColors colors,
    Widget field,
    Widget? status,
    Widget send,
  ) {
    final description = widget._replyDescription;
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
          if (description != null) ...[
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.textSecondary),
            ),
            const SizedBox(height: FlareSizes.spacingSm),
          ],
          field,
          if (status != null) ...[
            const SizedBox(height: FlareSizes.spacingSm),
            status,
          ],
          const SizedBox(height: FlareSizes.spacingLg),
          Row(
            spacing: FlareSizes.spacingMd,
            children: [
              Expanded(
                child: FlareButton(
                  label: strings.cancel,
                  variant: FlareButtonVariant.secondary,
                  block: true,
                  disabled: _locked,
                  onPressed: widget._onCancel,
                ),
              ),
              Expanded(child: send),
            ],
          ),
        ],
      ),
    );
  }
}
