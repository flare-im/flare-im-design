import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/connection_notice.dart';

/// Feeds a widget's connection status to a [FlareConnectionNoticeTracker] and
/// rebuilds when what it presents changes, waking at
/// [FlareConnectionNoticeTracker.nextChangeAt]. Shared by
/// [FlareConnectionNotice] (the strip) and [FlareConnectionLabel] (the title
/// slot).
mixin FlareConnectionFollower<T extends StatefulWidget> on State<T> {
  final _tracker = FlareConnectionNoticeTracker();
  FlareConnectionNoticeModel _model = FlareConnectionNoticeModel.hidden;
  Timer? _wake;

  /// The latest `connection://status`; null before the SDK has reported one.
  FlareConnectionStatus? get connectionStatus;

  /// What the notice shows now.
  FlareConnectionNoticeModel get connectionModel => _model;

  /// The clock the trackers read, epoch milliseconds; a widget test points it
  /// at the test binding's fake clock.
  @visibleForTesting
  static int Function() debugNow = () => DateTime.now().millisecondsSinceEpoch;

  static int _now() => debugNow();

  @override
  void initState() {
    super.initState();
    _observe();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _observe();
  }

  @override
  void dispose() {
    _wake?.cancel();
    super.dispose();
  }

  FlareConnectionStatus? _observed;
  bool _started = false;

  void _observe() {
    final status = connectionStatus;
    if (_started && status == _observed) return;
    _started = true;
    _observed = status;
    _tracker.observe(
      status ?? const FlareConnectionStatus(phase: FlareConnectionPhase.idle),
      _now(),
    );
    _refresh(rebuild: false);
  }

  void _refresh({bool rebuild = true}) {
    _wake?.cancel();
    _wake = null;
    final now = _now();
    final next = _tracker.present(now);
    if (next != _model) {
      if (rebuild) {
        setState(() => _model = next);
      } else {
        _model = next;
      }
    }
    final at = _tracker.nextChangeAt(now);
    if (at != null) {
      _wake = Timer(Duration(milliseconds: at - now < 0 ? 0 : at - now), () {
        if (mounted) _refresh();
      });
    }
  }
}
