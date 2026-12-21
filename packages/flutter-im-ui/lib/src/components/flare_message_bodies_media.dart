part of 'flare_message_bodies.dart';

/// image — a rounded thumbnail; emits `onTap`.
///
/// Three states, the Vue `FlareImageMessage` rule: while the picture loads —
/// or while the message has no address for it yet — its placeholder
/// ([placeholderDataUrl]) stretched over the frame, else the tertiary
/// placeholder with the image glyph (never "unsupported message"); a new
/// [src] keeps the last picture drawn until its own first frame arrives; once
/// it fails the failure placeholder ([failedKey], named `imageLoadFailed`),
/// and a tap there loads it again instead of opening it; then the picture,
/// whose tap is [onTap].
class FlareImageMessage extends StatefulWidget {
  const FlareImageMessage({
    super.key,
    this.src,
    this.width = 132,
    this.height = 92,
    this.alt,
    this.animated = false,
    this.mimeType,
    this.onTap,
    this.allowLocalFile = false,
    this.placeholderDataUrl,
    this.alignment = Alignment.center,
    this.tallCropped = false,
  });

  final String? src;
  final double width;
  final double height;
  final String? alt;

  /// The picture's placeholder (`FlareImageContent.placeholderDataUrl`),
  /// drawn until a picture has loaded.
  final String? placeholderDataUrl;

  /// Alignment when cropping (`Alignment.topCenter` for ultra-tall stitched images).
  final AlignmentGeometry alignment;

  /// True when the picture exceeded the timeline height cap and was top-cropped.
  final bool tallCropped;

  /// Show a motion badge even when [src] is a static thumbnail.
  final bool animated;
  final String? mimeType;
  final VoidCallback? onTap;

  /// [src] may be a file on this device: only for the sender's own picture
  /// while it uploads (see `flareMediaImageProvider`).
  final bool allowLocalFile;

  /// The failure placeholder (tap to retry).
  static const Key failedKey = ValueKey('flare-image-message-failed');
  static const Key longImageFadeKey = ValueKey('flare-image-message-long-fade');
  static const Key longImageBadgeKey = ValueKey('flare-image-message-long-badge');

  @override
  State<FlareImageMessage> createState() => _FlareImageMessageState();
}

class _FlareImageMessageState extends State<FlareImageMessage> {
  /// Bumped by a retry: a new image element asks for the picture again.
  int _attempt = 0;
  bool _failed = false;

