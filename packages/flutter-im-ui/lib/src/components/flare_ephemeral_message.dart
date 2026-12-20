import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/message_data.dart';
import '../models/message_lifecycle.dart';
import '../models/message_surface.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_message_card_shell.dart';
import 'flare_message_content_view.dart';
import 'flare_message_meta.dart';
import 'flare_modal.dart';
import 'flare_private_memory_image.dart';
import 'flare_progress_bar.dart';
import 'flare_route_scope.dart';

/// The timeline has just a label. The viewer alone receives the opened body.
class FlareEphemeralMessageCard extends StatelessWidget {
  const FlareEphemeralMessageCard({
    super.key,
    required this.message,
    required this.self,
    required this.selecting,
  });

  final FlareMessageData message;
  final bool self;
  final bool selecting;

  @override
  Widget build(BuildContext context) {
    final words = FlareStrings.of(context);
    final colors = FlareColors.of(context);
    final photo =
        message.lifecycle?.ephemeral == FlareMessageEphemeralState.readOnce;
    final open = context
        .dependOnInheritedWidgetOfExactType<FlareContentScope>()
        ?.onOpenEphemeral;
    return Column(
      crossAxisAlignment: self
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: FlareSizes.spacingXs,
      children: [
        FlareMessageCardShell(
          maxWidth: FlareSizes.componentEphemeralCardWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: FlareSizes.spacingSm,
            children: [
              Row(
                spacing: FlareSizes.spacingSm,
                children: [
                  FlareIcon(
                    photo ? 'eye-off' : 'clock',
                    color: colors.primaryText,
                  ),
                  Expanded(
                    child: Text(
                      photo
                          ? words.messageReadOnce
                          : words.messageBurnAfterRead,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: FlareSizes.fontSizeLg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    photo
                        ? words.messageEphemeralPhotoType
                        : words.messageEphemeralTextType,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: FlareSizes.fontSizeSm,
                    ),
                  ),
                ],
              ),
              Text(
                self
                    ? (photo
                          ? words.messageReadOnceSentHint
                          : words.messageBurnSentHint)
                    : (photo ? words.messageReadOnceHint : words.messageBurnHint),
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: FlareSizes.fontSizeMd,
                ),
              ),
              if (!self)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FlareButton(
                      label: open == null
                          ? words.messageOpenOnline
                          : words.messageOpenOnce,
                      appearance: FlareButtonAppearance.text,
                      size: FlareControlSize.sm,
                      maintainTouchTarget: true,
                      disabled: selecting || open == null,
                      onPressed: selecting || open == null
                          ? null
                          : () => open(message),
                    ),
                    if (open != null && !selecting)
                      FlareIcon(
                        'chevron-right',
                        size: FlareSizes.iconSizeSm,
                        color: colors.primaryText,
                      ),
                  ],
                ),
            ],
          ),
        ),
        FlareMessageMeta(
          timestamp: message.timeLabel,
          placement: FlareMessageMetaPlacement.below,
          status: self ? message.status : null,
        ),
      ],
    );
  }
}

/// Short-lived response for the current viewer. Image bytes are consumed and
/// cleared by the viewer, never passed to ImageCache or a media controller.
class FlareEphemeralContent {
  const FlareEphemeralContent.text(String this.text, this.remaining)
    : image = null;
  const FlareEphemeralContent.image(Uint8List this.image, this.remaining)
    : text = null;

  final String? text;
  final Uint8List? image;
  final Duration remaining;
}

/// A single explicit open. The host returns null for expired/consumed rows
/// and throws on a transport failure. The viewer never reissues the command.
class FlareEphemeralViewer extends StatefulWidget {
  const FlareEphemeralViewer._({required this.photo, required this.open});

  final bool photo;
  final Future<FlareEphemeralContent?> Function() open;

  static Future<void> show(
    BuildContext context, {
    required bool photo,
    required Future<FlareEphemeralContent?> Function() open,
    required FlareRouteScope scope,
  }) => FlareModal.show<void>(
    context,
    framed: false,
    builder: (viewer) =>
        scope.guard(viewer, FlareEphemeralViewer._(photo: photo, open: open)),
  );

  @override
  State<FlareEphemeralViewer> createState() => _FlareEphemeralViewerState();
}

class _FlareEphemeralViewerState extends State<FlareEphemeralViewer>
    with WidgetsBindingObserver {
  Timer? _expiry;
  Timer? _countdown;
  bool _closed = false;
  bool _failed = false;
  bool _expired = false;
  String? _text;
  Uint8List? _image;
  int _seconds = 0;
  int _initial = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Consuming can synchronously publish a new timeline to the chat below.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_closed) unawaited(_open());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _close();
  }

  Future<void> _open() async {
    Uint8List? bytes;
    try {
      final result = await widget.open();
      bytes = result?.image;
      if (_closed) return;
      if (result == null || result.remaining <= Duration.zero) {
        setState(() => _expired = true);
        return;
      }
      const limit = Duration(seconds: 10);
      final remaining = !widget.photo && result.remaining > limit
          ? limit
          : result.remaining;
      _expiry = Timer(remaining, _close);
      if (widget.photo && bytes != null) {
        setState(() => _image = bytes);
      } else if (!widget.photo && result.text != null) {
        _initial = (remaining.inMilliseconds / 1000).ceil();
        _seconds = _initial;
        _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (!_closed) setState(() => _seconds = _initial - timer.tick);
        });
        setState(() => _text = result.text);
      } else {
        setState(() => _failed = true);
      }
    } catch (_) {
      if (!_closed) setState(() => _failed = true);
    } finally {
      if (bytes != null && !identical(bytes, _image)) {
        bytes.fillRange(0, bytes.length, 0);
      }
    }
  }

  void _forget() {
    _closed = true;
    _expiry?.cancel();
    _countdown?.cancel();
    _text = null;
    _image?.fillRange(0, _image!.length, 0);
    _image = null;
  }

  void _close() {
    if (_closed) return;
    final route = ModalRoute.of(context);
    setState(_forget);
    if (route?.isCurrent == true) {
      Navigator.of(context).pop();
    } else if (route?.isActive == true) {
      Navigator.of(context).removeRoute(route!);
    }
  }

  @override
  void dispose() {
    _forget();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = FlareStrings.of(context);
    return PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped && !_closed) setState(_forget);
      },
      child: FlareModal(
        title: widget.photo
            ? words.messageReadOnce
            : words.messageBurnAfterRead,
        onClose: _close,
        footer: [
          if (_text != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              spacing: FlareSizes.spacingSm,
              children: [
                Text(
                  words.messageBurnCountdown.replaceAll(
                    '{seconds}',
                    '$_seconds',
                  ),
                ),
                FlareProgressBar(
                  value: _seconds / _initial,
                  label: words.messageBurnAfterRead,
                ),
              ],
            ),
        ],
        child: SelectionContainer.disabled(child: _body(words)),
      ),
    );
  }

  Widget _body(FlareStrings words) {
    if (_closed) return const SizedBox.shrink();
    if (_failed) return Text(words.messageOpenFailed);
    if (_expired) return Text(words.messageExpired);
    if (_text != null) return Text(_text!);
    if (_image == null) {
      return FlareProgressBar(label: words.loading);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: FlareSizes.spacingMd,
      children: [
        FlarePrivateMemoryImage(
          bytes: _image!,
          semanticLabel: words.actionImage,
          errorBuilder: (_) => Text(words.messageOpenFailed),
        ),
        Text(words.messageReadOnceHint),
      ],
    );
  }
}
