import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/image_gallery.dart' show flareLocalFileName;
import '../models/image_copy.dart';
import '../models/message_content.dart';
import '../platform/flare_platform.dart'
    show FlarePointerKind, flareCapabilitiesOf;
import 'flare_image_placeholder.dart';
import 'flare_media_image.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'icon_control.dart';
import 'flare_route_scope.dart';
import 'flare_overlay.dart' show flareReduceMotion;
import 'media_dialog.dart';
import 'media_issue.dart' show flareMediaIssueLabel;

part 'flare_image_gallery.dart';
part 'flare_preview_original.dart';

/// Phone preview layout follows coarse non-hover input capabilities, never
/// viewport width alone, so narrow desktop windows keep desktop controls.
bool _isPhonePreview(BuildContext context) {
  final capabilities = flareCapabilitiesOf(context);
  return capabilities.pointer == FlarePointerKind.coarse && !capabilities.hover;
}

/// Full-screen image viewer — zoom/pan, download with progress. Spec:
/// Media/ImagePreviewModal (`FlareImagePreview`). Renders nothing when [show]
/// is false, so it can sit in a `Stack`; or use [present] for a route.
///
/// Pinch zooms between [zoomMin] and [zoomMax]. The zoom key or a double tap
/// toggles between fit and 2× within those limits. A tap or, at normal size, a
/// swipe down closes it, and so does the platform back gesture when it is a
/// route. The key at the top right is a download ([onDownload]) until the
/// picture is [saved], then a folder that shows it in its folder ([onReveal]);
/// while [downloading] it shows [progressPct] instead. A key with nothing to
/// call is not drawn.
///
/// In a gallery ([presentGallery]) the preview shows where it is
/// ([galleryIndex] of [galleryCount]) and pages with [onPrevious] and [onNext]:
/// their keys at the sides, ← and →, or a sideways swipe at normal size. A key
/// with no callback (the first or the last image) is disabled. Esc closes it.
/// The top names who sent the picture and when ([author], [timeLabel]); a
/// gallery puts its thumbnail strip in [footer]. While [downloadIssue] says the
/// last save went wrong, the download key is named after it.
class FlareImagePreview extends StatefulWidget {
  const FlareImagePreview({
    super.key,
    required this.show,
    required this.imageSrc,
    this.loading = false,
    this.alt,
    this.downloading = false,
    this.progressPct = 0,
    this.saved = false,
    this.zoomMin = 1.0,
    this.zoomMax = 8.0,
    this.showZoomButton = true,
    this.onClose,
    this.onDownload,
    this.onReveal,
    this.imageBuilder,
    this.galleryIndex,
    this.galleryCount,
    this.onPrevious,
    this.onNext,
    this.allowLocalFile = false,
    this.author,
    this.timeLabel,
    this.fileName,
    this.thumbnailUrl,
    this.allowLocalThumbnail = false,
    this.placeholderDataUrl,
    this.aspectRatio,
    this.thumbnailOnly = false,
    this.retryImage,
    this.onCancel,
    this.footer,
    this.downloadIssue,
    this.copyTarget,
    this.copySource,
  });

  final bool show;
  final String imageSrc;

  /// [imageSrc] may be a file on this device: the copy the host resolved
  /// through the SDK cache (`FlareImageContent.localPath`).
  final bool allowLocalFile;
  final bool loading;
  final String? alt;
  final bool downloading;
  final int progressPct;

  /// The picture is saved on this device: the key shows it in its folder.
  final bool saved;
  final double zoomMin;
  final double zoomMax;

  /// Protected previews keep only the close button and use gestures to zoom.
  final bool showZoomButton;
  final VoidCallback? onClose;
  final VoidCallback? onDownload;

  /// Shows the saved picture in its folder (the key while [saved]).
  final VoidCallback? onReveal;

  /// Optional host image loader for local files, authenticated media, or a
  /// product cache. The kit continues to own viewer chrome and gestures.
  final Widget Function(BuildContext context, String imageSrc)? imageBuilder;

  /// This image's place in a gallery (0-based) and the gallery's size; the
  /// paging chrome shows only when both are given and there is more than one.
  final int? galleryIndex;
  final int? galleryCount;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// Who sent the picture and when, at the top beside the close key.
  final String? author;
  final String? timeLabel;
  final String? fileName;

