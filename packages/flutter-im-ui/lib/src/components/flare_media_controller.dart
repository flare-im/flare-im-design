import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../models/image_gallery.dart';
import '../models/image_copy.dart';
import '../models/message_content.dart';
import 'flare_media_image.dart';
import 'flare_image_preview.dart';
import 'flare_message_list.dart' show FlareMessageList;
import 'media_dialog.dart';
import 'flare_route_scope.dart';
import 'flare_video_player.dart';
import 'flare_voice_player.dart';
import 'media_source.dart';
import 'voice_waveform.dart' show flareVoiceClock;

/// Coordinates the playback of received voice messages in one thread: a voice
/// message plays inside its own bubble and starting another stops the first.
///
/// `FlareMessageList` makes one when the host passes none and gives it to the
/// bubbles it builds, and stops playback when it is disposed or covered by
/// another screen. Images and videos open in the kit preview and player; a
/// host that takes the file tap passes `onOpenFile`, and a host that takes
/// every media tap passes `onMediaAction`, in which case nothing plays here.
///
/// Pass your own controller to the list only to stop its playback from the
/// outside ([stopVoice]), for example when a call starts.
class FlareMediaController extends ChangeNotifier {
  VideoPlayerController? _player;
  String? _voiceKey;
  _VoiceStatus _status = _VoiceStatus.idle;
  int _positionMs = 0;
  int _durationMs = 0;
  int _generation = 0;
  bool _disposed = false;

  /// Where a seek asked before the message loaded lands, as a share of it.
  double? _pendingSeek;

  /// The thread's playback speed: every voice message plays at it.
  double get speed => _speed;
  double _speed = 1;

  /// The speeds [cycleSpeed] steps through.
  static const List<double> speeds = [1, 1.5, 2];

  /// Plays the voice message [key] from [url], or pauses it while it plays and
  /// resumes it while paused. Starting one stops the one before it; a failed
  /// one starts again.
  Future<void> toggleVoice(String key, String url, {String? localPath}) async {
    final player = _player;
    if (_voiceKey == key && player != null) {
      switch (_status) {
        case _VoiceStatus.playing:
          await player.pause();
          return;
        case _VoiceStatus.paused:
          await player.play();
          return;
        case _VoiceStatus.loading:
          return;
        case _VoiceStatus.idle:
        case _VoiceStatus.failed:
          break;
      }
    }
    await _startVoice(key, url, localPath: localPath);
  }

  /// Moves voice message [key] to [ratio] (0–1) of its length. The message
  /// playing keeps playing from there and a paused one stays paused; any other
  /// message loads, paused at that point, and stops the one before it.
  Future<void> seekVoice(
    String key,
    String url,
    double ratio, {
    String? localPath,
  }) async {
    final to = ratio.clamp(0.0, 1.0);
    final player = _player;
    if (_voiceKey == key && player != null) {
      if (_status == _VoiceStatus.loading) {
        _pendingSeek = to;
        return;
      }
      if (_status == _VoiceStatus.playing || _status == _VoiceStatus.paused) {
        await _seek(player, to);
        return;
      }
    }
    await _startVoice(key, url, localPath: localPath, seekTo: to);
  }

  /// Steps the thread's playback speed (1×, 1.5×, 2×, then 1× again); the
  /// message playing changes speed at once, without starting or stopping.
  Future<void> cycleSpeed() async {
    final next = speeds[(speeds.indexOf(_speed) + 1) % speeds.length];
    _speed = next;
    _notify();
    final player = _player;
    if (player != null && player.value.isInitialized) {
      await player.setPlaybackSpeed(next);
    }
  }

