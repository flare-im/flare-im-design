import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'dart:async';

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';

import '../models/image_gallery.dart';
import '../models/message_content.dart';
import '../models/message_data.dart';
import '../models/haptics.dart';
import '../models/locate_highlight.dart';
import '../models/message_grouping.dart';
import '../models/message_list_paging.dart';
import '../models/message_preview.dart';
import '../models/message_surface.dart';
import '../models/swipe_reply.dart';
import '../models/time_format.dart';
import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_date_pill.dart';
import 'flare_empty_state.dart';
import 'flare_icon.dart';
import 'flare_locate_highlight_scope.dart';
import 'flare_media_controller.dart';
import 'flare_message_bubble.dart';
import 'flare_message_content_view.dart';
import 'flare_action_menu.dart';
import 'flare_message_action_sheet.dart';
import 'flare_message_menu.dart';
import 'flare_message_reaction_picker.dart';
import 'flare_scroll_to_latest.dart';
import 'flare_unread_divider.dart';

part 'flare_message_list_scroll.dart';
part 'flare_message_list_rows.dart';

/// The virtualised message thread — grouping, load-older, multi-select, media
/// state. Spec: Message/MessageList (`FlareMessageList`).
///
/// Pure/presentational and windowed via lazy slivers (O(visible)). Order
/// is oldest→newest (top→bottom); the host feeds [messages] from the timeline
/// view and drives pagination through [onLoadOlder].
///
/// The list follows the newest message itself, the Vue kit's rule: it opens,
/// and reopens on a new [conversationId], with the newest message at the
/// bottom; a message that arrives while the reader is at the bottom (or is the
/// current user's own) keeps them there; a reader who scrolled up keeps the
/// rows they are reading and gets a [FlareScrollToLatest] counting the messages
/// that arrived below (tapping it goes to the newest); older messages and edits
/// never move the rows in view; and a list that changes height (keyboard,
/// window) keeps a reader at the bottom there. The list never animates these
/// moves, so reduced motion needs no special case. A host drives the list only
/// to show one message ([FlareMessageListController.scrollToMessage]); the
/// tail is the list's own.
///
/// A [FlareDatePill] marks the first loaded message and every message on a
/// new local calendar day ([FlareMessageData.sentAtMs]); a message without a
/// time starts no day. Every bubble shows its own time, so there is no
/// separator for a gap within a day. [unreadFromId] adds a
/// [FlareUnreadDivider] under the date pill of the same message. A sender run
/// never continues across either: the message before a separator ends its
/// run and the message after it starts a new one.
///
/// A host that has to show one particular message passes a
/// [FlareMessageListController].
///
/// Paging (`spec/message-list-paging-vectors.json`): the older end above the
/// timeline and, for a window detached from the latest ([hasNewer]), the newer
/// end below it draw a spinner while loading, else the error and the load or
/// retry button. The list asks for a page by itself ([onLoadOlder],
/// [onLoadNewer]) when the reader drags within 160 logical pixels of that edge.
/// A detached window shows [FlareScrollToLatest] without a count, which asks
/// the host for the latest window ([onJumpToLatest]); that window opens at its
/// newest message. A newer page read into a detached window keeps the reader
/// on the rows they are reading.
///
/// A window the host replaces as a whole (`windows`: [windowId] changed, the
/// latest window the reader asked for, or no row left in common) opens at its
/// newest row and keeps nothing of the reader's place in the old one; the list
/// still asks for pages only while the reader drags. A located row
/// ([FlareMessageListController.scrollToMessage], a tapped quote) stays where
/// the locate put it until the reader drags: a page that lands meanwhile grows
/// around it (`locateAfterReplace`).
class FlareMessageList extends StatefulWidget {
  const FlareMessageList({
    super.key,
    required this.messages,
    required this.currentUserId,
    this.conversationKind = FlareConversationKind.single,
    this.multiSelectMode = false,
    this.selectedIds = const {},
    this.loadingOlder = false,
    this.hasOlder = false,
    this.olderError,
    this.loadOlderText,
    this.hasNewer = false,
    this.loadingNewer = false,
    this.newerError,
    this.onLoadNewer,
    this.onJumpToLatest,
    this.windowId,
    this.onAtBottomChange,
    this.conversationId,
    this.loading = false,
    this.emptyText,
    this.mediaDownloadStates = const {},
    this.controller,
    this.onLoadOlder,
    this.onMessageLongPress,
    this.onAvatarTap,
    this.onMediaAction,
    this.onOpenFile,
    this.onOpenLink,
    this.onMediaDownload,
    this.onMediaReveal,
    this.onVote,
    this.onTaskToggle,
    this.onCardOpen,
    this.onLocationOpen,
    this.onResend,
    this.resendDisabledReason,
    this.onToggleSelect,
    this.onSwipeReply,
    this.onReply,
    this.onReact,
    this.onReadReceiptOpen,
    this.menu,
    this.onLocateMessage,
    this.emptyPlaceholder,
    this.footer,
    this.showIncomingAvatar = true,
    this.showSelfAvatar = false,
    this.showGroupSenderName = true,
    this.unreadFromId,
    this.locale,
    this.mediaController,
  });