  /// Shown at once while [imageSrc] loads, kept until its first frame.
  final String? thumbnailUrl;

  /// [thumbnailUrl] may be a file on this device: the thumbnail's copy the
  /// host resolved through the SDK cache (`FlareImageContent.thumbnailLocalPath`).
  final bool allowLocalThumbnail;

  /// The picture's placeholder data URL, drawn at [aspectRatio] (its width /
  /// height) while there is no thumbnail to show; without the ratio it is not
  /// drawn.
  final String? placeholderDataUrl;
  final double? aspectRatio;
  final bool thumbnailOnly;

  /// A null result means the original could not be authorised again.
  final Future<FlareImageContent?> Function()? retryImage;
  final VoidCallback? onCancel;

  /// Under the picture: a gallery's thumbnail strip.
  final Widget? footer;

  /// Why the last save did not stick (a failed download, a moved file),
  /// already worded: the download key is named after it and saves again.
  final String? downloadIssue;
  final FlareCopyImageTarget? copyTarget;
  final FlareImageCopySource? copySource;

  /// Present as a full-screen dialog route. With [downloadState] the key
  /// follows the picture's download while the preview is open: pressing
  /// download turns it into progress and then the folder without closing.
  static Future<void> present(
    BuildContext context, {
    required String imageSrc,
    String? thumbnailUrl,
    bool allowLocalThumbnail = false,
    String? placeholderDataUrl,
    double? aspectRatio,
    bool thumbnailOnly = false,
    String? alt,
    VoidCallback? onDownload,
    VoidCallback? onReveal,
    ValueListenable<FlareMediaDownloadState?>? downloadState,
    Widget Function(BuildContext context, String imageSrc)? imageBuilder,
    bool allowLocalFile = false,
    FlareCopyImageTarget? copyTarget,
    FlareImageCopySource? copySource,
  }) {
    Widget preview(BuildContext ctx, FlareMediaDownloadState? state) =>
        FlareImagePreview(
          show: true,
          imageSrc: imageSrc,
          thumbnailUrl: thumbnailUrl,
          allowLocalThumbnail: allowLocalThumbnail,
          placeholderDataUrl: placeholderDataUrl,
          aspectRatio: aspectRatio,
          thumbnailOnly: thumbnailOnly,
          fileName:
              state?.fileName ??
              (allowLocalFile ? flareLocalFileName(imageSrc) : null),
          onCancel: state?.onCancel,
          allowLocalFile: allowLocalFile,
          alt: alt,
          downloading: state?.isDownloading ?? false,
          progressPct: state?.progressPct ?? 0,
          saved: state?.isSaved ?? false,
          downloadIssue: flareMediaIssueLabel(state, FlareStrings.of(ctx)),
          onClose: () => Navigator.of(ctx).maybePop(),
          onDownload: state?.isUnavailable == true ? null : onDownload,
          onReveal: state?.isUnavailable == true ? null : onReveal,
          imageBuilder: imageBuilder,
          copyTarget: copyTarget,
          copySource: copySource,
        );
    return showMediaDialog(
      context,
      (ctx) => downloadState == null
          ? preview(ctx, null)
          : ValueListenableBuilder<FlareMediaDownloadState?>(
              valueListenable: downloadState,
              builder: (ctx, state, _) => preview(ctx, state),
            ),
    );
  }

