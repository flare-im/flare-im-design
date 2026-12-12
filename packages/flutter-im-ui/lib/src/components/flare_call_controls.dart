import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'call_stage.dart';
import 'flare_call_device_picker.dart';

/// Audio vs video call — spec union `'audio' | 'video'`.
enum FlareCallMode { audio, video }

/// Call control bar — microphone, camera, speaker, flip, hang up (adapts to
/// audio/video), drawn on the dark call stage. Each device key is a switch
/// named by its device and announced as on while the device is on. A long
/// press (or a right click) on the microphone or speaker key opens that key's
/// own device list; their captions name the device in use. Spec:
/// Call/CallControls (`FlareCallControls`), docs/plugin-experience.md §3.3.
///
/// Microphone, hang-up and speaker split the bottom row in three equal
/// columns, hang-up in the middle, each a third of the bar and at most three
/// discs wide, so a device name has that much room under its key. Camera and
/// flip (flip on phone video only) or "switch to video" (audio), and add
/// member stand in a centred row above, spacingLg apart on phones and
/// spacing2xl on PC; that row never wraps. Every key, hang-up included, has
/// its 12 caption under it. On desktop, M toggles the microphone, V the
/// camera and Ctrl/⌘+Shift+H hangs up; the tooltips say so.
class FlareCallControls extends StatelessWidget {
  const FlareCallControls({
    super.key,
    this.muted = false,
    this.cameraOn = true,
    this.speakerOn = false,
    this.speakerPicker = false,
    this.onPickDevices,
    this.microphoneName,
    this.speakerName,
    this.mode = FlareCallMode.video,
    this.disabled = false,
    this.showAddMember,
    this.onToggleMute,
    this.onToggleCamera,
    this.onToggleSpeaker,
    this.onSwitchCamera,
    this.onHangup,
    this.onAddMember,
    this.onStartVideo,
  });

  final bool muted;
  final bool cameraOn;
  final bool speakerOn;

  /// The speaker key opens the speaker list instead of switching the
  /// loudspeaker (a desktop, or a phone with a headset to route to).
  final bool speakerPicker;

  /// Opens the list of [FlareCallDeviceKind.microphone] or
  /// [FlareCallDeviceKind.speaker] devices, anchored on that key, on a long
  /// press or a right click; null leaves the keys without lists.
  final void Function(BuildContext anchor, FlareCallDeviceKind kind)?
  onPickDevices;

  /// The microphone and speaker in use, as their keys' captions; null
  /// captions the key with its name.
  final String? microphoneName;
  final String? speakerName;
  final FlareCallMode mode;

  /// No media session yet: every key but hang-up is disabled, drawn at
  /// [FlareOpacity.disabled].
  final bool disabled;

  /// Draws the add-member key; null draws it whenever [onAddMember] is given.
  final bool? showAddMember;
  final VoidCallback? onToggleMute;
  final VoidCallback? onToggleCamera;
  final VoidCallback? onToggleSpeaker;
  final VoidCallback? onSwitchCamera;
  final VoidCallback? onHangup;

  /// Invite-to-call key; rendered before hang-up only when the host supplies it.
  final VoidCallback? onAddMember;

