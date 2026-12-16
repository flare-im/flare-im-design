import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../tokens/flare_strings.dart';

/// Where the IM connection stands: the core SDK's `connection://status` phase
/// (Vue `FlareConnectionPhase`).
enum FlareConnectionPhase {
  idle,
  connecting,
  syncing,
  online,
  switching,
  reconnecting,
  waitingForNetwork,
  serviceUnavailable,
  actionRequired,
}

/// The line's quality while online. Neither value shows anything.
enum FlareConnectionQuality { good, poor }

/// Why the core stopped and waits for the user (actionRequired): the four
/// reasons the notice words.
enum FlareConnectionActionReason {
  kicked,
  expired,
  upgradeRequired,
  appUnavailable;

  /// The reason named [wire]; null for a missing or unknown one.
  static FlareConnectionActionReason? parse(String? wire) {
    for (final reason in values) {
      if (reason.name == wire) return reason;
    }
    return null;
  }
}

/// The core SDK's connection status as the host receives it from
/// `connection://status`.
@immutable
class FlareConnectionStatus {
  const FlareConnectionStatus({
    required this.phase,
    this.quality,
    this.progress,
    this.nextRetryAt,
    this.attempt,
    this.reason,
    this.developmentMode = false,
  });

  final FlareConnectionPhase phase;

  /// online: the line's quality.
  final FlareConnectionQuality? quality;

  /// The SDK's sync progress. The notice never displays it.
  final double? progress;

  /// When the next round starts, epoch milliseconds on the device clock. Not
  /// shown (the diagnostics page's).
  final int? nextRetryAt;

  /// Which round of the current recovery this is: a reconnecting status at
  /// [FlareConnectionNoticeTracker.unstableStripAttempt] or more raises the
  /// strip.
  final int? attempt;

  /// The engine's reason as it arrives: actionRequired carries kicked,
  /// expired, upgradeRequired or appUnavailable, switching carries failure,
  /// drain, failback, manual or manifest, serviceUnavailable carries
  /// overloaded or unavailable, reconnecting carries transportUnavailable.
  /// Any string is accepted; only the four actionRequired reasons are worded
  /// ([actionReason]), and no reason moves a status to another tier.
  final String? reason;

  /// actionRequired: why, as the notice words it. A missing or unknown reason
  /// reads as expired.
  FlareConnectionActionReason? get actionReason =>
      FlareConnectionActionReason.parse(reason);

  /// The SDK runs on development endpoints: the notice wears a 开发模式
  /// badge in every phase.
  final bool developmentMode;

  @override
  bool operator ==(Object other) =>
      other is FlareConnectionStatus &&
      other.phase == phase &&
      other.quality == quality &&
      other.progress == progress &&
      other.nextRetryAt == nextRetryAt &&
      other.attempt == attempt &&
      other.reason == reason &&
      other.developmentMode == developmentMode;

  @override
  int get hashCode => Object.hash(
    phase,
    quality,
    progress,
    nextRetryAt,
    attempt,
    reason,
    developmentMode,
  );
}

/// What the title slot says (L1): connecting, waiting for the network,
/// catching up.
enum FlareConnectionLabelText { connecting, waitingForNetwork, syncing }

/// What a visible connection strip says (L2, L3).
enum FlareConnectionNoticeText {
  waitingForNetwork,
  reconnecting,
  serviceUnavailable,
  kicked,
  expired,
  upgradeRequired,
  appUnavailable,
}

/// How a visible strip reads (Vue `FlareConnectionNoticeTone`): every state
/// that recovers on its own is the calm grey strip; only a state that needs
/// the person (actionRequired) is danger.
enum FlareConnectionNoticeTone { neutral, danger }

/// The action a visible strip offers; the host performs it.
enum FlareConnectionNoticeAction { retry, signIn, update, diagnose }

/// What the connection notice shows at one moment: the title slot's [label]
/// and the strip.
@immutable
class FlareConnectionNoticeModel {
  const FlareConnectionNoticeModel({
    this.label,
    this.visible = false,
    this.text,
    this.tone,
    this.action,
    this.badge = false,
  });

  static const hidden = FlareConnectionNoticeModel();

  /// L1: the title slot's words; null while it is quiet.
  final FlareConnectionLabelText? label;

  /// The strip (L2, L3) is up.
  final bool visible;
  final FlareConnectionNoticeText? text;
  final FlareConnectionNoticeTone? tone;
  final FlareConnectionNoticeAction? action;

  /// Draw the development mode badge.
  final bool badge;