  /// Present [images] as a gallery — one at a time, starting at [initialIndex],
  /// paging to the neighbours with the side keys or a sideways swipe — in a
  /// full-screen dialog route. [onDownload] and [onReveal], when given, are
  /// told the index of the image on screen; [downloadStateAt] gives that
  /// image's live download state, which its key follows. [authorAt] and
  /// [timeLabelAt] name who sent each image and when. More than one image adds
  /// a strip of thumbnails at the bottom, the one on screen marked. [onShow]
  /// is told the index of the image on screen when the gallery opens and each
  /// time it pages to another image.
  /// Revoking [scope] removes this gallery even under another route.
  static Future<void> presentGallery(
    BuildContext context, {
    required List<FlareImageContent> images,
    FlareRouteScope? scope,
    int initialIndex = 0,
    ValueChanged<int>? onDownload,
    ValueChanged<int>? onReveal,
    ValueListenable<FlareMediaDownloadState?>? Function(int index)?
    downloadStateAt,
    String? Function(int index)? authorAt,
    String? Function(int index)? timeLabelAt,
    Future<FlareImageContent?> Function(int index)? retryImageAt,
    ValueChanged<int>? onShow,
    FlareCopyImageTarget? Function(int index)? copyTargetAt,
    FlareImageCopySource? copySource,
  }) {
    if (images.isEmpty || scope?.revoked == true) return Future.value();
    return showMediaDialog(
      context,
      (ctx) => _FlareImageGallery(
        images: images,
        initialIndex: initialIndex,
        onClose: () => Navigator.of(ctx).maybePop(),
        onDownload: onDownload,
        onReveal: onReveal,
        downloadStateAt: downloadStateAt,
        authorAt: authorAt,
        timeLabelAt: timeLabelAt,
        retryImageAt: retryImageAt,
        onShow: onShow,
        copyTargetAt: copyTargetAt,
        copySource: copySource,
      ),
      scope: scope,
    );
  }

  @override
  State<FlareImagePreview> createState() => _FlareImagePreviewState();
}

