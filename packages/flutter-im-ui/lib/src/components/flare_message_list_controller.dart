part of 'flare_message_list.dart';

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

  /// Changes when the reader takes over, leaves, or asks for another row.
  /// A host awaiting history can discard a result for an earlier revision.
  int get locateRevision => _locateRevision;
  int _locateRevision = 0;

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
    _locateRevision++;
    final list = _list;
    final index = _rows[id];
    if (list == null || index == null || !list._canLocate(id)) return false;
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
    _locateRevision++;
    _list = null;
    _rows = const {};
  }

  /// Releases [scroll]. Call it from the host state's `dispose`.
  void dispose() => scroll.dispose();
}
