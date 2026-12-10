import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/capability_ui.dart';
import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_input.dart';

/// A host-owned panel that hands the secret directly to the submit callback.
class FlareSealedInputPanel extends StatefulWidget {
  const FlareSealedInputPanel({
    super.key,
    required this.prompt,
    required this.pluginName,
    this.pluginIcon,
    required this.kind,
    required this.onSubmit,
    required this.onCancel,
  });

  final String prompt, pluginName;
  final String? pluginIcon;
  final FlareSealedKind kind;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancel;

  @override
  State<FlareSealedInputPanel> createState() => _FlareSealedInputPanelState();
}

class _FlareSealedInputPanelState extends State<FlareSealedInputPanel> {
  final _input = TextEditingController();
  bool _finished = false;

  bool get _valid =>
      _input.text.isNotEmpty && utf8.encode(_input.text).length <= 4096;

  void _finish({required bool submit}) {
    if (_finished || (submit && !_valid)) return;
    _finished = true;
    try {
      if (submit) widget.onSubmit(_input.text);
    } finally {
      _input.clear();
    }
    if (!submit) widget.onCancel();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    final pin = widget.kind == FlareSealedKind.pin;
    final icon = widget.pluginIcon;
    final body = Padding(
      padding: const EdgeInsets.all(FlareSizes.spacingLg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlareSizes.spacingSm,
        children: [
          Row(
            spacing: FlareSizes.spacingSm,
            children: [
              FlareIcon(
                icon != null && flareIconMap.containsKey(icon)
                    ? icon
                    : 'plugin',
              ),
              Flexible(child: Text(widget.pluginName)),
            ],
          ),
          Text(
            widget.prompt,
            style: TextStyle(
              color: FlareColors.of(context).textPrimary,
              fontSize: FlareSizes.fontSizeLg,
              fontWeight: FontWeight.w600,
            ),
          ),
          FlareInput(
            controller: _input,
            semanticLabel: widget.prompt,
            secure: true,
            ephemeral: true,
            autofocus: true,
            keyboardType: pin
                ? TextInputType.number
                : TextInputType.visiblePassword,
            inputFormatters: [
              if (pin) FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4096),
            ],
            onSubmitted: (_) => _finish(submit: true),
          ),
          ListenableBuilder(
            listenable: _input,
            builder: (context, _) => FlareButton(
              label: strings.confirm,
              onPressed: !_finished && _valid
                  ? () => _finish(submit: true)
                  : null,
            ),
          ),
          FlareButton(
            label: strings.cancel,
            variant: FlareButtonVariant.quiet,
            onPressed: () => _finish(submit: false),
          ),
        ],
      ),
    );
    return PopScope<Object?>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_finished) {
          _finished = true;
          _input.clear();
        }
      },
      child: body,
    );
  }
}