  final List<FlareMessageData> messages;
  final String currentUserId;
  final FlareConversationKind conversationKind;
  final bool multiSelectMode;
  final Set<String> selectedIds;
  final bool loadingOlder;
  final bool hasOlder;
  final String? olderError;
  final String? loadOlderText;

  /// The window is detached from the latest messages (it was opened around a
  /// message): there is newer history past its last row. The list draws its
  /// newer end below the timeline, asks for newer pages as the reader nears
  /// the bottom ([onLoadNewer]) and offers the way back to the latest
  /// ([onJumpToLatest]). Left at the defaults the list draws no newer end,
  /// never asks for newer and keeps only the new-messages key.
  final bool hasNewer;

  /// A newer page is being read: the newer end shows a spinner.
  final bool loadingNewer;

  /// The last newer page failed: the newer end shows it with a retry.
  final String? newerError;

  /// Reads the next newer page.
  final VoidCallback? onLoadNewer;

  /// The back-to-latest key of a detached window: the host replaces the
  /// window with the latest messages.
  final VoidCallback? onJumpToLatest;

  /// The host's name for the window it hands the list (the core timeline
  /// view's `viewId`). When it changes from one name to another the window was
  /// replaced as a whole, even where the two share rows. Without it a window is
  /// replaced when no row is left in common.
  final String? windowId;

  /// Whether the reader is at the bottom of the window
  /// (`spec/message-list-paging-vectors.json` `atBottom`): the end of the
  /// timeline at most 80 logical pixels below the viewport. Called when the
  /// answer changes and once after the first layout of each conversation, after
  /// the frame that decided it. A window replaced without the reader asking for
  /// it and a locate answer false until the reader scrolls the list (a drag or a
  /// wheel), goes to the newest row (the new-messages key, a message of their
  /// own) or gets the latest window they asked for. It is the bottom of the
  /// window shown, attached to the latest or not (Vue `atBottomChange`).
  final ValueChanged<bool>? onAtBottomChange;
  final String? conversationId;
  final bool loading;

  /// 空态文案。整块替换用 [emptyPlaceholder]，仅换文字用本参数。
  final String? emptyText;

  /// Per-message-id media download state: what the media's key shows — the
  /// file card's key in the timeline, and the key of an image preview or video
  /// player opened from the message, which follows it live (pressing download
  /// there turns the key into progress, then a folder, without closing).
  final Map<String, FlareMediaDownloadState> mediaDownloadStates;

  /// Coordinates voice playback across the bubbles (one voice message at a
  /// time); the list makes its own when null. Pass one to stop the thread's
  /// playback from outside, e.g. when a call starts. Playback stops when the
  /// list is disposed or covered by another screen.
  final FlareMediaController? mediaController;

  /// The host's handle on this list — its scroll position and
  /// [FlareMessageListController.scrollToMessage]. The list makes its own
  /// when this is null.
  final FlareMessageListController? controller;
  final VoidCallback? onLoadOlder;
  final void Function(FlareMessageData message)? onMessageLongPress;
  final void Function(FlareMessageData message)? onAvatarTap;

  /// Host takes every media tap; without it the kit opens images and videos
  /// and plays voice messages ([mediaController]), a file tap goes to
  /// [onOpenFile] and a link to [onOpenLink]. A location goes to
  /// [onLocationOpen], else its map link to [onOpenLink].
  final void Function(FlareMessageData message, FlareMessageContent content)?
  onMediaAction;

  /// A file tap when there is no [onMediaAction]: the host opens the file
  /// (after `safeExternalUrl` for a remote one) while images, videos and voice
  /// keep the kit defaults.
  final void Function(FlareMessageData message, FlareFileContent file)?
  onOpenFile;

  /// A link tapped in a text body or on a link card. Flutter has no URL
  /// launcher, so without this the link does nothing; the kit reports only an
  /// address that passed `safeExternalUrl` and never opens it itself.
  final void Function(FlareMessageData message, String url)? onOpenLink;

  /// The download key of a file card, the kit's image preview and its video
  /// player; without it none of them has a download key. A tapped picture
  /// opens the conversation's gallery, and the key saves the picture on screen
  /// with the message it belongs to; a video's key saves that video, a file
  /// card's that file. The host reports the download in [mediaDownloadStates].
  final void Function(FlareMessageData message, FlareMessageContent content)?
  onMediaDownload;