  /// Stops voice playback, if any, and releases its player.
  Future<void> stopVoice() async {
    if (_voiceKey == null && _player == null) return;
    _generation++;
    await _release();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_release());
    super.dispose();
  }

  Future<void> _startVoice(
    String key,
    String url, {
    String? localPath,
    double? seekTo,
  }) async {
    final generation = ++_generation;
    await _release();
    if (_disposed || generation != _generation) return;
    _voiceKey = key;
    _status = _VoiceStatus.loading;
    _pendingSeek = seekTo;
    _notify();
    final source = flarePlayableMediaUri(url, localPath: localPath);
    if (source == null) {
      _status = _VoiceStatus.failed;
      _notify();
      return;
    }
    final player = flareMediaPlayerFactory(source);
    _player = player;
    player.addListener(_onPlayerValue);
    try {
      await player.initialize();
      if (_disposed || generation != _generation) return;
      // 1× is the player's own speed: only another one is set.
      if (_speed != 1) await player.setPlaybackSpeed(_speed);
      final pending = _pendingSeek;
      _pendingSeek = null;
      if (pending != null) await _seek(player, pending);
      // A seek loads the message paused there; play starts it.
      if (seekTo != null || _disposed || generation != _generation) return;
      await player.play();
    } catch (_) {
      if (_disposed || generation != _generation) return;
      _status = _VoiceStatus.failed;
      _notify();
    }
  }

  Future<void> _seek(VideoPlayerController player, double ratio) async {
    final length = player.value.duration;
    final to = Duration(milliseconds: (length.inMilliseconds * ratio).round());
    _positionMs = to.inMilliseconds;
    _notify();
    await player.seekTo(to);
  }

  void _onPlayerValue() {
    final player = _player;
    if (player == null || _disposed) return;
    final value = player.value;
    if (value.hasError) {
      _status = _VoiceStatus.failed;
      _notify();
      return;
    }
    if (!value.isInitialized) return;
    // A finished message returns to its resting state, ready to play again.
    if (value.isCompleted) {
      _generation++;
      unawaited(_release().then((_) => _notify()));
      return;
    }
    _status = value.isPlaying ? _VoiceStatus.playing : _VoiceStatus.paused;
    _positionMs = value.position.inMilliseconds;
    _durationMs = value.duration.inMilliseconds;
    _notify();
  }

  Future<void> _release() async {
    final player = _player;
    _player = null;
    _voiceKey = null;
    _status = _VoiceStatus.idle;
    _positionMs = 0;
    _durationMs = 0;
    _pendingSeek = null;
    if (player == null) return;
    player.removeListener(_onPlayerValue);
    try {
      await player.pause();
    } catch (_) {
      // A player that never initialized has nothing to pause.
    }
    unawaited(player.dispose());
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  _VoiceView _viewOf(String key) => _voiceKey == key
      ? _VoiceView(_status, _positionMs, _durationMs, _speed)
      : _VoiceView(_VoiceStatus.idle, 0, 0, _speed);
}

enum _VoiceStatus { idle, loading, playing, paused, failed }

/// Internal state for a recorder with a dedicated playback controller.
extension FlareVoicePreview on FlareMediaController {
  int get previewPositionMs => _positionMs;
  bool get previewPlaying => _status == _VoiceStatus.playing;
  bool get previewLoading => _status == _VoiceStatus.loading;
  bool get previewFailed => _status == _VoiceStatus.failed;

  Future<void> previewRecording(String path, double? ratio) async {
    final request = ratio == null
        ? toggleVoice(path, '', localPath: path)
        : seekVoice(path, '', ratio, localPath: path);
    final generation = _generation;
    try {
      await request;
    } catch (_) {
      // An initialized player can still reject a seek, pause or resume.
      if (_disposed || generation != _generation) return;
      _status = _VoiceStatus.failed;
      _notify();
    }
  }
}

@immutable
class _VoiceView {
  const _VoiceView(this.status, this.positionMs, this.durationMs, this.speed);

  final _VoiceStatus status;
  final int positionMs;
  final int durationMs;
  final double speed;

  @override
  bool operator ==(Object other) =>
      other is _VoiceView &&
      other.status == status &&
      other.positionMs == positionMs &&
      other.durationMs == durationMs &&
      other.speed == speed;

  @override
  int get hashCode => Object.hash(status, positionMs, durationMs, speed);
}