class _FlareImagePreviewState extends State<FlareImagePreview>
    with SingleTickerProviderStateMixin {
  final _transform = TransformationController();
  final _viewer = GlobalKey();
  final _pointers = <int>{};
  bool _copyFocused = false;
  bool _prevFocused = false;
  bool _nextFocused = false;
  late final AnimationController _motion;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(vsync: this)..addListener(_tick);
  }

  Matrix4Tween? _zoom;
  Offset _tap = Offset.zero;
  Offset _pull = Offset.zero;
  Offset _release = Offset.zero;
  Axis? _axis;
  int _turns = 0;
  bool _dragging = false;

  bool get _pages => (widget.galleryCount ?? 0) > 1;
  bool get _atNormalSize => _transform.value.getMaxScaleOnAxis() <= 1.01;
  bool get _canZoom => !widget.loading && widget.zoomMax > 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (flareReduceMotion(context) && _motion.isAnimating) _motion.value = 1;
  }

  @override
  void didUpdateWidget(FlareImagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final page = widget.galleryIndex;
    final previous = oldWidget.galleryIndex;
    if (page == previous &&
        widget.imageSrc == oldWidget.imageSrc &&
        widget.show == oldWidget.show &&
        widget.allowLocalFile == oldWidget.allowLocalFile)
      return;
    final dx = _pull.dx;
    _reset();
    // A swipe commits the new index on release. Only the remaining distance
    // to its slot is animated. Keys and thumbnail jumps remain immediate.
    if (page != null &&
        previous != null &&
        dx != 0 &&
        (page - previous).abs() == 1 &&
        (page - previous) * dx < 0) {
      _pull = Offset(
        dx + (page - previous) * MediaQuery.sizeOf(context).width,
        0,
      );
      _settle();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _transform.dispose();
    super.dispose();
  }

  void _reset() {
    _motion.stop();
    _zoom = null;
    _dragging = false;
    _axis = null;
    _turns = 0;
    _pull = Offset.zero;
    _transform.value = Matrix4.identity();
  }

  void _rotate() {
    final turns = (_turns + 1) % 4;
    setState(() {
      _reset();
      _turns = turns;
    });
  }

  void _tick() {
    final zoom = _zoom;
    if (zoom != null) {
      _transform.value = zoom.transform(_motion.value);
    } else {
      setState(() => _pull = _release * (1 - _motion.value));
    }
  }

  void _settle() {
    if (_pull == Offset.zero) return;
    _zoom = null;
    _release = _pull;
    if (flareReduceMotion(context)) {
      setState(() => _pull = Offset.zero);
      return;
    }
    _motion.value = 0;
    _motion.animateTo(
      1,
      duration: FlareMotion.fast,
      curve: FlareMotion.fastCurve,
    );
  }

  void _toggleZoom([Offset? tap]) {
    final box = _viewer.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    _motion.stop();
    final scale = (_atNormalSize ? 2.0 : 1.0).clamp(
      widget.zoomMin,
      widget.zoomMax,
    );
    final focal = tap == null
        ? box.size.center(Offset.zero)
        : box.globalToLocal(tap);
    final offset = focal * (1 - scale);
    final target = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(offset.dx, offset.dy, 0);
    if (tap == null || flareReduceMotion(context)) {
      _transform.value = target;
      return;
    }
    _zoom = Matrix4Tween(begin: _transform.value, end: target);
    _motion.value = 0;
    _motion.animateTo(
      1,
      duration: FlareMotion.normal,
      curve: FlareMotion.normalCurve,
    );
  }

  void _down(PointerDownEvent event) {
    _motion.stop();
    _pointers.add(event.pointer);
    if (_pointers.length > 1) {
      _dragging = false;
      if (_pull != Offset.zero) setState(() => _pull = Offset.zero);
    }
  }

  void _onStart(ScaleStartDetails details) {
    _dragging =
        details.pointerCount == 1 && _pointers.length == 1 && _atNormalSize;
    _axis = null;
  }

  void _onUpdate(ScaleUpdateDetails details) {
    if (!_dragging || details.pointerCount != 1) return;
    final delta = details.focalPointDelta;
    if (delta == Offset.zero) return;
    _axis ??= delta.dx.abs() > delta.dy.abs() ? Axis.horizontal : Axis.vertical;
    if (_axis == Axis.horizontal) {
      if (!_pages) return;
      final width = MediaQuery.sizeOf(context).width;
      final dx = (_pull.dx + delta.dx).clamp(
        widget.onNext == null ? 0.0 : -width,
        widget.onPrevious == null ? 0.0 : width,
      );
      setState(() => _pull = Offset(dx, 0));
    } else {
      final dy = (_pull.dy + delta.dy).clamp(
        0.0,
        MediaQuery.sizeOf(context).height,
      );
      setState(() => _pull = Offset(0, dy));
    }
  }

  void _onEnd(ScaleEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    final velocity = details.velocity.pixelsPerSecond;
    if (_axis == Axis.horizontal &&
        _pull.dx != 0 &&
        (_pull.dx.abs() > FlareSizes.touchTarget * 1.5 ||
            (velocity.dx.abs() > 700 && velocity.dx * _pull.dx > 0))) {
      final page = _pull.dx < 0 ? widget.onNext : widget.onPrevious;
      page?.call();
    } else if (widget.onClose != null &&
        _pull.dy > 0 &&
        (_pull.dy > MediaQuery.sizeOf(context).height * 0.12 ||
            velocity.dy > 700)) {
      widget.onClose!();
      return;
    }
    _settle();
  }

  Widget _stage() => Listener(
    onPointerDown: _down,
    onPointerUp: (event) => _pointers.remove(event.pointer),
    onPointerCancel: (event) {
      _pointers.remove(event.pointer);
      _dragging = false;
      _settle();
    },
    child: GestureDetector(
      onTap: _pull == Offset.zero ? widget.onClose : _settle,
      onDoubleTapDown: _canZoom
          ? (details) => _tap = details.globalPosition
          : null,
      onDoubleTap: _canZoom ? () => _toggleZoom(_tap) : null,
      child: Transform.translate(
        offset: _pull,
        child: Center(
          child: widget.loading
              ? Semantics(
                  container: true,
                  liveRegion: true,
                  label: FlareStrings.of(context).loading,
                  excludeSemantics: true,
                  child: flareReduceMotion(context)
                      ? const FlareIcon('image', color: Colors.white)
                      : const CircularProgressIndicator(color: Colors.white),
                )
              : _zoomableImage(),
        ),
      ),
    ),
  );

  // Only the adjacent thumbnail is needed during a swipe. The full original
  // and its download controls belong exclusively to the selected index.
  Widget _neighbor() {
    final gallery = context.findAncestorWidgetOfExactType<_FlareImageGallery>();
    final index = widget.galleryIndex;
    if (gallery == null || index == null) return const SizedBox.shrink();
    final direction = _pull.dx < 0 ? 1 : -1;
    final adjacent = index + direction;
    if (adjacent < 0 || adjacent >= gallery.images.length)
      return const SizedBox.shrink();
    final src = flarePictureSource(gallery.images[adjacent]);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Transform.translate(
          offset: Offset(
            _pull.dx + direction * MediaQuery.sizeOf(context).width,
            0,
          ),
          child: Center(
            child: flareMediaImage(
              src.src,
              allowLocalFile: src.local,
              fit: BoxFit.contain,
              placeholder: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.show) return const SizedBox.shrink();
    final updates = widget.copySource?.updates;
    return updates == null
        ? _buildViewer(context)
        : ListenableBuilder(
            listenable: updates,
            builder: (context, _) => _buildViewer(context),
          );
  }

  FlareImageCopyState get _copyState =>
      widget.copySource?.stateFor(widget.copyTarget) ??
      FlareImageCopyState.unavailable;

  void _copyImage() {
    final target = widget.copyTarget;
    if (target != null && _copyState == FlareImageCopyState.available) {
      widget.copySource?.onCopyImage(target);
    }
  }

  KeyEventResult _onCopyKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final active = FocusManager.instance.primaryFocus?.context;
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.keyC ||
        !(keyboard.isControlPressed || keyboard.isMetaPressed) ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed ||
        ModalRoute.of(context)?.isCurrent == false ||
        active?.findAncestorStateOfType<EditableTextState>() != null ||
        active?.findAncestorStateOfType<SelectableRegionState>() != null ||
        _copyState != FlareImageCopyState.available) {
      return KeyEventResult.ignored;
    }
    _copyImage();
    return KeyEventResult.handled;
  }

  Widget _buildViewer(BuildContext context) {
    final strings = FlareStrings.of(context);
    final height = MediaQuery.sizeOf(context).height;
    // The backdrop fades as the image is pulled down.
    final fade = height <= 0 ? 0.0 : (_pull.dy / height).clamp(0.0, 0.6);
    final close = widget.onClose;
    final previous = widget.onPrevious;
    final next = widget.onNext;
    final phone = _isPhonePreview(context);
    final controls = _controls(strings);
    final Widget view;
    if (phone) {
      view = Material(
        color: Colors.black.withValues(alpha: 1 - fade),
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Stack(
            children: [
              Positioned.fill(
                child: SafeArea(
                  child: Column(
                    children: [
                      FlareHeaderIconScope(child: _phoneHeader(strings)),
                      Expanded(
                        child: ClipRect(
                          child: Stack(
                            children: [
                              Positioned.fill(child: _stage()),
                              if (_pull.dx != 0)
                                Positioned.fill(child: _neighbor()),
                            ],
                          ),
                        ),
                      ),
                      if (controls.isNotEmpty)
                        FocusTraversalOrder(
                          order: const NumericFocusOrder(1),
                          child: FlareHeaderIconScope(
                            child: _phoneActionBar(controls),
                          ),
                        ),
                      ?widget.footer,
                    ],
                  ),
                ),
              ),
              if (_pages) ...[
                Positioned(
                  left: FlareSizes.spacingSm,
                  top: 0,
                  bottom: 0,
                  child: SafeArea(
                    child: Center(
                      child: FocusTraversalOrder(
                        order: const NumericFocusOrder(2),
                        child: _phonePageControl(
                          icon: 'chevron-left',
                          label: strings.imagePreviewPrevious,
                          onTap: widget.onPrevious,
                          focused: _prevFocused,
                          onFocusChange: (focused) =>
                              setState(() => _prevFocused = focused),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: FlareSizes.spacingSm,
                  top: 0,
                  bottom: 0,
                  child: SafeArea(
                    child: Center(
                      child: FocusTraversalOrder(
                        order: const NumericFocusOrder(3),
                        child: _phonePageControl(
                          icon: 'chevron-right',
                          label: strings.imagePreviewNext,
                          onTap: widget.onNext,
                          focused: _nextFocused,
                          onFocusChange: (focused) =>
                              setState(() => _nextFocused = focused),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    } else {
      view = Material(
        color: Colors.black.withValues(alpha: 1 - fade),
        child: SafeArea(
          child: Column(
            children: [
              FlareHeaderIconScope(child: _header(strings, controls)),
              Expanded(
                child: ClipRect(
                  child: Stack(
                    children: [
                      Positioned.fill(child: _stage()),
                      if (_pull.dx != 0) Positioned.fill(child: _neighbor()),
                      if (_pages) ...[
                        Positioned(
                          left: FlareSizes.spacingSm,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: _circleButton(
                              'chevron-left',
                              strings.imagePreviewPrevious,
                              widget.onPrevious,
                            ),
                          ),
                        ),
                        Positioned(
                          right: FlareSizes.spacingSm,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: _circleButton(
                              'chevron-right',
                              strings.imagePreviewNext,
                              widget.onNext,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              ?widget.footer,
            ],
          ),
        ),
      );
    }
    // Esc closes; ← and → page like the side keys.
    return CallbackShortcuts(
      bindings: {
        if (close != null)
          const SingleActivator(LogicalKeyboardKey.escape): close,
        if (_pages && previous != null)
          const SingleActivator(LogicalKeyboardKey.arrowLeft): previous,
        if (_pages && next != null)
          const SingleActivator(LogicalKeyboardKey.arrowRight): next,
      },
      // Focus only takes the keys: a node of its own would merge the labels
      // under it.
      child: Focus(
        autofocus: true,
        includeSemantics: false,
        onKeyEvent: _onCopyKey,
        child: view,
      ),
    );
  }

  List<Widget> _controls(FlareStrings strings) {
    final mediaKey = _mediaKey(strings);
    final copyState = _copyState;
    return [
      if (widget.showZoomButton && !widget.loading)
        _circleButton('rotate', strings.imagePreviewRotate, _rotate),
      if (widget.showZoomButton && _canZoom)
        ListenableBuilder(
          listenable: _transform,
          builder: (_, _) => _circleButton(
            _atNormalSize ? 'add' : 'remove',
            _atNormalSize ? strings.imageZoomIn : strings.imageZoomReset,
            _toggleZoom,
          ),
        ),
      ?mediaKey,
      if (copyState != FlareImageCopyState.unavailable)
        _copyButton(strings, copyState == FlareImageCopyState.available),
    ];
  }

  Widget _header(FlareStrings strings, List<Widget> controls) {
    final colors = FlareColors.of(context);
    final author = widget.author ?? '';
    final time = widget.timeLabel ?? '';
    final position = _pages
        ? '${widget.galleryIndex! + 1} / ${widget.galleryCount}'
        : null;
    const positionStyle = TextStyle(
      color: Colors.white,
      fontSize: FlareSizes.fontSizeLg,
    );
    final heading = [
      _circleButton('close', strings.closePreview, widget.onClose),
      const SizedBox(width: FlareSizes.spacingSm),
      Expanded(
        child: Semantics(
          container: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (author.isNotEmpty)
                Text(
                  author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.mediaOnStage,
                    fontSize: FlareSizes.fontSizeLg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (time.isNotEmpty)
                Text(
                  time,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.mediaOnStage,
                    fontSize: FlareSizes.fontSizeSm,
                  ),
                ),
            ],
          ),
        ),
      ),
      if (position != null)
        Semantics(
          container: true,
          label: strings.imagePreviewPosition(
            widget.galleryIndex! + 1,
            widget.galleryCount!,
          ),
          excludeSemantics: true,
          child: Text(position, style: positionStyle),
        ),
    ];
    final countPainter = TextPainter(
      text: TextSpan(text: position ?? '', style: positionStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final oneRowWidth =
        countPainter.width +
        (controls.length + 2) * (FlareSizes.touchTarget + FlareSizes.spacingSm);
    countPainter.dispose();
    return ColoredBox(
      color: Colors.black,
      child: Padding(
        padding: const EdgeInsets.all(FlareSizes.spacingSm),
        child: LayoutBuilder(
          builder: (context, constraints) =>
              controls.isNotEmpty && constraints.maxWidth < oneRowWidth
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: FlareSizes.spacingSm,
                  children: [
                    Row(children: heading),
                    Wrap(
                      spacing: FlareSizes.spacingSm,
                      runSpacing: FlareSizes.spacingSm,
                      children: controls,
                    ),
                  ],
                )
              : Row(
                  children: [
                    ...heading,
                    for (final control in controls) ...[
                      const SizedBox(width: FlareSizes.spacingSm),
                      control,
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _copyButton(FlareStrings strings, bool available) => Focus(
    includeSemantics: false,
    skipTraversal: !available,
    onFocusChange: (focused) => setState(() => _copyFocused = focused),
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent ||
          (event.logicalKey != LogicalKeyboardKey.enter &&
              event.logicalKey != LogicalKeyboardKey.space)) {
        return KeyEventResult.ignored;
      }
      _copyImage();
      return KeyEventResult.handled;
    },
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: !_copyFocused
            ? null
            : Border.all(
                color: FlareColors.of(context).mediaOnStage,
                width: FlareSizes.componentFocusRingWidth,
              ),
      ),
      child: _circleButton(
        'copy',
        available ? strings.mediaCopyImage : strings.mediaImageCopyPreparing,
        available ? _copyImage : null,
      ),
    ),
  );

  Widget _zoomableImage() => InteractiveViewer(
    key: _viewer,
    transformationController: _transform,
    minScale: widget.zoomMin,
    maxScale: widget.zoomMax,
    onInteractionStart: _onStart,
    onInteractionUpdate: _onUpdate,
    onInteractionEnd: _onEnd,
    child: RotatedBox(
      quarterTurns: _turns,
      child:
          widget.imageBuilder?.call(context, widget.imageSrc) ??
          _PreviewOriginal(
            key: ValueKey((
              widget.imageSrc,
              widget.allowLocalFile,
              widget.thumbnailOnly,
            )),
            original: widget.thumbnailOnly ? '' : widget.imageSrc,
            local: widget.allowLocalFile,
            thumbnail: widget.thumbnailUrl,
            localThumbnail: widget.allowLocalThumbnail,
            placeholderDataUrl: widget.placeholderDataUrl,
            aspectRatio: widget.aspectRatio,
            alt: widget.alt,
            turns: _turns,
            retryImage: widget.retryImage,
          ),
    ),
  );

  /// The key at the top right: progress while downloading, the folder once
  /// saved, else the download — or nothing when there is nothing to call.
  Widget? _mediaKey(FlareStrings strings) {
    final download = widget.onDownload;
    final reveal = widget.onReveal;
    if (widget.downloading) {
      if (widget.onCancel != null) {
        return Stack(
          alignment: Alignment.center,
          children: [
            if (widget.progressPct > 0 || !flareReduceMotion(context))
              CircularProgressIndicator(
                value: widget.progressPct > 0 ? widget.progressPct / 100 : null,
                color: Colors.white,
              ),
            _circleButton('close', strings.mediaCancelSave, widget.onCancel),
          ],
        );
      }
      return download == null && reveal == null
          ? null
          : _progress(widget.progressPct.clamp(0, 100));
    }
    if (widget.saved) {
      return reveal == null
          ? null
          : _circleButton('folder', strings.showInFolder, reveal);
    }
    return download == null
        ? null
        : _circleButton(
            'download',
            widget.downloadIssue ?? strings.download,
            download,
          );
  }

  /// The same labelled control as the video player's close: a full touch
  /// target on the dark viewer.
  Widget _circleButton(String icon, String label, VoidCallback? onTap) {
    return FlareIconButton(
      icon: icon,
      semanticLabel: label,
      disabled: onTap == null,
      onPressed: onTap,
      tintColor: Colors.white,
      backgroundColor: Colors.white24,
      customSize: FlareSizes.touchTarget,
    );
  }

  /// Progress in the key's place: not a control, but named for a screen
  /// reader.
  Widget _progress(int pct) {
    final strings = FlareStrings.of(context);
    return Semantics(
      label: pct > 0 ? '${strings.downloading} $pct%' : strings.downloading,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: FlareSizes.touchTarget,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (pct == 0 && flareReduceMotion(context))
              const FlareIcon('clock', color: Colors.white)
            else
              SizedBox(
                width: 38,
                height: 38,
                child: CircularProgressIndicator(
                  value: pct > 0 ? pct / 100 : null,
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              ),
            if (pct > 0)
              Text(
                '$pct',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: FlareSizes.fontSize2xs,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