  /// The folder key that replaces the download key once [mediaDownloadStates]
  /// says a message's media is saved on this device (`done`): the host shows
  /// the file in the system file manager, or — when the file is gone — sets
  /// the state back to idle so the key offers the download again. Without it
  /// a saved media has no key.
  final void Function(FlareMessageData message, FlareMessageContent content)?
  onMediaReveal;

  /// A tapped poll option, by its index; without it polls are read-only.
  final void Function(FlareMessageData message, int optionIndex)? onVote;

  /// A tapped task checkbox, with the done state asked for; without it tasks
  /// are read-only.
  final void Function(FlareMessageData message, bool done)? onTaskToggle;

  /// A tapped person's card, with its user id: the host opens the profile.
  /// Without it cards only display.
  final void Function(FlareMessageData message, String userId)? onCardOpen;

  /// A tapped location card. Without it the platform's default map link goes
  /// to [onOpenLink]; without either the card only displays.
  final void Function(FlareMessageData message, FlareLocationContent location)?
  onLocationOpen;

  /// A failed message's retry: its red badge outside the bubble and the row's
  /// retry action.
  final void Function(FlareMessageData message)? onResend;

  /// Why a retry cannot run now (offline, say): the failed badges stay, their
  /// retry is off and they say this instead.
  final String? resendDisabledReason;
  final void Function(FlareMessageData message)? onToggleSelect;
  final void Function(FlareMessageData message)? onSwipeReply;

  /// The reply intent from the desktop hover toolbar and the row's reply
  /// action for screen readers; defaults to [onSwipeReply], the same intent.
  final void Function(FlareMessageData message)? onReply;

  /// Reaction pill tap (toggle the current user's reaction), the hover
  /// toolbar's reaction picker and the menus' reactions.
  final void Function(FlareMessageData message, String emoji)? onReact;

  /// The read ring of the viewer's own group message was tapped: the host
  /// fills the read receipt sheet for it.
  final void Function(FlareMessageData message)? onReadReceiptOpen;

  /// One source for a message's long-press sheet and its pointer menu (the
  /// secondary click on a fine pointer, and the hover toolbar's more key):
  /// the list reads the host's availability snapshot, builds both menus from
  /// the same entries ([messageMenuEntries]) and hands the chosen entry to
  /// [FlareMessageMenuSource.perform] (a reaction from the sheet goes to
  /// [onReact]). It asks the host to prefetch the rows coming on screen.
  /// Without a snapshot the pointer menu shows one disabled "loading" entry
  /// and prefetches, also when the host drops the snapshot while the menu is
  /// open (the list asks again itself); a long press waits for the snapshot,
  /// then opens the sheet. With [menu] the list owns the menus and
  /// [onMessageLongPress] is not called; without it a long press and a
  /// secondary click both raise [onMessageLongPress].
  final FlareMessageMenuSource? menu;

  /// A quote was tapped whose message is not in [messages] (the host may load
  /// older history to reach it, then show it with
  /// [FlareMessageListController.scrollToMessage], which takes this same id
  /// back unchanged). A quoted message that is loaded is scrolled into view by
  /// the list itself, without calling this — loaded means some row answers to
  /// the quote's [FlareReplyTarget.messageId], by its own id or by its
  /// [FlareMessageData.serverId].
  final ValueChanged<String>? onLocateMessage;
  final Widget? emptyPlaceholder;

  /// Host content under the newest message, scrolling with the timeline — the contract's `footer` slot,
  /// as on Vue. The typing indicator lives here: it belongs to the conversation, not to the composer, and
  /// a reader scrolled up must not be told someone is typing at a row they are not looking at.
  final Widget? footer;
  final bool showIncomingAvatar;
  final bool showSelfAvatar;
  final bool showGroupSenderName;

  /// Id of the first unread message. The list draws a [FlareUnreadDivider]
  /// above it, counting the messages from others from there on, and starts a
  /// new sender run at it. Keep it fixed while the conversation stays open.
  final String? unreadFromId;

  /// Language tag the date separators follow (`zh-CN`, `en-US`); defaults to
  /// the app's [Localizations] locale, then the platform's.
  final String? locale;

  @override
  State<FlareMessageList> createState() => _FlareMessageListState();
}

/// The host's handle on one [FlareMessageList]: its scroll position
/// ([scroll]) and [scrollToMessage].
///
/// Pass one to [FlareMessageList.controller] and [dispose] it with the state
/// that made it; a list without one makes its own.
///
/// The list shows a quoted message that is loaded by itself and only reports a
/// quote it cannot reach ([FlareMessageList.onLocateMessage]).
/// [scrollToMessage] is the way back from that report: the host reads the
/// history holding the message and asks the list to show it, so the reader
/// taps the quote once.
class FlareMessageListController {
  /// The list's scroll position, for a host that reads or drives it. Made and
  /// released here; the list never takes another.
  final ScrollController scroll = ScrollController();