/// Opens [image] in the kit preview: its full-size address when it has one,
/// else its thumbnail. Returns false when it has neither. The preview offers a
/// download key only with [onDownload], and a folder key for a saved picture
/// only with [onReveal]; with [downloadState] the key follows the picture's
/// download while the preview is open.
///
/// Internal: not exported from the package.
bool flarePresentImage(
  BuildContext context,
  FlareImageContent image, {
  VoidCallback? onDownload,
  VoidCallback? onReveal,
  ValueListenable<FlareMediaDownloadState?>? downloadState,
  FlareCopyImageTarget? copyTarget,
  FlareImageCopySource? copySource,
}) {
  final picture = flarePictureSource(image, preferThumbnail: false);
  if (picture.src.isEmpty) return false;
  final thumbnail = flarePictureSource(image);
  unawaited(
    FlareImagePreview.present(
      context,
      imageSrc: picture.src,
      thumbnailOnly: !flareHasFullSize(image),
      thumbnailUrl: thumbnail.src,
      allowLocalThumbnail: thumbnail.local,
      placeholderDataUrl: image.placeholderDataUrl,
      aspectRatio: flareImageAspect(image),
      allowLocalFile: picture.local,
      alt: image.alt,
      onDownload: onDownload,
      onReveal: onReveal,
      downloadState: downloadState,
      copyTarget: copyTarget,
      copySource: copySource,
    ),
  );
  return true;
}

/// Opens the picture at [index] of message [messageId]: inside a timeline
/// ([FlareImageGalleryScope]) as the conversation's gallery starting at that
/// picture, each picture downloadable (and, once saved, shown in its folder)
/// through the timeline's handlers; else — or when the picture is not in the
/// gallery — [image] alone, through [onDownload] / [onReveal] with its
/// [downloadState]. Returns false when there is nothing to open.
///
/// Internal: not exported from the package.
bool flareOpenImage(
  BuildContext context,
  FlareImageContent image, {
  String? messageId,
  int index = 0,
  VoidCallback? onDownload,
  VoidCallback? onReveal,
  ValueListenable<FlareMediaDownloadState?>? downloadState,
}) {
  if (!canShowMediaDialog(context)) return false;
  final owner = context.findAncestorStateOfType<_GalleryOwner>();
  final gallery = owner?.widget;
  final copySource = gallery?.imageCopy;
  final items = gallery?.items;
  final start = items == null || messageId == null
      ? null
      : flareImageGalleryStart(items, messageId, index);
  if (items == null || start == null) {
    return flarePresentImage(
      context,
      image,
      onDownload: onDownload,
      onReveal: onReveal,
      downloadState: downloadState,
      copyTarget: messageId == null
          ? null
          : copySource?.bodyTarget(messageId, index),
      copySource: copySource,
    );
  }
  final download = gallery!.download;
  final reveal = gallery.reveal;
  final stateOf = gallery.downloadStateOf;
  final retryImage = gallery.retryImage;
  final onShow = gallery.onShow;
  if (!items[start].image.sameSourceAs(image) &&
      !identical(items[start].image, image)) {
    return false;
  }
  final scope = owner!.open();
  unawaited(
    FlareImagePreview.presentGallery(
      context,
      scope: scope,
      images: [for (final item in items) item.image],
      initialIndex: start,
      copyTargetAt: (i) =>
          copySource?.bodyTarget(items[i].messageId, items[i].index),
      copySource: copySource,
      retryImageAt: retryImage == null ? null : (i) => retryImage(items[i]),
      onDownload: download == null ? null : (i) => download(items[i]),
      onReveal: reveal == null ? null : (i) => reveal(items[i]),
      downloadStateAt: stateOf == null ? null : (i) => stateOf(items[i]),
      authorAt: (i) => items[i].senderName,
      timeLabelAt: (i) => items[i].timeLabel,
      onShow: onShow == null
          ? null
          : (i) => onShow(items[i].messageId, items[i].index),
    ).whenComplete(() => owner.release(scope)),
  );
  return true;
}

