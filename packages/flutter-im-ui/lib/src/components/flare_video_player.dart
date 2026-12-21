import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/directory_data.dart';
import '../models/message_content.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_content_transition.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'flare_overlay.dart' show flareReduceMotion;
import 'flare_route_scope.dart';
import 'icon_control.dart';
import 'media_dialog.dart';
import 'media_issue.dart' show flareMediaIssueLabel;
import 'media_source.dart';

/// Full-screen video player — poster, title, close, and playback.
/// Spec: Media/VideoPlayerModal (`FlareVideoPlayer`).
///
/// With neither [playerBuilder] nor [onPlay], the kit plays [videoSrc] itself
/// (http or https) as soon as it is shown: a tap on the picture or the named
/// play / pause key toggles playback, and an address that cannot be played
/// shows 重试 and 关闭 instead of a blank screen. A host that decodes the
/// video passes [playerBuilder]; one that starts playback itself passes
/// [onPlay] and gets the poster with a play key.
class FlareVideoPlayer extends StatefulWidget {
  const FlareVideoPlayer({
    super.key,
    required this.show,
    required this.videoSrc,
    this.localPath,
    this.poster,
    this.title,
    this.playerBuilder,
    this.onPlay,
    this.onClose,
    this.onDownload,
    this.onCancel,
    this.onReveal,
    this.downloading = false,
    this.progressPct = 0,
    this.saved = false,
    this.downloadIssue,
  });

  final bool show;
  final String videoSrc;

  /// Trusted host/SDK cache file; never taken from a message URL.
  final String? localPath;
  final String? poster;
  final String? title;

  /// Host-supplied player for [videoSrc], in place of the kit's.
  final Widget Function(BuildContext context, String videoSrc)? playerBuilder;

  /// Host-owned play key: the poster and a play control call it instead of
  /// the kit playing the video.
  final VoidCallback? onPlay;
  final VoidCallback? onClose;

  /// The download key at the top right, as in the image preview; hidden
  /// without it. While [downloading] it shows [progressPct] instead, and once
  /// the video is [saved] it is a folder key that calls [onReveal] (hidden
  /// without it).
  final VoidCallback? onDownload;
  final VoidCallback? onCancel;

  /// Shows the saved video in its folder (the key while [saved]).
  final VoidCallback? onReveal;
  final bool downloading;
  final int progressPct;

  /// The video is saved on this device: the key shows it in its folder.
  final bool saved;

  /// Why the last save did not stick (a failed download, a moved file),
  /// already worded: the download key is named after it and saves again.
  final String? downloadIssue;

  /// Presents the player as a full-screen dialog route. With [downloadState]
  /// the key follows the video's download while the player is open, without
  /// interrupting playback.
  static Future<void> present(
    BuildContext context, {
    FlareRouteScope? scope,
    required String videoSrc,
    String? localPath,
    String? poster,
    String? title,
    Widget Function(BuildContext, String)? playerBuilder,
    VoidCallback? onDownload,
    VoidCallback? onReveal,
    ValueListenable<FlareMediaDownloadState?>? downloadState,
  }) {
    Widget player(BuildContext ctx, FlareMediaDownloadState? state) =>
        FlareVideoPlayer(
          show: true,
          videoSrc: videoSrc,
          localPath: localPath,
          poster: poster,
          title: title,
          playerBuilder: playerBuilder,
          onClose: () => Navigator.of(ctx).maybePop(),
          onDownload: state?.isUnavailable == true ? null : onDownload,
          onCancel: state?.onCancel,
          onReveal: state?.isUnavailable == true ? null : onReveal,
          downloading: state?.isDownloading ?? false,
          progressPct: state?.progressPct ?? 0,
          saved: state?.isSaved ?? false,
          downloadIssue: flareMediaIssueLabel(state, FlareStrings.of(ctx)),
        );
    return showMediaDialog(
      context,
      (ctx) => downloadState == null
          ? player(ctx, null)
          : ValueListenableBuilder<FlareMediaDownloadState?>(
              valueListenable: downloadState,
              builder: (ctx, state, _) => player(ctx, state),
            ),
      scope: scope,
    );
  }

  @override
  State<FlareVideoPlayer> createState() => _FlareVideoPlayerState();
}

class _FlareVideoPlayerState extends State<FlareVideoPlayer> {
  VideoPlayerController? _player;
  (bool, bool, Size)? _frame;
  bool _failed = false;
  bool _closing = false;
  int _generation = 0;

  bool get _kitPlays =>
      widget.show &&
      !_closing &&
      widget.playerBuilder == null &&
      widget.onPlay == null;