  /// The title slot's words in [strings]; null while it is quiet.
  String? labelText(FlareStrings strings) => switch (label) {
    FlareConnectionLabelText.connecting => strings.connectionConnecting,
    FlareConnectionLabelText.waitingForNetwork => strings.connectionWaiting,
    FlareConnectionLabelText.syncing => strings.connectionSyncing,
    null => null,
  };

  /// What the strip says in [strings]; null while it is down.
  String? message(FlareStrings strings) => switch (text) {
    FlareConnectionNoticeText.waitingForNetwork =>
      strings.connectionWaitingForNetwork,
    FlareConnectionNoticeText.reconnecting => strings.connectionReconnecting,
    FlareConnectionNoticeText.serviceUnavailable =>
      strings.connectionServiceUnavailable,
    FlareConnectionNoticeText.kicked => strings.connectionKicked,
    FlareConnectionNoticeText.expired => strings.connectionExpired,
    FlareConnectionNoticeText.upgradeRequired =>
      strings.connectionUpgradeRequired,
    FlareConnectionNoticeText.appUnavailable =>
      strings.connectionAppUnavailable,
    null => null,
  };

  @override
  bool operator ==(Object other) =>
      other is FlareConnectionNoticeModel &&
      other.label == label &&
      other.visible == visible &&
      other.text == text &&
      other.tone == tone &&
      other.action == action &&
      other.badge == badge;

  @override
  int get hashCode => Object.hash(label, visible, text, tone, action, badge);
}

/// The action's label in [strings].
String flareConnectionActionLabel(
  FlareConnectionNoticeAction action,
  FlareStrings strings,
) => switch (action) {
  FlareConnectionNoticeAction.retry => strings.connectionRetry,
  FlareConnectionNoticeAction.signIn => strings.connectionSignIn,
  FlareConnectionNoticeAction.update => strings.connectionUpdate,
  FlareConnectionNoticeAction.diagnose => strings.connectionDiagnose,
};

typedef _Strip = ({
  FlareConnectionNoticeText text,
  FlareConnectionNoticeTone tone,
  FlareConnectionNoticeAction? action,
});

enum _Span { outage, catchUp }

const _outage = {
  FlareConnectionPhase.connecting,
  FlareConnectionPhase.switching,
  FlareConnectionPhase.reconnecting,
  FlareConnectionPhase.waitingForNetwork,
  FlareConnectionPhase.serviceUnavailable,
};

_Span? _spanOf(FlareConnectionPhase? phase) =>
    phase == FlareConnectionPhase.syncing
    ? _Span.catchUp
    : _outage.contains(phase)
    ? _Span.outage
    : null;

/// Tracks the connection status over time and answers what the notice shows,
/// the same as the Vue, SwiftUI and Compose kits
/// (`spec/connection-notice-vectors.json`), in levels:
///
/// - L0: a drop that heals within [labelDelayMs] shows nothing; online shows
///   nothing whatever its quality;
/// - L1: an outage or a catch-up that lasts [labelDelayMs] puts a label in the
///   title slot ([FlareConnectionLabel]), kept at least [labelMinShownMs];
/// - L2: a strip at the top of the conversation list once the network has been
///   gone [offlineStripDelayMs], once [unstableStripAttempt] rounds have failed
///   on a working network (with retry), or at once when the server reports
///   itself down (with diagnose); once up it stays until the outage ends;
/// - L3: actionRequired, a danger strip at once with the way back.
class FlareConnectionNoticeTracker {
  static const labelDelayMs = 2000;
  static const labelMinShownMs = 1000;
  static const offlineStripDelayMs = 5000;
  static const unstableStripAttempt = 2;

  FlareConnectionStatus? _status;
  int _spanSince = 0;
  bool _labelCarried = false;
  int? _labelSince;
  FlareConnectionLabelText? _heldLabel;
  int? _holdUntil;
  _Strip? _carriedStrip;

  /// A status arrived at [nowMs]. The same phase again replaces its fields
  /// without restarting any clock.
  void observe(FlareConnectionStatus status, int nowMs) {
    final previous = _status;
    if (previous == null || previous.phase != status.phase) {
      final outgoing = present(nowMs);
      _labelSince = outgoing.label == null
          ? null
          : _labelSince ?? _spanSince + labelDelayMs;
      final span = _spanOf(status.phase);
      if (span != _spanOf(previous?.phase)) {
        _spanSince = nowMs;
        _labelCarried = span != null && outgoing.label != null;
      }
      // Only an outage's own strip carries on; a danger strip never outlives
      // its actionRequired.
      final fromOutage = previous != null && _outage.contains(previous.phase);
      _carriedStrip = outgoing.visible && fromOutage
          ? (
              text: outgoing.text!,
              tone: outgoing.tone!,
              action: outgoing.action,
            )
          : null;
      final hold =
          status.phase == FlareConnectionPhase.online && outgoing.label != null;
      _heldLabel = hold ? outgoing.label : null;
      _holdUntil = hold ? _labelSince! + labelMinShownMs : null;
    }
    _status = status;
  }