/// Gives the bodies below it the gallery of the timeline they are drawn in.
///
/// Internal: not exported from the package.
class FlareImageGalleryScope extends StatefulWidget {
  const FlareImageGalleryScope({
    super.key,
    required this.items,
    this.download,
    this.reveal,
    this.downloadStateOf,
    this.retryImage,
    this.onShow,
    this.imageCopy,
    required this.child,
  });

  final Widget child;
  final List<FlareImageGalleryItem> items;
  final FlareImageCopySource? imageCopy;

  /// The picture on screen in the open gallery, by message and picture
  /// index: told when the gallery opens and each time it pages to another
  /// picture ([FlareMessageList.onGalleryShow]).
  final void Function(String messageId, int index)? onShow;
  final Future<FlareImageContent?> Function(FlareImageGalleryItem)? retryImage;

  /// Saves a picture of the gallery through the timeline's download handler;
  /// null when the host offers none.
  final ValueChanged<FlareImageGalleryItem>? download;

  /// Shows a saved picture of the gallery in its folder through the
  /// timeline's handler; null when the host offers none.
  final ValueChanged<FlareImageGalleryItem>? reveal;

  /// The live download state of a picture of the gallery, which its key
  /// follows while the gallery is open; null for a picture the timeline does
  /// not track (an album's).
  final ValueListenable<FlareMediaDownloadState?>? Function(
    FlareImageGalleryItem item,
  )?
  downloadStateOf;

  @override
  State<FlareImageGalleryScope> createState() => _GalleryOwner();
}

/// Follow the timeline, not a recycled source tile. The open strip is a
/// snapshot, so losing any of its pictures must also remove its thumbnail.
class _GalleryOwner extends MediaDialogOwner<FlareImageGalleryScope> {
  String? _videoId;
  FlareVideoContent? _video;

  FlareRouteScope watchVideo(String id, FlareVideoContent video) {
    _videoId = id;
    _video = video;
    return activeVideo = FlareRouteScope();
  }

  void releaseVideo(FlareRouteScope scope) {
    if (!identical(scope, activeVideo)) return;
    activeVideo = null;
    _videoId = null;
    _video = null;
  }

  void _checkVideo() {
    final scope = activeVideo;
    if (scope == null) return;
    final list = context.findAncestorWidgetOfExactType<FlareMessageList>();
    final row = list?.messages.where((m) => m.id == _videoId).firstOrNull;
    final current = row?.content;
    if (row != null &&
        !row.isDeleted &&
        !row.isRecalled &&
        !row.isEphemeral &&
        current is FlareVideoContent &&
        current.url == _video?.url &&
        (current.url.isNotEmpty || current.localPath == _video?.localPath))
      return;
    scope.revoke();
    releaseVideo(scope);
  }

  FlareRouteScope? _scope;
  List<FlareImageGalleryItem> _snapshot = const [];

  FlareRouteScope open() {
    _scope?.revoke();
    _snapshot = widget.items;
    return _scope = FlareRouteScope();
  }

  void release(FlareRouteScope scope) {
    if (!identical(scope, _scope)) return;
    _scope = null;
    _snapshot = const [];
  }