  @override
  void initState() {
    super.initState();
    if (_kitPlays) unawaited(_start());
  }

  @override
  void didUpdateWidget(FlareVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasPlaying =
        oldWidget.show &&
        oldWidget.playerBuilder == null &&
        oldWidget.onPlay == null;
    if (!_kitPlays) {
      if (wasPlaying) _stop();
    } else if (!wasPlaying ||
        oldWidget.videoSrc != widget.videoSrc ||
        oldWidget.localPath != widget.localPath) {
      unawaited(_start());
    }
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _stop() {
    _generation++;
    final player = _player;
    _player = null;
    _frame = null;
    if (player == null) return;
    player.removeListener(_onValue);
    unawaited(player.dispose());
  }

  /// Loads [FlareVideoPlayer.videoSrc] and plays it. Callers that are not
  /// already rebuilding (retry) call setState themselves.
  Future<void> _start() async {
    _stop();
    final generation = _generation;
    final source = flarePlayableMediaUri(
      widget.videoSrc,
      localPath: widget.localPath,
    );
    _failed = source == null;
    if (source == null) return;
    final player = flareMediaPlayerFactory(source);
    _player = player;
    player.addListener(_onValue);
    try {
      await player.initialize();
      if (!mounted || generation != _generation) return;
      if (player.value.hasError) return _fail(player);
      await player.play();
    } catch (_) {
      _fail(player);
    }
  }

  void _fail(VideoPlayerController player) {
    if (!mounted || _player != player) return;
    _stop();
    setState(() => _failed = true);
  }

  void _retry() {
    unawaited(_start());
    setState(() {});
  }

  void _onValue() {
    final player = _player;
    if (player == null || !mounted) return;
    final value = player.value;
    if (value.hasError) {
      // A notifying controller cannot be disposed inside its own listener.
      scheduleMicrotask(() => _fail(player));
      return;
    }
    // The scrubber and the clock subscribe directly to playback progress.
    final frame = (value.isInitialized, value.isPlaying, value.size);
    if (_frame != frame) setState(() => _frame = frame);
  }

  Future<void> _togglePlay() async {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    try {
      if (player.value.isPlaying) {
        await player.pause();
      } else {
        // At the end, play starts over.
        await player.play();
      }
    } catch (_) {
      _fail(player);
    }
  }

  /// The key at the top right: progress while downloading, the folder once
  /// saved, else the download — or nothing when there is nothing to call.
  Widget? _mediaKey(FlareStrings strings) {
    final download = widget.onDownload;
    final reveal = widget.onReveal;
    if (widget.downloading) {
      if (widget.onCancel != null) {
        return FlareIconButton(
          icon: 'close',
          semanticLabel: strings.mediaCancelSave,
          onPressed: widget.onCancel,
          tintColor: Colors.white,
          backgroundColor: Colors.white24,
          customSize: FlareSizes.touchTarget,
        );
      }
      if (download == null && reveal == null) return null;
      final pct = widget.progressPct.clamp(0, 100);
      return Semantics(
        label: pct > 0 ? '${strings.downloading} $pct%' : strings.downloading,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: FlareSizes.touchTarget,
          child: Center(
            child: pct == 0 && flareReduceMotion(context)
                ? const FlareIcon('clock', color: Colors.white)
                : CircularProgressIndicator(
                    value: pct > 0 ? pct / 100 : null,
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
          ),
        ),
      );
    }
    final (icon, label, onTap) = widget.saved
        ? ('folder', strings.showInFolder, reveal)
        : ('download', widget.downloadIssue ?? strings.download, download);
    if (onTap == null) return null;
    return FlareIconButton(
      icon: icon,
      semanticLabel: label,
      onPressed: onTap,
      tintColor: Colors.white,
      backgroundColor: Colors.white24,
      customSize: FlareSizes.touchTarget,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.show) return const SizedBox.shrink();
    if (_closing) return const ColoredBox(color: Colors.black);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || !mounted) return;
        // Disposal at route teardown would leave audio live through the fade.
        _stop();
        setState(() => _closing = true);
      },
      child: _surface(),
    );
  }

  Widget _surface() {
    final strings = FlareStrings.of(context);
    final top = MediaQuery.of(context).padding.top;
    final mediaKey = _mediaKey(strings);
    return Material(
      color: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: Center(
              child: widget.playerBuilder != null
                  ? widget.playerBuilder!(context, widget.videoSrc)
                  : widget.onPlay != null
                  ? _posterWithPlay(strings.play, widget.onPlay)
                  : _kitPlayer(strings),
            ),
          ),
          Positioned(
            top: top + FlareSizes.spacingSm,
            left: FlareSizes.spacingSm,
            child: FlareHeaderIconScope(
              child: FlareIconButton(
                icon: 'close',
                semanticLabel: strings.close,
                onPressed: widget.onClose,
                tintColor: Colors.white,
                backgroundColor: Colors.white24,
                customSize: FlareSizes.touchTarget,
              ),
            ),
          ),
          if (mediaKey != null)
            Positioned(
              top: top + FlareSizes.spacingSm,
              right: FlareSizes.spacingSm,
              child: FlareHeaderIconScope(child: mediaKey),
            ),
          if (widget.title != null && widget.title!.isNotEmpty)
            Positioned(
              top: top + FlareSizes.spacingMd,
              left: 56,
              right: mediaKey != null ? 56 : FlareSizes.spacingMd,
              child: Text(
                widget.title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: FlareSizes.fontSize2xl,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kitPlayer(FlareStrings strings) {
    final player = _player;
    if (_failed) return _failure(strings);
    final value = player?.value;
    if (player == null || value == null || !value.isInitialized) {
      return Stack(
        alignment: Alignment.center,
        children: [
          _poster(),
          if (flareReduceMotion(context))
            Text(strings.loading, style: const TextStyle(color: Colors.white))
          else
            CircularProgressIndicator(
              color: Colors.white,
              semanticsLabel: strings.loading,
            ),
        ],
      );
    }
    final playing = value.isPlaying;
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => unawaited(_togglePlay()),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AspectRatio(
                    aspectRatio: value.aspectRatio,
                    child: VideoPlayer(player),
                  ),
                  FlareContentTransition(
                    changeKey: playing,
                    motion: FlareContentMotion.peer,
                    child: playing
                        ? const SizedBox.shrink()
                        : const IgnorePointer(
                            child: FlareIcon(
                              'play',
                              color: Colors.white,
                              size:
                                  FlareSizes.iconSizeXl + FlareSizes.spacingMd,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlareSizes.spacingSm,
              0,
              FlareSizes.spacingLg,
              FlareSizes.spacingSm,
            ),
            child: Row(
              children: [
                FlareContentTransition(
                  changeKey: playing,
                  motion: FlareContentMotion.peer,
                  child: FlareIconButton(
                    icon: playing ? 'pause' : 'play',
                    semanticLabel: playing ? strings.pause : strings.play,
                    onPressed: () => unawaited(_togglePlay()),
                    tintColor: Colors.white,
                    customSize: FlareSizes.touchTarget,
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingSm),
                Expanded(
                  child: VideoProgressIndicator(
                    player,
                    key: ObjectKey(player),
                    allowScrubbing: true,
                    colors: const VideoProgressColors(
                      playedColor: Colors.white,
                      bufferedColor: Colors.white38,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingMd),
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: player,
                  builder: (_, progress, _) => Text(
                    '${_clock(progress.position)} / ${_clock(progress.duration)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: FlareSizes.fontSizeSm,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _failure(FlareStrings strings) {
    return Padding(
      padding: const EdgeInsets.all(FlareSizes.spacing2xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FlareIcon(
            'error',
            color: Colors.white70,
            size: FlareSizes.iconSizeXl,
          ),
          const SizedBox(height: FlareSizes.spacingMd),
          Text(
            strings.videoLoadFailed,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: FlareSizes.fontSizeLg,
            ),
          ),
          const SizedBox(height: FlareSizes.spacingLg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: FlareSizes.spacingMd,
            runSpacing: FlareSizes.spacingSm,
            children: [
              FlareButton(
                label: strings.retry,
                size: FlareControlSize.lg,
                onPressed: _retry,
              ),
              FlareButton(
                label: strings.close,
                size: FlareControlSize.lg,
                variant: FlareButtonVariant.secondary,
                onPressed: widget.onClose,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _poster() {
    final poster = widget.poster;
    if (poster == null || flarePlayableMediaUri(poster) == null) {
      return const SizedBox.shrink();
    }
    return Image.network(
      poster,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }

  static String _clock(Duration duration) {
    final seconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  /// The poster is the play control: the whole surface takes the tap.
  Widget _posterWithPlay(String playLabel, VoidCallback? onPlay) {
    return FlareIconControl(
      label: playLabel,
      onTap: onPlay,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.poster != null && widget.poster!.isNotEmpty)
            Image.network(
              widget.poster!,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: Colors.white24,
              shape: BoxShape.circle,
            ),
            child: const FlareIcon('play', color: Colors.white, size: 44),
          ),
        ],
      ),
    );
  }
}