  /// What the notice shows at [nowMs].
  FlareConnectionNoticeModel present(int nowMs) {
    final status = _status;
    if (status == null) return FlareConnectionNoticeModel.hidden;
    final strip = _strip(status, nowMs);
    return FlareConnectionNoticeModel(
      label: _label(status, nowMs),
      visible: strip != null,
      text: strip?.text,
      tone: strip?.tone,
      action: strip?.action,
      badge: status.developmentMode,
    );
  }

  /// The next moment the presentation can change without a new status; null
  /// when it cannot.
  int? nextChangeAt(int nowMs) {
    final status = _status;
    if (status == null) return null;
    final candidates = <int>[];
    final labelAt = _spanSince + labelDelayMs;
    if (_spanOf(status.phase) != null && !_labelCarried && nowMs < labelAt) {
      candidates.add(labelAt);
    }
    final offlineAt = _spanSince + offlineStripDelayMs;
    if (status.phase == FlareConnectionPhase.waitingForNetwork &&
        nowMs < offlineAt) {
      candidates.add(offlineAt);
    }
    final hold = _holdUntil;
    if (hold != null && nowMs < hold) candidates.add(hold);
    return candidates.isEmpty ? null : candidates.reduce(math.min);
  }

  FlareConnectionLabelText? _label(FlareConnectionStatus status, int nowMs) {
    if (_spanOf(status.phase) != null) {
      if (!_labelCarried && nowMs - _spanSince < labelDelayMs) return null;
      return switch (status.phase) {
        FlareConnectionPhase.syncing => FlareConnectionLabelText.syncing,
        FlareConnectionPhase.waitingForNetwork =>
          FlareConnectionLabelText.waitingForNetwork,
        _ => FlareConnectionLabelText.connecting,
      };
    }
    final hold = _holdUntil;
    return hold != null && nowMs < hold ? _heldLabel : null;
  }

  _Strip? _strip(FlareConnectionStatus status, int nowMs) {
    switch (status.phase) {
      case FlareConnectionPhase.waitingForNetwork
          when nowMs - _spanSince >= offlineStripDelayMs:
        return (
          text: FlareConnectionNoticeText.waitingForNetwork,
          tone: FlareConnectionNoticeTone.neutral,
          action: null,
        );
      case FlareConnectionPhase.reconnecting
          when (status.attempt ?? 0) >= unstableStripAttempt:
        return (
          text: FlareConnectionNoticeText.reconnecting,
          tone: FlareConnectionNoticeTone.neutral,
          action: FlareConnectionNoticeAction.retry,
        );
      case FlareConnectionPhase.serviceUnavailable:
        return (
          text: FlareConnectionNoticeText.serviceUnavailable,
          tone: FlareConnectionNoticeTone.neutral,
          action: FlareConnectionNoticeAction.diagnose,
        );
      case FlareConnectionPhase.actionRequired:
        final reason =
            status.actionReason ?? FlareConnectionActionReason.expired;
        return (
          text: switch (reason) {
            FlareConnectionActionReason.kicked =>
              FlareConnectionNoticeText.kicked,
            FlareConnectionActionReason.expired =>
              FlareConnectionNoticeText.expired,
            FlareConnectionActionReason.upgradeRequired =>
              FlareConnectionNoticeText.upgradeRequired,
            FlareConnectionActionReason.appUnavailable =>
              FlareConnectionNoticeText.appUnavailable,
          },
          tone: FlareConnectionNoticeTone.danger,
          action: switch (reason) {
            FlareConnectionActionReason.kicked ||
            FlareConnectionActionReason.expired =>
              FlareConnectionNoticeAction.signIn,
            FlareConnectionActionReason.upgradeRequired =>
              FlareConnectionNoticeAction.update,
            FlareConnectionActionReason.appUnavailable => null,
          },
        );
      default:
        break;
    }
    return _outage.contains(status.phase) ? _carriedStrip : null;
  }
}