  @override
  void didUpdateWidget(FlareImageGalleryScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkVideo();
    final scope = _scope;
    if (scope == null) return;
    if (!identical(widget.imageCopy, oldWidget.imageCopy)) {
      scope.revoke();
      release(scope);
      return;
    }
    if (identical(widget.items, oldWidget.items)) return;
    final current = {
      for (final item in widget.items) (item.messageId, item.index): item.image,
    };
    for (final item in _snapshot) {
      final image = current[(item.messageId, item.index)];
      if (identical(image, item.image) ||
          image?.sameSourceAs(item.image) == true)
        continue;
      scope.revoke();
      release(scope);
      break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void dispose() {
    _scope?.revoke();
    activeVideo?.revoke();
    super.dispose();
  }
}

/// Opens [video] in the kit player, which starts playing it. The player
/// offers a download key only with [onDownload], and a folder key for a saved
/// video only with [onReveal]; with [downloadState] the key follows the
/// video's download while the player is open.
///
/// Internal: not exported from the package.
void flarePresentVideo(
  BuildContext context,
  FlareVideoContent video, {
  String? messageId,
  VoidCallback? onDownload,
  VoidCallback? onReveal,
  ValueListenable<FlareMediaDownloadState?>? downloadState,
}) {
  if (!canShowMediaDialog(context)) return;
  final owner = context.findAncestorStateOfType<_GalleryOwner>();
  final scope = messageId == null ? null : owner?.watchVideo(messageId, video);
  unawaited(
    FlareVideoPlayer.present(
      context,
      videoSrc: video.url,
      localPath: video.localPath,
      poster: video.poster,
      onDownload: onDownload,
      onReveal: onReveal,
      downloadState: downloadState,
    ).whenComplete(() {
      if (scope != null) owner?.releaseVideo(scope);
    }),
  );
}

/// Notify the open preview only when its own download changes.
///
/// Internal: not exported from the package.
ValueListenable<FlareMediaDownloadState?> flareMediaDownloadEntry(
  ValueListenable<Map<String, FlareMediaDownloadState>> states,
  String id,
) => _MediaDownloadEntry(states, id);

class _MediaDownloadEntry extends ChangeNotifier
    implements ValueListenable<FlareMediaDownloadState?> {
  _MediaDownloadEntry(this._states, this._id);

  final ValueListenable<Map<String, FlareMediaDownloadState>> _states;
  final String _id;

  @override
  FlareMediaDownloadState? get value => _states.value[_id];

  FlareMediaDownloadState? _previous;

  void _sync() {
    final next = value;
    if (_previous == next) return;
    _previous = next;
    notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) {
    if (!hasListeners) {
      _previous = value;
      _states.addListener(_sync);
    }
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) _states.removeListener(_sync);
  }
}

/// Gives the bubbles below it the list's [FlareMediaController], and the live
/// download state of the list's messages ([downloadStates]) so a viewer opened
/// from one of them (the image preview, the video player) keeps its key in
/// step with the download it started: download, progress, then the folder —
/// without closing.
///
/// Internal: not exported from the package.
class FlareMediaScope extends InheritedWidget {
  const FlareMediaScope({
    super.key,
    required this.controller,
    this.downloadStates,
    this.pressPicture,
    this.openPictureMenu,
    required super.child,
  });

  final FlareMediaController controller;

  /// Download state by message id, as the host last passed it.
  final ValueListenable<Map<String, FlareMediaDownloadState>>? downloadStates;

  /// Told which picture of an album a press is on (its index), then null when
  /// the press ends: the message menu that press opens acts on that picture.
  final void Function(String messageId, int? index)? pressPicture;
  final void Function(String messageId, int index)? openPictureMenu;

  static FlareMediaController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareMediaScope>()?.controller;

  /// [pressPicture] of the scope above [context], without depending on it.
  static void Function(String messageId, int? index)? pressPictureOf(
    BuildContext context,
  ) => context.getInheritedWidgetOfExactType<FlareMediaScope>()?.pressPicture;

  /// The live download state of message [id] from the scope above [context],
  /// without making [context] depend on the scope: a body reads it when a
  /// viewer opens.
  static ValueListenable<FlareMediaDownloadState?>? downloadStateOf(
    BuildContext context,
    String id,
  ) {
    final states = context
        .getInheritedWidgetOfExactType<FlareMediaScope>()
        ?.downloadStates;
    return states == null ? null : flareMediaDownloadEntry(states, id);
  }

  @override
  bool updateShouldNotify(FlareMediaScope oldWidget) =>
      !identical(controller, oldWidget.controller) ||
      !identical(downloadStates, oldWidget.downloadStates);
}

/// Gives an album's tiles the press report of the message they are in: a tile
/// says its index when a press lands on it and null when the press ends.
///
/// Internal: not exported from the package.
class FlareAlbumPressScope extends InheritedWidget {
  const FlareAlbumPressScope({
    super.key,
    required this.onPress,
    this.openMenu,
    required super.child,
  });

  final ValueChanged<int?> onPress;
  final ValueChanged<int>? openMenu;