  /// Row index by every id the rows of the list's last build answer to, so
  /// [scrollToMessage] answers for the rows that are loaded now.
  Map<String, int> _rows = const {};

  /// The list being driven, while one is mounted.
  _FlareMessageListState? _list;

  /// Brings the message [id] into the middle of the list, the way tapping a
  /// quote of a loaded message does: no animation under reduced motion, and
  /// the list stops following the newest message. A row answers both to its
  /// own [FlareMessageData.id] and to the core id it was drawn from
  /// ([FlareMessageData.serverId]), so the id a quote reported
  /// ([FlareMessageList.onLocateMessage]) goes back in unchanged.
  ///
  /// Returns whether the list holds that row. False — and nothing moves —
  /// when the message is not in the loaded window, so a host that has just
  /// read older history can tell "shown" from "not in this conversation";
  /// false too while no list is mounted, before the first build and after the
  /// list is gone.
  bool scrollToMessage(String id) {
    final list = _list;
    final index = _rows[id];
    if (list == null || index == null) return false;
    unawaited(list._scrollToRow(index));
    return true;
  }

  /// The rows of [list]'s latest build, by every id they answer to.
  void _attach(_FlareMessageListState list, Map<String, int> rows) {
    _list = list;
    _rows = rows;
  }

  /// [list] is gone (disposed, or handed another controller): answer false
  /// again rather than scroll a list that is not there.
  void _detach(_FlareMessageListState list) {
    if (!identical(_list, list)) return;
    _list = null;
    _rows = const {};
  }

  /// Releases [scroll]. Call it from the host state's `dispose`.
  void dispose() => scroll.dispose();
}