  /// "Switch to video" key: asks the host to turn the audio call into a video
  /// call. Rendered after the speaker in an audio call, only when supplied.
  final VoidCallback? onStartVideo;

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    final phone = callIsPhone(context);
    final keyboard = flareCapabilitiesOf(context).keyboardShortcut;
    final mac = flareTargetPlatform == TargetPlatform.macOS;
    String hint(String label, String keys) =>
        keyboard ? '$label ($keys)' : label;
    VoidCallback? live(VoidCallback? onTap) => disabled ? null : onTap;
    VoidCallback? pick(BuildContext anchor, FlareCallDeviceKind kind) =>
        onPickDevices == null ? null : live(() => onPickDevices!(anchor, kind));
    String named(String label, String? device) =>
        device == null ? label : '$label · $device';
    final gap = phone ? FlareSizes.spacingLg : FlareSizes.spacing2xl;
    // A device key is named by its device and is "on" while the device is;
    // the filled look marks the state worth noticing (muted, camera off,
    // speaker on).
    final microphone = Builder(
      builder: (anchor) => _ctrl(
        anchor,
        muted ? 'mic-off' : 'mic',
        strings.microphone,
        live(onToggleMute),
        tooltip: hint(named(strings.microphone, microphoneName), 'M'),
        caption: microphoneName,
        active: muted,
        deviceOn: !muted,
        onMenu: pick(anchor, FlareCallDeviceKind.microphone),
      ),
    );
    final speaker = Builder(
      builder: (anchor) => _ctrl(
        anchor,
        speakerPicker || speakerOn ? 'speaker' : 'speaker-off',
        strings.speaker,
        speakerPicker
            ? pick(anchor, FlareCallDeviceKind.speaker)
            : live(onToggleSpeaker),
        tooltip: named(strings.speaker, speakerName),
        caption: speakerName,
        active: !speakerPicker && speakerOn,
        deviceOn: speakerPicker ? null : speakerOn,
        onMenu: pick(anchor, FlareCallDeviceKind.speaker),
      ),
    );
    // §3.3 order of the row above: camera, flip (phone video only), switch
    // to video, add member.
    final extras = <Widget>[
      if (mode == FlareCallMode.video) ...[
        _ctrl(
          context,
          cameraOn ? 'video' : 'camera-off',
          strings.camera,
          live(onToggleCamera),
          tooltip: hint(strings.camera, 'V'),
          active: !cameraOn,
          deviceOn: cameraOn,
        ),
        if (phone)
          _ctrl(
            context,
            'switch-camera',
            strings.flipCamera,
            live(onSwitchCamera),
          ),
      ],
      if (mode == FlareCallMode.audio && onStartVideo != null)
        _ctrl(context, 'video', strings.callSwitchToVideo, live(onStartVideo)),
      if (showAddMember ?? onAddMember != null)
        _ctrl(context, 'person-add', strings.addMember, live(onAddMember)),
    ];
    final hangup = _hangup(
      context,
      strings.hangUp,
      hint(strings.hangUp, mac ? '⌘⇧H' : 'Ctrl+Shift+H'),
    );
    Widget bar = LayoutBuilder(
      builder: (context, constraints) {
        // A third of the bar, at most three discs wide: a device name gets
        // the room of its column, and a wide window keeps the three together.
        const widest = FlareSizes.componentCallControlSize * 3;
        final third = constraints.maxWidth / 3;
        final column = third.isFinite ? math.min(third, widest) : widest;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (extras.isNotEmpty) ...[
              // Each key one gap wider than its disc, so discs stand a gap
              // apart; a screen too narrow shrinks the slack, never the discs.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final key in extras)
                    Flexible(
                      child: SizedBox(
                        width: FlareSizes.componentCallControlSize + gap,
                        child: key,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: FlareSizes.spacingLg),
            ],
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final key in [microphone, hangup, speaker])
                  SizedBox(width: column, child: key),
              ],
            ),
          ],
        );
      },
    );
    if (keyboard) {
      // Single keys only while focus is in the call; hang-up needs three keys
      // so it is never pressed by accident.
      bar = CallbackShortcuts(
        bindings: {
          if (live(onToggleMute) != null)
            const SingleActivator(LogicalKeyboardKey.keyM): onToggleMute!,
          if (mode == FlareCallMode.video && live(onToggleCamera) != null)
            const SingleActivator(LogicalKeyboardKey.keyV): onToggleCamera!,
          if (onHangup != null) ...{
            const SingleActivator(
              LogicalKeyboardKey.keyH,
              control: true,
              shift: true,
            ): onHangup!,
            const SingleActivator(
              LogicalKeyboardKey.keyH,
              meta: true,
              shift: true,
            ): onHangup!,
          },
        },
        child: Focus(autofocus: true, child: bar),
      );
    }
    return bar;
  }

  /// A call key. A device key (microphone, camera, speaker) passes [deviceOn],
  /// announced as its toggled state; [active] fills the key. [onMenu] opens
  /// the key's device list on a long press or a right click; [caption] (the
  /// device in use) replaces the name under the disc.
  Widget _ctrl(
    BuildContext context,
    String icon,
    String label,
    VoidCallback? onTap, {
    String? tooltip,
    String? caption,
    bool active = false,
    bool? deviceOn,
    VoidCallback? onMenu,
  }) {
    final colors = FlareColors.of(context);
    const size = FlareSizes.componentCallControlSize;
    Widget key = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _key(
          label: label,
          tooltip: tooltip ?? label,
          icon: icon,
          onTap: onTap,
          onMenu: onMenu,
          menuLabel: FlareStrings.of(context).callDevicePickerPlaceholder,
          size: size,
          toggled: deviceOn,
          background: active ? colors.callControlActive : colors.callControl,
          pressed: active ? colors.callControlActive : colors.callControlHover,
          foreground: active ? colors.callOnControlActive : colors.callOnStage,
        ),
        const SizedBox(height: FlareSizes.spacingXs),
        _label(colors, caption ?? label),
      ],
    );
    if (onMenu != null) {
      // The whole key, disc and caption, takes the long press and the right
      // click; its tooltip shows on hover only, so a long press is the list's.
      key = Tooltip(
        message: tooltip ?? label,
        triggerMode: TooltipTriggerMode.manual,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: onMenu,
          onSecondaryTap: onMenu,
          child: key,
        ),
      );
    }
    return Opacity(
      opacity: onTap == null && onMenu == null ? FlareOpacity.disabled : 1,
      child: key,
    );
  }

  /// A key's caption under its disc, up to two lines ("Switch to video" in a
  /// phone's key-wide slot); the key itself carries the name.
  Widget _label(FlareColors colors, String label) => ExcludeSemantics(
    child: Text(
      label,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: colors.callOnStageSecondary,
        fontSize: FlareSizes.fontSizeSm,
      ),
    ),
  );

  Widget _hangup(BuildContext context, String label, String tooltip) {
    final colors = FlareColors.of(context);
    // Centred across, its own height down: it tops-aligns with the keys
    // beside it instead of filling the bar's height.
    return Center(
      heightFactor: 1,
      child: Opacity(
        opacity: onHangup == null ? FlareOpacity.disabled : 1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _key(
              label: label,
              tooltip: tooltip,
              icon: 'end-call',
              onTap: onHangup,
              size: FlareSizes.componentCallControlSize,
              background: colors.callHangup,
              pressed: colors.callHangupPressed,
              foreground: colors.callOnStage,
            ),
            const SizedBox(height: FlareSizes.spacingXs),
            _label(colors, label),
          ],
        ),
      ),
    );
  }

  /// A round key: hover / press darken it, keyboard focus rings it. [onMenu]
  /// is a screen reader action named [menuLabel]; the key's own tooltip then
  /// moves to the hover tooltip around the whole key ([_ctrl]).
  Widget _key({
    required String label,
    required String tooltip,
    required String icon,
    required VoidCallback? onTap,
    required double size,
    required Color background,
    required Color pressed,
    required Color foreground,
    bool? toggled,
    VoidCallback? onMenu,
    String? menuLabel,
  }) {
    final key = CallFocusRing(
      diameter: size,
      child: IconButton(
        onPressed: onTap,
        tooltip: onMenu == null ? tooltip : null,
        style: ButtonStyle(
          fixedSize: WidgetStatePropertyAll(Size.square(size)),
          minimumSize: WidgetStatePropertyAll(Size.square(size)),
          shape: const WidgetStatePropertyAll(CircleBorder()),
          iconSize: const WidgetStatePropertyAll(FlareSizes.iconSizeLg),
          foregroundColor: WidgetStatePropertyAll(foreground),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.pressed) ||
                    states.contains(WidgetState.hovered)
                ? pressed
                : background,
          ),
        ),
        icon: Icon(flareIconGlyph(icon)),
      ),
    );
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      toggled: toggled,
      onTap: onTap,
      onLongPress: onMenu,
      customSemanticsActions: onMenu == null || menuLabel == null
          ? null
          : {CustomSemanticsAction(label: menuLabel): onMenu},
      child: ExcludeSemantics(child: key),
    );
  }
}