  static FlareAlbumPressScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FlareAlbumPressScope>();

  @override
  bool updateShouldNotify(FlareAlbumPressScope oldWidget) => false;
}

/// A received voice message, drawn as the kit [FlareVoicePlayer] inside its
/// bubble, that shows its playback state from the nearest [FlareMediaScope]
/// (or a controller of its own when there is none).
///
/// The play control goes to [onPlay] when the host handles media, else it
/// plays or pauses the message in place; the waveform seeks and the pill
/// steps the thread's speed (1×, 1.5×, 2×). It shows the length at rest and
/// what is left once started. Each bubble rebuilds only when its own state changes,
/// not on every position tick of the message playing elsewhere.
///
/// Internal: not exported from the package.
class FlareVoicePlaybackMessage extends StatefulWidget {
  const FlareVoicePlaybackMessage({
    super.key,
    required this.content,
    this.messageId,
    this.onPlay,
    this.outbound = false,
  });

  final FlareAudioContent content;
  final String? messageId;
  final VoidCallback? onPlay;
  final bool outbound;

  @override
  State<FlareVoicePlaybackMessage> createState() =>
      _FlareVoicePlaybackMessageState();
}

class _FlareVoicePlaybackMessageState extends State<FlareVoicePlaybackMessage> {
  FlareMediaController? _scoped;
  FlareMediaController? _own;
  bool _heard = false;
  _VoiceView _view = const _VoiceView(_VoiceStatus.idle, 0, 0, 1);

  FlareMediaController get _controller =>
      _scoped ?? (_own ??= FlareMediaController()..addListener(_sync));

  String get _key =>
      widget.messageId ?? widget.content.localPath ?? widget.content.url;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scoped = FlareMediaScope.maybeOf(context);
    if (identical(scoped, _scoped)) return;
    _scoped?.removeListener(_sync);
    _scoped = scoped;
    _scoped?.addListener(_sync);
    _view = _controller._viewOf(_key);
  }

  @override
  void didUpdateWidget(FlareVoicePlaybackMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messageId != widget.messageId ||
        oldWidget.content.url != widget.content.url ||
        oldWidget.content.localPath != widget.content.localPath) {
      _heard = false;
      _view = _controller._viewOf(_key);
    }
  }

  void _sync() {
    final next = _controller._viewOf(_key);
    if (next != _view && mounted) {
      setState(() {
        _view = next;
        if (next.status == _VoiceStatus.playing) _heard = true;
      });
    }
  }

  @override
  void dispose() {
    _scoped?.removeListener(_sync);
    // A bubble scrolled out of the list keeps the list's playback going; a
    // bubble playing on its own stops with it.
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    final active =
        view.status == _VoiceStatus.playing ||
        view.status == _VoiceStatus.paused;
    final lengthMs = view.durationMs > 0
        ? view.durationMs
        : widget.content.durationSec * 1000;
    // At rest the length; once started, what is left of it.
    final shownMs = active ? lengthMs - view.positionMs : lengthMs;
    final host = widget.onPlay;
    final url = widget.content.url, local = widget.content.localPath;
    return FlareVoicePlayer(
      framed: false,
      fileName: widget.content.fileName,
      outbound: widget.outbound,
      durationLabel: flareVoiceClock((shownMs / 1000).ceil()),
      unplayed: widget.content.unplayed && !_heard,
      progress: active && lengthMs > 0 ? view.positionMs / lengthMs : 0,
      playing: view.status == _VoiceStatus.playing,
      loading: view.status == _VoiceStatus.loading,
      failed: view.status == _VoiceStatus.failed,
      speed: view.speed,
      onToggle:
          host ??
          () => unawaited(_controller.toggleVoice(_key, url, localPath: local)),
      // A host that takes the media tap plays it itself: no seek or speed.
      onSeek: host != null
          ? null
          : (ratio) => unawaited(
              _controller.seekVoice(_key, url, ratio, localPath: local),
            ),
      onCycleSpeed: host != null
          ? null
          : () => unawaited(_controller.cycleSpeed()),
    );
  }
}
