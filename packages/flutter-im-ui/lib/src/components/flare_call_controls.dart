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
/// Order: microphone, speaker (or devices), camera and flip (flip on phone
/// video only) or "switch to video" (audio), add member, hang up; every key,
/// hang-up included, has its 12 caption under it. Keys stand spacingLg apart
/// on phones and spacing2xl on PC. Phones fit one row and never wrap; with
/// more than four keys before hang-up, hang-up gets its own centred row. On
/// desktop,
/// M toggles the microphone, V the camera and Ctrl/⌘+Shift+H hangs up; the
/// tooltips say so.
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
    // §3.3 order: microphone, speaker or devices, camera, flip (phone video
    // only), switch to video, add member, hang up.
    final toggles = <Widget>[
      // A device key is named by its device and is "on" while the device
      // is; the filled look marks the state worth noticing (muted, camera
      // off, speaker on).
      Builder(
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
      ),
      Builder(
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
      ),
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
    final ownRow = phone && toggles.length > 4;
    final hangup = _hangup(
      context,
      strings.hangUp,
      hint(strings.hangUp, mac ? '⌘⇧H' : 'Ctrl+Shift+H'),
      ownRow
          ? FlareSizes.componentCallHangupSize
          : FlareSizes.componentCallControlSize,
    );
    Widget bar;
    if (phone) {
      // Phones never wrap: up to four keys and hang-up in one centred row,
      // more keys in one row over a centred hang-up. Each column is one gap
      // wider than its disc, so discs stand spacingLg apart; a screen too
      // narrow for that shrinks the slack, never the discs.
      Widget row(List<Widget> keys) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final key in keys)
            Flexible(
              child: SizedBox(
                width: FlareSizes.componentCallControlSize + gap,
                child: key,
              ),
            ),
        ],
      );
      bar = ownRow
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row(toggles),
                const SizedBox(height: FlareSizes.spacingLg),
                hangup,
              ],
            )
          : row([...toggles, hangup]);
    } else {
      // Each key sits in a column one gap wider than its disc, so discs
      // stand a gap apart and a device name under a key has that room too;
      // hang-up stands one more gap apart.
      Widget slot(Widget key) => SizedBox(
        width: FlareSizes.componentCallControlSize + gap,
        child: key,
      );
      bar = Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.start,
        runSpacing: FlareSizes.spacingLg,
        children: [
          for (final key in toggles) slot(key),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: FlareSizes.spacing2xl,
            ),
            child: slot(hangup),
          ),
        ],
      );
    }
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

  /// A key's caption under its disc, one line; the key itself carries the
  /// name.
  Widget _label(FlareColors colors, String label) => ExcludeSemantics(
    child: Text(
      label,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: colors.callOnStageSecondary,
        fontSize: FlareSizes.fontSizeSm,
      ),
    ),
  );

  Widget _hangup(
    BuildContext context,
    String label,
    String tooltip,
    double size,
  ) {
    final colors = FlareColors.of(context);
    // Centred across, its own height down: in the phone row it tops-aligns
    // with the other keys instead of filling the bar's height.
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
              size: size,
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