class _FlareMessageListState extends State<FlareMessageList>
    with SingleTickerProviderStateMixin {
  /// The row a jump landed on wears a mark for one window
  /// (`spec/locate-highlight-vectors.json`). The list owns the clock; the
  /// marked row reads it. One row at a time — restarting the clock moves the
  /// mark, it never adds a second one.
  late final AnimationController _locateClock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: flareLocateHighlightDurationMs),
  );
  late final Animation<double> _locateElapsed = _locateClock.drive(
    Tween<double>(begin: 0, end: flareLocateHighlightDurationMs.toDouble()),
  );
  String? _locatedId;

  String get _loadOlderText =>
      widget.loadOlderText ?? FlareStrings.of(context).messageListLoadOlder;
  String get _emptyText =>
      widget.emptyText ?? FlareStrings.of(context).messageListEmpty;
  final _ownedHandle = FlareMessageListController();

  /// The scroll view runs bottom to top (`reverse`), so offset 0 puts its
  /// center at the bottom edge and a larger offset shows older rows. The
  /// center is the sliver of rows before the pivot, growing upwards from that
  /// edge; the pivot and the rows after it grow downwards from it. (A reversed
  /// view rather than `anchor: 1`: `RenderViewport.getOffsetToReveal` ignores
  /// the anchor, which breaks `ensureVisible` and screen-reader scrolling.) A
  /// global key, so a moved offset can ask for a layout.
  final _centerKey = GlobalKey();
  final _viewportKey = GlobalKey();
  final _rowKeys = <String, GlobalKey>{};

  /// How far above the newest message still counts as reading it.
  static const double _bottomSlop = 80;

  /// Whether the reader is at the newest message, so new messages keep them
  /// there. It follows the reader's scrolling.
  bool _followTail = true;

  /// The newest message when the reader left the bottom: the messages after it
  /// are the ones [FlareScrollToLatest] counts.
  String? _browseTailId;

  /// False while the list moves itself, so its own jump is not read as the
  /// reader scrolling.
  bool _trackScroll = true;

  /// The viewport height of the last layout, to keep a reader's rows in place
  /// when it changes.
  double? _viewportHeight;

  FlareMediaController? _ownMedia;
  bool _onScreen = true;

  /// [FlareMessageList.mediaDownloadStates] for the viewers opened from the
  /// thread (they live in their own routes, outside this list's rebuilds).
  late final ValueNotifier<Map<String, FlareMediaDownloadState>>
  _downloadStates = ValueNotifier(Map.of(widget.mediaDownloadStates));
  bool _downloadStatesQueued = false;

  /// The first row of the lower sliver; null puts every row above the center,
  /// so offset 0 shows the newest message at the bottom.
  String? _pivotId;
  bool _requested = false;
  bool _requestedNewer = false;

  /// The reader asked for the latest messages: the window the host replaces
  /// this one with opens at its newest.
  bool _jumpRequested = false;

  /// The window has been detached since the rows last changed: rows appended
  /// now are a newer page.
  bool _detachedSinceRows = false;

  /// The row a locate took the reader to, until the reader drags: rows that
  /// change meanwhile keep it where the locate put it.
  String? _locatedHoldId;

  /// The window was replaced and the reader has not moved it since: the list
  /// asks for no page by itself (`locateAfterReplace`).
  bool _pagingHeld = false;

  /// The window a fill last asked for: its first and last rows and how far it
  /// overflowed. A page that brings no rows does not ask again.
  String? _fillAskedFor;

  /// Whether the reader is at the bottom (`atBottom`), as told to the host.
  final _bottom = FlareMessageListBottomReport();

  /// Answers not told yet: the host hears them after the frame that decided
  /// them, in order, so it may rebuild in response.
  final List<bool> _bottomPending = [];
  bool _bottomFlushScheduled = false;
  bool _bottomMeasureScheduled = false;

  FlareMessageListController get _handle => widget.controller ?? _ownedHandle;
  ScrollController get _controller => _handle.scroll;

  List<FlareMessageData>? _indexedMessages;
  Map<String, int> _indexById = const {};

  List<FlareMessageData>? _locatableMessages;
  Map<String, int> _locatableById = const {};

  List<FlareMessageData>? _timelineMessages;
  String? _timelineUnreadId;
  String? _timelineUserId;
  int _timelineDependencies = -1;

  /// Bumped when an inherited dependency (the content scope's surfaces)
  /// changes: the surfaces are read again.
  int _dependencies = 0;

  /// The surface of each row, as grouping and the bubbles read it.
  List<FlareMessageSurface> _surfaces = const [];
  List<FlareTimelineItem> _items = const [];

  /// Rows that open a local calendar day.
  Set<int> _dayStarts = const {};
  Set<int> _breaksBefore = const {};
  int _unreadIndex = -1;
  int _unreadCount = 0;

  /// Starts the window on [id]. A second jump inside a running window moves the
  /// mark rather than adding one, which is why the clock is restarted from zero
  /// and the previous row simply stops being the marked one.
  void _markLocated(String id) {
    _announceLocated(id);
    setState(() => _locatedId = id);
    _locateClock.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted && _locatedId == id) setState(() => _locatedId = null);
    });
  }

  /// Messages [next] adds after the newest message of [previous]; none when
  /// that message is gone.
  static int _appendedCount(
    List<FlareMessageData> previous,
    List<FlareMessageData> next,
  ) {
    final newest = previous.lastOrNull?.id;
    if (newest == null) return next.length;
    for (var i = next.length - 1; i >= 0; i--) {
      if (next[i].id == newest) return next.length - 1 - i;
    }
    return 0;
  }

  /// The controller the scroll view was laid out with: during an update that
  /// swaps controllers the new one attaches after this state, and takes the
  /// old position's offset over.
  ScrollController? _laidOutController;

  /// The reader's scrolling decides whether new messages keep them at the
  /// bottom; leaving it starts the count of messages below.
  void _syncFollow(ScrollMetrics metrics) {
    if (!_trackScroll) return;
    // The bottom of a detached window is not the latest message: nothing
    // arrives there to follow.
    final atBottom =
        metrics.pixels <= metrics.minScrollExtent + _bottomSlop &&
        !widget.hasNewer;
    if (atBottom == _followTail) return;
    void apply() {
      if (!mounted) return;
      setState(() {
        _followTail = atBottom;
        _browseTailId = atBottom ? null : widget.messages.lastOrNull?.id;
      });
    }

    // A layout-time notification waits for the frame to finish.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  /// [FlareScrollToLatest]: straight to the newest message, without animation.
  void _goToNewest() {
    _tellBottom(_bottom.wentToLatest());
    setState(() {
      _pivotId = null;
      _locatedHoldId = null;
      _followTail = true;
      _browseTailId = null;
    });
    if (!_controller.hasClients) return;
    _trackScroll = false;
    try {
      _controller.jumpTo(0);
    } finally {
      _trackScroll = true;
    }
  }

  @override
  void initState() {
    super.initState();
    _detachedSinceRows = widget.hasNewer;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dependencies += 1;
    // Tickers stop when another screen covers this one: so does voice.
    final onScreen = TickerMode.valuesOf(context).enabled;
    if (_onScreen && !onScreen) unawaited(_media.stopVoice());
    _onScreen = onScreen;
  }

  @override
  void didUpdateWidget(FlareMessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _laidOutController = (oldWidget.controller ?? _ownedHandle).scroll;
    // A handle the list no longer answers for reports no rows again.
    if (!identical(oldWidget.controller, widget.controller))
      oldWidget.controller?._detach(this);
    if (!identical(oldWidget.mediaController, widget.mediaController)) {
      final previous = oldWidget.mediaController ?? _ownMedia;
      if (previous != null) unawaited(previous.stopVoice());
      if (widget.mediaController != null) {
        _ownMedia?.dispose();
        _ownMedia = null;
      }
    }
    final surviving = widget.messages.map((m) => m.id).toSet();
    if (widget.hasNewer) _detachedSinceRows = true;
    if (oldWidget.conversationId != widget.conversationId) {
      // Another conversation: the voice message playing belonged to the last.
      unawaited(_media.stopVoice());
      _requested = false;
      _requestedNewer = false;
      _jumpRequested = false;
      _locatedHoldId = null;
      _pagingHeld = false;
      _fillAskedFor = null;
      _detachedSinceRows = widget.hasNewer;
      _bottom.anotherConversation();
      _showNewest();
    } else if (_replaced(oldWidget)) {
      // A new window (`windows`), and the latest one the reader asked for is
      // one: it opens at its newest message, wherever the old window was, and
      // nothing of the reader's place in the old one applies. The reader is
      // not at the bottom of a window they did not ask for until they move it.
      _tellBottom(
        _jumpRequested && !widget.hasNewer
            ? _bottom.jumpedToLatest()
            : _bottom.replaced(),
      );
      _jumpRequested = false;
      _locatedHoldId = null;
      _pagingHeld = true;
      _requested = false;
      _requestedNewer = false;
      _detachedSinceRows = widget.hasNewer;
      _showNewest();
      // The bottom of a detached window is not the latest message: nothing
      // arrives there to follow.
      if (widget.hasNewer) {
        _followTail = false;
        _browseTailId = widget.messages.lastOrNull?.id;
      }
    } else if (oldWidget.messages != widget.messages) {
      final wasDetached = _detachedSinceRows;
      _detachedSinceRows = widget.hasNewer;
      final appended = _appendedCount(oldWidget.messages, widget.messages);
      final ownNewest =
          appended > 0 && widget.messages.last.senderId == widget.currentUserId;
      if (flareMessageListNewerPage(
        [for (final m in oldWidget.messages) m.id],
        [for (final m in widget.messages) m.id],
        wasDetached: wasDetached,
      )) {
        // A newer page read into a detached window grows under the reader,
        // who stays on the rows they are reading even when it ends in one of
        // their own messages; what arrives later is counted from its last row.
        _keepReaderInPlace(surviving);
        _followTail = false;
        _browseTailId = widget.messages.last.id;
      } else if (oldWidget.messages.isEmpty || _followTail || ownNewest) {
        // A message of the reader's own takes them to the newest row: the
        // reader arriving there.
        if (ownNewest) _tellBottom(_bottom.wentToLatest());
        _showNewest();
        if (widget.hasNewer) {
          _followTail = false;
          _browseTailId = widget.messages.lastOrNull?.id;
        }
      } else {
        _keepReaderInPlace(surviving);
      }
    }
    // An attached window answers the jump the reader asked for, whatever it
    // brought.
    if (!widget.hasNewer) _jumpRequested = false;
    _rowKeys.removeWhere((id, _) => !surviving.contains(id));
    _publishDownloadStates();
    _openPendingSheet();
    _refreshPointerMenu();
    if (oldWidget.loadingOlder && !widget.loadingOlder ||
        oldWidget.messages.firstOrNull?.id != widget.messages.firstOrNull?.id ||
        oldWidget.olderError != widget.olderError)
      _requested = false;
    if (oldWidget.loadingNewer && !widget.loadingNewer ||
        oldWidget.messages.lastOrNull?.id != widget.messages.lastOrNull?.id ||
        oldWidget.newerError != widget.newerError)
      _requestedNewer = false;
  }

  /// Ids of rows that came on screen this frame, handed to the host's
  /// prefetch together after the frame.
  final Set<String> _prefetchQueue = {};
  bool _prefetchScheduled = false;

  /// A long press that found no snapshot: the sheet opens when the host's
  /// snapshot for this row arrives, if it does soon — for the album picture
  /// the press was on, if any.
  ({String id, DateTime at, int? picture})? _pendingSheet;

  /// The album picture a press is on while it lasts (see
  /// [FlareMediaScope.pressPicture]): the menu that press opens saves or
  /// locates that picture only.
  ({String id, int index})? _pressedPicture;
  static const _pendingSheetWindow = Duration(seconds: 5);

  /// The items of the open pointer menu, and the message it is open for: the
  /// host's snapshot can arrive or change while the menu is open, and the menu
  /// follows it in place (see [_refreshPointerMenu]).
  final ValueNotifier<List<FlareActionItem>> _pointerItems = ValueNotifier(
    const [],
  );
  FlareMessageData? _pointerMessage;

  /// The album picture the open pointer menu acts on, if any.
  int? _pointerPicture;

  /// Whether the open pointer menu has asked the host for its message's
  /// snapshot since it last showed entries: it asks once each time it is left
  /// without one, and not again on every rebuild that still finds none.
  bool _pointerAsked = false;

  /// Opens the sheet a long press asked for once its snapshot is there.
  void _openPendingSheet() {
    final pending = _pendingSheet;
    final menu = widget.menu;
    if (pending == null || menu == null) return;
    if (DateTime.now().difference(pending.at) > _pendingSheetWindow) {
      _pendingSheet = null;
      return;
    }
    final message = widget.messages
        .where((m) => m.id == pending.id)
        .firstOrNull;
    if (message == null) {
      _pendingSheet = null;
      return;
    }
    final availability = menu.availability(message);
    if (availability == null) return;
    _pendingSheet = null;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          _showMenuSheet(menu, message, availability, picture: pending.picture),
        );
      }
    });
  }

  @override
  void dispose() {
    _locateClock.dispose();
    _handle._detach(this);
    _ownedHandle.dispose();
    // Leaving the thread stops its voice message; a host controller outlives
    // the list, the list's own does not.
    final hostMedia = widget.mediaController;
    if (hostMedia != null) unawaited(hostMedia.stopVoice());
    _ownMedia?.dispose();
    _downloadStates.dispose();
    _pointerItems.dispose();
    super.dispose();
  }

  void _requestOlder({bool retry = false}) {
    if (_requested ||
        widget.loadingOlder ||
        !widget.hasOlder ||
        widget.onLoadOlder == null ||
        (!retry && _olderEnd.failed))
      return;
    setState(() => _requested = true);
    widget.onLoadOlder!();
  }

  /// Rows read in below the window grow under the reader, so nothing has to
  /// be anchored first.
  void _requestNewer({bool retry = false}) {
    if (_requestedNewer ||
        widget.loadingNewer ||
        !widget.hasNewer ||
        widget.onLoadNewer == null ||
        (!retry && _newerEnd.failed))
      return;
    setState(() => _requestedNewer = true);
    widget.onLoadNewer!();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    _indexTimeline();
    // The rows a host handle answers for are this build's rows.
    _handle._attach(this, _locatable);
    _measureBottomAfterFrame();
    final pivot = _pivotId == null ? null : _indexes[_pivotId];
    final split = pivot ?? widget.messages.length;
    final before = [for (var i = split - 1; i >= 0; i--) widget.messages[i].id];
    final after = widget.messages.skip(split).map((m) => m.id).toList();
    final newBelow = _newBelow;
    final emptyWindow = widget.messages.isEmpty;
    final olderEdge = flareMessageListEdge(_olderEnd);
    final newerEdge = flareMessageListEdge(_newerEnd);
    final latest = flareMessageListLatestEntry(
      hasNewer: widget.hasNewer,
      handled: widget.onJumpToLatest != null,
      belowCount: newBelow,
    );
    return FlareLocateHighlightScope(
      messageId: _locatedId,
      elapsedMs: _locateElapsed,
      reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      child: FlareMediaScope(
        controller: _media,
        downloadStates: _downloadStates,
        pressPicture: (id, index) =>
            _pressedPicture = index == null ? null : (id: id, index: index),
        child: FlareImageGalleryScope(
          items: _gallery(),
          download: widget.onMediaDownload == null
              ? null
              : _downloadGalleryPicture,
          reveal: widget.onMediaReveal == null ? null : _revealGalleryPicture,
          downloadStateOf: _galleryPictureState,
          // The chat canvas the four kits share (Vue
          // `--flare-component-chat-window-bg`): the incoming bubble is drawn by
          // its fill against this surface, so it has to be the one the bubble's
          // colour was chosen for.
          child: ColoredBox(
            color: colors.bgPrimary,
            child: Column(
              children: [
                if (olderEdge.visible && !emptyWindow)
                  _endBand(
                    olderEdge,
                    error: widget.olderError,
                    label: _loadOlderText,
                    requested: _requested,
                    load: () => _requestOlder(retry: true),
                    colors: colors,
                  ),
                Expanded(
                  child: widget.messages.isEmpty
                      ? Center(child: _emptyWindow())
                      : Stack(
                          children: [
                            Positioned.fill(
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: FlareSizes
                                        .messageTimelineContentMaxWidth,
                                  ),
                                  child: NotificationListener<Notification>(
                                    onNotification: (n) {
                                      // Content that grew or shrank without a
                                      // scroll moves the end of the timeline.
                                      if (n is ScrollMetricsNotification) {
                                        if (n.depth == 0) {
                                          _measureBottom(n.metrics);
                                          _fill(n.metrics);
                                        }
                                        return false;
                                      }
                                      if (n is! ScrollNotification ||
                                          n.depth != 0)
                                        return false;
                                      // The reader's own drag: the place is
                                      // theirs again, not the located row's.
                                      if (n is ScrollStartNotification &&
                                          n.dragDetails != null) {
                                        _locatedHoldId = null;
                                        _pagingHeld = false;
                                      }
                                      // The reader scrolling the list (a drag or
                                      // a wheel) ends a hold on the answer.
                                      if (n is UserScrollNotification &&
                                          n.direction != ScrollDirection.idle) {
                                        _pagingHeld = false;
                                        _tellBottom(_bottom.readerMoved());
                                      }
                                      if (n is ScrollUpdateNotification) {
                                        if (n.dragDetails != null)
                                          _askForPages(n.metrics);
                                        _syncFollow(n.metrics);
                                        _measureBottom(n.metrics);
                                      } else if (n is ScrollEndNotification) {
                                        _syncFollow(n.metrics);
                                        _measureBottom(n.metrics);
                                      }
                                      return false;
                                    },
                                    child: LayoutBuilder(
                                      builder: (context, constraints) {
                                        final height = constraints.maxHeight;
                                        final previous = _viewportHeight;
                                        _viewportHeight = height;
                                        // The center is at the bottom, so a reader at
                                        // the newest message stays there by itself; a
                                        // reader who scrolled up keeps the top rows.
                                        if (previous != null &&
                                            previous != height &&
                                            !_followTail &&
                                            _controller.hasClients &&
                                            _controller.position.hasPixels) {
                                          _controller.position.correctBy(
                                            previous - height,
                                          );
                                        }
                                        final footerOffset =
                                            widget.footer == null ? 0 : 1;
                                        return CustomScrollView(
                                          key: _viewportKey,
                                          controller: _controller,
                                          reverse: true,
                                          center: _centerKey,
                                          slivers: [
                                            // The pivot and newer rows, below the
                                            // center: they grow downwards, so rows
                                            // added here never shift the rows above.
                                            SliverList(
                                              delegate:
                                                  SliverChildBuilderDelegate(
                                                    (context, i) =>
                                                        _message(split + i),
                                                    childCount: after.length,
                                                    findChildIndexCallback:
                                                        (key) {
                                                          final i = after.indexOf(
                                                            (key
                                                                    as ValueKey<
                                                                      String
                                                                    >)
                                                                .value,
                                                          );
                                                          return i < 0
                                                              ? null
                                                              : i;
                                                        },
                                                  ),
                                            ),
                                            // Older rows grow upwards from the
                                            // center: their measured heights never
                                            // shift the rows below them.
                                            //
                                            // The `footer` slot is item 0 of this sliver rather than a
                                            // sliver of its own: everything before the centre sits at a
                                            // negative scroll offset, which this viewport is anchored past,
                                            // so a footer put there is laid out and never seen. Item 0 of
                                            // the centre is the bottom-most row, which is where "under the
                                            // newest message" actually is.
                                            SliverList(
                                              key: _centerKey,
                                              delegate: SliverChildBuilderDelegate(
                                                (context, i) =>
                                                    footerOffset == 1 && i == 0
                                                    ? widget.footer!
                                                    : _message(
                                                        split -
                                                            1 -
                                                            (i - footerOffset),
                                                      ),
                                                childCount:
                                                    before.length +
                                                    footerOffset,
                                                findChildIndexCallback: (key) {
                                                  final i = before.indexOf(
                                                    (key as ValueKey<String>)
                                                        .value,
                                                  );
                                                  return i < 0
                                                      ? null
                                                      : i + footerOffset;
                                                },
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (latest.shown)
                              PositionedDirectional(
                                end: FlareSizes.spacingMd,
                                bottom: FlareSizes.spacingMd,
                                child: FlareScrollToLatest(
                                  count: latest.count,
                                  onTap: () => _onLatestKey(latest.action),
                                ),
                              ),
                          ],
                        ),
                ),
                if (newerEdge.visible && !emptyWindow)
                  _endBand(
                    newerEdge,
                    error: widget.newerError,
                    label: FlareStrings.of(context).messageListLoadNewer,
                    requested: _requestedNewer,
                    load: () => _requestNewer(retry: true),
                    colors: colors,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<FlareImageGalleryItem>? _galleryItems;
  List<FlareMessageData>? _galleryMessages;
}