  @override
  void didUpdateWidget(FlareImageMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.src != widget.src) _failed = false;
  }

  void _retry(ImageProvider provider) {
    _evict(provider);
    setState(() {
      _failed = false;
      _attempt += 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final source = flareMediaImageProvider(
      widget.src,
      allowLocalFile: widget.allowLocalFile,
    );
    // shortcut: decoded by the frame's width, so a picture far wider than its
    // frame (a panorama at the 48 floor) is drawn soft; decode by the cover
    // scale if that shows up.
    final provider = source == null
        ? null
        : ResizeImage(source, width: flareDecodeWidth(context, widget.width));
    final loading = flareImagePlaceholder(
      widget.placeholderDataUrl,
      ColoredBox(
        color: c.bgTertiary,
        child: Icon(Icons.image_outlined, color: c.textTertiary, size: 26),
      ),
    );
    Widget failed(ImageProvider provider) => Semantics(
      container: true,
      button: true,
      label: strings.imageLoadFailed,
      hint: strings.imageReload,
      child: GestureDetector(
        key: FlareImageMessage.failedKey,
        behavior: HitTestBehavior.opaque,
        onTap: () => _retry(provider),
        child: ColoredBox(
          color: c.bgTertiary,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.image_outlined, color: c.textTertiary, size: 22),
              const SizedBox(height: FlareSizes.spacingXs),
              Text(
                strings.imageLoadFailed,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: FlareSizes.fontSizeXs,
                ),
              ),
              const SizedBox(height: FlareSizes.spacingXs),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: FlareSizes.spacingXs,
                children: [
                  FlareIcon(
                    'rotate',
                    color: c.primaryText,
                    size: FlareSizes.iconSizeSm,
                  ),
                  Text(
                    strings.imageReload,
                    style: TextStyle(
                      color: c.primaryText,
                      fontSize: FlareSizes.fontSizeSm,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    final badge = widget.mimeType?.toLowerCase() == 'image/gif'
        ? 'GIF'
        : strings.imageAnimated;
    Widget decorateLoaded(Widget child) => !widget.tallCropped || _failed
        ? child
        : flareLongImageOverlay(
            child: child,
            colors: c,
            strings: strings,
            showBadge: !widget.animated,
            fadeKey: FlareImageMessage.longImageFadeKey,
            badgeKey: FlareImageMessage.longImageBadgeKey,
          );
    final Widget picture;
    if (provider == null) {
      picture = loading;
    } else if (_failed) {
      picture = failed(provider);
    } else {
      picture = Image(
        key: ValueKey(_attempt),
        image: provider,
        fit: BoxFit.cover,
        alignment: widget.tallCropped ? Alignment.topCenter : widget.alignment,
        gaplessPlayback: true,
        frameBuilder: flareKeepFrame(
          loading,
          loadedOverlay: widget.tallCropped ? decorateLoaded : null,
        ),
        errorBuilder: (_, _, _) {
          // Remember the failure so a tap retries rather than opens.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_failed) setState(() => _failed = true);
          });
          return failed(provider);
        },
      );
    }
    final semanticsParts = <String>[
      if (widget.alt?.isNotEmpty == true) widget.alt!,
      if (widget.animated) badge,
      if (widget.tallCropped) strings.imageLong,
    ];
    return _tap(
      provider == null || _failed ? null : widget.onTap,
      Semantics(
        image: true,
        button: provider != null && !_failed && widget.onTap != null,
        label: semanticsParts.isEmpty ? null : semanticsParts.join('\n'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
          child: SizedBox(
            width: _failed ? math.min(widget.width, FlareSizes.componentFailedImageWidth) : widget.width,
            height: _failed ? math.min(widget.height, FlareSizes.componentFailedImageHeight) : widget.height,
            child: widget.animated && !_failed
                ? Stack(fit: StackFit.expand, children: [picture, FlareAnimatedImageBadge(label: badge)])
                : picture,
          ),
        ),
      ),
    );
  }
}

/// Drops [provider] from the image cache so the next load asks again.
void _evict(ImageProvider provider) {
  provider.evict().ignore();
}

/// video — a thumbnail with a play disc and duration badge; emits `onPlay`.
///
/// The poster fills [width] × [height] (16:9 at the image width by default);
/// without one the frame is the tertiary surface. The play affordance is a
/// round translucent dark disc with a white play glyph, centred. The badge
/// shows [duration] only when there is one: a video whose length is unknown
/// says nothing rather than `00:00`.
class FlareVideoMessage extends StatelessWidget {
  const FlareVideoMessage({
    super.key,
    this.duration,
    this.poster,
    this.localVideoPath,
    this.alt,
    this.onPlay,
    this.width = 240,
    this.height = 135,
  });

  /// The length as shown (`01:05`); null or empty draws no badge.
  final String? duration;
  final String? poster;
  final String? localVideoPath;
  final String? alt;
  final VoidCallback? onPlay;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    final length = duration;
    final local = flarePlayableMediaUri(null, localPath: localVideoPath);
    final background = ColoredBox(color: c.bgTertiary);
    final remotePoster = _netImage(poster, placeholder: background);
    return _tap(
      onPlay,
      Semantics(
        label: alt,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (local == null)
                  remotePoster
                else
                  _LocalVideoFrame(
                    key: ValueKey(local),
                    source: local,
                    placeholder: background,
                    fallback: remotePoster,
                  ),
                Center(
                  child: Container(
                    width: FlareSizes.touchTargetMin,
                    height: FlareSizes.touchTargetMin,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0x73000000),
                      shape: BoxShape.circle,
                    ),
                    child: const FlareIcon(
                      'play',
                      color: Colors.white,
                      size: FlareSizes.iconSizeLg,
                    ),
                  ),
                ),
                if (length != null && length.isNotEmpty)
                  PositionedDirectional(
                    end: FlareSizes.spacing2xs,
                    bottom: FlareSizes.spacing2xs,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x73000000),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        length,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: FlareSizes.fontSize2xs,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Uses the player's first frame without starting playback or requesting a poster.
class _LocalVideoFrame extends StatefulWidget {
  const _LocalVideoFrame({
    super.key,
    required this.source,
    required this.placeholder,
    required this.fallback,
  });

  final Uri source;
  final Widget placeholder;
  final Widget fallback;

  @override
  State<_LocalVideoFrame> createState() => _LocalVideoFrameState();
}

class _LocalVideoFrameState extends State<_LocalVideoFrame> {
  VideoPlayerController? _controller;
  late final Future<void> _ready = Future<void>.sync(() {
    final controller = flareMediaPlayerFactory(widget.source);
    _controller = controller;
    return controller.initialize();
  });

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (_, snapshot) {
      if (snapshot.hasError) return widget.fallback;
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) {
        return widget.placeholder;
      }
      return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox.fromSize(
          size: controller.value.size,
          child: VideoPlayer(controller),
        ),
      );
    },
  );
}

/// audio / voice — waveform + duration; emits `onPlay`.
///
/// The body is one control named by what a tap does: 播放, 暂停 while
/// [playing], 重试 when [failed]. While playing it shows [elapsedSeconds] of
/// [seconds]; [loading] shows progress in place of the play glyph, and
/// [failed] says the message could not be played.
class FlareVoiceMessage extends StatelessWidget {
  const FlareVoiceMessage({
    super.key,
    this.seconds = 1,
    this.elapsedSeconds = 0,
    this.playing = false,
    this.loading = false,
    this.failed = false,
    this.onPlay,
  });

  final int seconds;

  /// Seconds played so far; shown next to [seconds] while [playing].
  final int elapsedSeconds;
  final bool playing;
  final bool loading;
  final bool failed;
  final VoidCallback? onPlay;

  static String _clock(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    return '${safe ~/ 60}:${(safe % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final accent = playing ? c.primary : c.textSecondary;
    final time = failed
        ? strings.voicePlaybackFailed
        : playing && elapsedSeconds > 0 && seconds > 0
        ? '${_clock(elapsedSeconds)} / ${_clock(seconds)}'
        : '$seconds"';
    final Widget glyph = loading
        ? SizedBox.square(
            dimension: 17,
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          )
        : FlareIcon.themed(
            failed
                ? 'refresh'
                : playing
                ? 'speaker'
                : 'play',
            size: 17,
            color: accent,
          );
    return Semantics(
      container: true,
      button: true,
      enabled: onPlay != null,
      label: failed
          ? strings.retry
          : playing
          ? strings.pause
          : strings.play,
      value: time,
      onTap: onPlay,
      excludeSemantics: true,
      child: _tap(
        onPlay,
        Container(
          padding: EdgeInsets.zero,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph,
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var n = 1; n <= 9; n++) ...[
                    Container(
                      width: 2,
                      height: 4 + ((n * 5) % 13).toDouble(),
                      decoration: BoxDecoration(
                        color: c.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    if (n < 9) const SizedBox(width: 2),
                  ],
                ],
              ),
              const SizedBox(width: 8),
              // Wraps rather than overflows a narrow bubble at large text.
              Flexible(
                child: Text(
                  time,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textTertiary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// file — type badge / name / size / ext; emits `onOpen` (card), `onDownload`
/// and `onReveal`. The leading badge is the prototype's 35 × 44 tinted tile
/// with the extension (red for a PDF, the file tone otherwise); [icon]
/// replaces it.
///
/// The key on the right follows [downloadState]: a download key while the file
/// is not on this device ([onDownload]), progress while it downloads (not a
/// control), and once it is saved a folder key that shows it in its folder
/// ([onReveal]). A key with nothing to call is not drawn — a saved file without
/// [onReveal] has no key rather than a spent one. The line under the name keeps
/// the size and type. A failed download, or a saved file since moved, says so
/// in that line instead ("下载失败 · 重试", "文件已移走 · 重新保存"), and the
/// key saves it again.
class FlareFileMessage extends StatelessWidget {
  const FlareFileMessage({
    super.key,
    required this.name,
    this.size = '',
    this.ext,
    this.icon,
    this.downloadState,
    this.onOpen,
    this.onDownload,
    this.onReveal,
  });

  final String name;
  final String size;
  final String? ext;
  final Widget? icon;

  /// Where the file's download stands on this device; null is not downloaded.
  final FlareMediaDownloadState? downloadState;
  final VoidCallback? onOpen;
  final VoidCallback? onDownload;

  /// Shows the saved file in its folder (the key once [downloadState] is done).
  final VoidCallback? onReveal;

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final status = downloadState?.status ?? FlareMediaDownloadStatus.idle;
    final pct = (downloadState?.progressPct ?? 0).clamp(0, 100);
    final downloading = status == FlareMediaDownloadStatus.downloading;
    final saved = status == FlareMediaDownloadStatus.done;
    final progress = pct > 0
        ? '${strings.downloading} $pct%'
        : strings.downloading;
    final issue = flareMediaIssue(downloadState, strings);
    final storage = issue == null
        ? (saved ? strings.mediaSavedToDevice : '')
        : '${issue.problem} · ${issue.action}';
    final sub = [
      if (size.isNotEmpty) size,
      if (ext != null && ext!.isNotEmpty) ext!,
    ].join(' · ');
    final key = _key(
      c,
      strings,
      downloading: downloading,
      saved: saved,
      pct: pct,
      progress: progress,
      still: flareReduceMotion(context),
      downloadLabel: issue?.action ?? strings.download,
    );
    return _tap(
      onOpen,
      Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: EdgeInsets.zero,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon ?? _badge(c),
            const SizedBox(width: FlareSizes.spacing2sm),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FlareSizes.fontSizeXl,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  if (storage.isNotEmpty)
                    Text(
                      storage,
                      style: TextStyle(
                        fontSize: FlareSizes.fontSizeSm,
                        color: c.messageMetaForeground,
                      ),
                    ),
                  if (sub.isNotEmpty || downloading && pct == 0)
                    DefaultTextStyle.merge(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FlareSizes.fontSizeSm,
                        color: c.messageMetaForeground,
                      ),
                      child: downloading && pct == 0
                          ? Stack(
                              alignment: AlignmentDirectional.centerStart,
                              children: [
                                Visibility.maintain(
                                  visible: false,
                                  child: Text(sub),
                                ),
                                Text(progress),
                              ],
                            )
                          : Text(sub),
                    ),
                ],
              ),
            ),
            if (key != null) ...[
              const SizedBox(width: FlareSizes.spacingXs),
              FlareContentTransition(
                changeKey: (status, downloadState?.onCancel != null),
                motion: FlareContentMotion.peer,
                child: key,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The type badge: the extension on a tinted 35 × 44 page with a folded
  /// corner and two text lines over it (prototype `.vf-file`, M3).
  Widget _badge(FlareColors c) {
    final label = (ext ?? '').toUpperCase();
    final (fg, bg) = switch (label) {
      'PDF' => (c.tileRedForeground, c.tileRedBackground),
      'XLS' ||
      'XLSX' ||
      'CSV' => (c.tileGreenForeground, c.tileGreenBackground),
      _ => (c.tileAmberForeground, c.tileAmberBackground),
    };
    return Container(
      width: 35,
      height: 44,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
      ),
      child: label.isEmpty
          ? FlareIcon('file', size: FlareSizes.iconSizeMd, color: fg)
          : Stack(
              children: [
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: fg.withValues(alpha: 0.22),
                      borderRadius: const BorderRadiusDirectional.only(
                        bottomStart: Radius.circular(FlareSizes.radiusXs),
                      ),
                    ),
                  ),
                ),
                for (final top in const [15.0, 19.0])
                  Positioned(
                    top: top,
                    left: 9,
                    right: 9,
                    height: 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: fg.withValues(alpha: 0.38),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: FlareSizes.spacingSm,
                    ),
                    child: Text(
                      label.length > 4 ? label.substring(0, 4) : label,
                      maxLines: 1,
                      style: TextStyle(
                        color: fg,
                        fontSize: FlareSizes.fontSizeXs,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  /// The key on the right — progress, the folder or the download — or null
  /// when there is nothing to call. No tooltip: a long press on a message
  /// belongs to its bubble.
  Widget? _key(
    FlareColors c,
    FlareStrings strings, {
    required bool downloading,
    required bool saved,
    required int pct,
    required String progress,
    required bool still,
    required String downloadLabel,
  }) {
    if (downloadState?.isUnavailable == true) return null;
    if (downloading) {
      final cancel = downloadState?.onCancel;
      if (cancel != null) {
        return FlareIconControl(
          label: strings.mediaCancelSave,
          onTap: cancel,
          tooltip: false,
          minWidth: FlareSizes.touchTargetMin,
          minHeight: FlareSizes.touchTargetMin,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (pct > 0 || !still)
                SizedBox.square(
                  dimension: FlareSizes.iconSizeLg,
                  child: CircularProgressIndicator(
                    value: pct > 0 ? pct / 100 : null,
                    strokeWidth: 2,
                    color: c.primary,
                  ),
                ),
              FlareIcon('close', size: FlareSizes.iconSizeSm, color: c.primary),
            ],
          ),
        );
      }
      if (onDownload == null && onReveal == null) return null;
      // Not a control, but it keeps its place: a tap on the progress does not
      // fall through to the card and open the file.
      return GestureDetector(
        onTap: () {},
        excludeFromSemantics: true,
        child: FlareIconControl(
          label: progress,
          onTap: null,
          tooltip: false,
          child: SizedBox.square(
            dimension: FlareSizes.iconSizeMd,
            child: pct == 0 && still
                ? FlareIcon('clock', color: c.primary)
                : CircularProgressIndicator(
                    value: pct > 0 ? pct / 100 : null,
                    strokeWidth: 2,
                    color: c.primary,
                  ),
          ),
        ),
      );
    }
    final (icon, label, onTap) = saved
        ? ('folder', strings.showInFolder, onReveal)
        : (
            downloadState?.status == FlareMediaDownloadStatus.moved ||
                    downloadState?.status == FlareMediaDownloadStatus.failed
                ? 'refresh'
                : 'download',
            downloadLabel,
            onDownload,
          );
    if (onTap == null) return null;
    // The prototype's round 44 save key: an accent glyph on the soft fill.
    return FlareIconControl(
      label: label,
      onTap: onTap,
      tooltip: false,
      minWidth: FlareSizes.touchTargetMin,
      minHeight: FlareSizes.touchTargetMin,
      child: Container(
        width: FlareSizes.touchTargetMin,
        height: FlareSizes.touchTargetMin,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.bgTertiary, shape: BoxShape.circle),
        child: FlareIcon(icon, size: FlareSizes.iconSizeMd, color: c.primary),
      ),
    );
  }
}
