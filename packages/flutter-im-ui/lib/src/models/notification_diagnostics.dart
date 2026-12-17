import 'package:flutter/foundation.dart';

import '../components/flare_status_banner.dart' show FlareStatusTone;
import '../tokens/flare_strings.dart';

/// One check of `diagnostics.reach`, as the engine decided it. Every field is
/// a string from a fixed set, so a check a newer engine adds stays hidden here.
@immutable
class FlareReachCheck {
  const FlareReachCheck({
    required this.id,
    required this.status,
    this.value,
    this.action,
  });

  /// notifications, push, residentLink, batteryOptimization, standbyBucket,
  /// lastExit, autoStart or link.
  final String id;

  /// ok, advice, warn or fail.
  final String status;

  /// What the check found (`ready`, `off`, `restricted`, ...); its words.
  final String? value;

  /// What would fix it, as an action id the host maps to the platform.
  final String? action;
}

/// What `diagnostics.reach` returns, as far as the page reads it.
@immutable
class FlareReachDiagnosis {
  const FlareReachDiagnosis({
    required this.status,
    required this.level,
    this.checks = const [],
    this.lastAlertAtMs,
    this.catchUpAlerts = 0,
  });

  /// The worst check: ok, advice, warn or fail.
  final String status;

  /// Who brings new messages: push, link, periodic or foreground.
  final String level;

  /// In the engine's order, worst first.
  final List<FlareReachCheck> checks;

  /// The last system notification since the process started.
  final int? lastAlertAtMs;

  /// Catch-up alerts shown since the process started.
  final int catchUpAlerts;
}

/// Who brings new messages, as the banner says it.
enum FlareNotificationDiagnosticsLevel { push, link, periodic, foreground }

/// A row's words: by id and value, by id and status, or by status alone.
enum FlareNotificationDiagnosticsText {
  notificationsOk,
  notificationsNotAsked,
  notificationsDenied,
  pushReady,
  pushNotEnabled,
  pushUnavailable,
  pushPending,
  residentLinkRunning,
  residentLinkPausedForPowerSaver,
  residentLinkNotNeeded,
  residentLinkForbidden,
  residentLinkOff,
  residentLinkNotRunning,
  batteryRestricted,
  batteryExempt,
  batteryOptimized,
  standbyActive,
  standbyWorkingSet,
  standbyFrequent,
  standbyRare,
  standbyRestricted,
  lastExitUserRequested,
  lastExitLowMemory,
  autoStartAdvice,
  linkOnline,
  connectionSyncing,
  connectionConnecting,
  connectionReconnecting,
  connectionWaitingForNetwork,
  connectionServiceUnavailable,
  linkActionRequired,
  statusOk,
  statusAdvice,
  statusWarn,
  statusFail,
}

/// One drawn row.
@immutable
class FlareNotificationDiagnosticsRow {
  const FlareNotificationDiagnosticsRow({
    required this.id,
    required this.status,
    required this.tone,
    required this.text,
    this.action,
  });

  final String id;
  final String status;
  final FlareStatusTone tone;
  final FlareNotificationDiagnosticsText text;

  /// Null unless the kit knows the action and the host handles it.
  final String? action;
}

/// What the page shows for one diagnosis.
@immutable
class FlareNotificationDiagnosticsModel {
  const FlareNotificationDiagnosticsModel({
    required this.tone,
    required this.level,
    required this.rows,
  });

  final FlareStatusTone tone;
  final FlareNotificationDiagnosticsLevel level;
  final List<FlareNotificationDiagnosticsRow> rows;
}

/// The check ids the kit has words for, in the engine's table order.
const flareReachCheckIds = {
  'notifications',
  'push',
  'residentLink',
  'batteryOptimization',
  'standbyBucket',
  'lastExit',
  'autoStart',
  'link',
};

/// The action ids the kit can label.
const flareReachActions = {
  'requestNotificationPermission',
  'openNotificationSettings',
  'requestBatteryExemption',
  'openBatterySettings',
  'openAutoStartSettings',
  'enableResidentLink',
  'openConnectionDiagnostics',
};

const _valueTexts = {
  'push.ready': FlareNotificationDiagnosticsText.pushReady,
  'push.notEnabled': FlareNotificationDiagnosticsText.pushNotEnabled,
  'push.unavailable': FlareNotificationDiagnosticsText.pushUnavailable,
  'push.pending': FlareNotificationDiagnosticsText.pushPending,
  'residentLink.running': FlareNotificationDiagnosticsText.residentLinkRunning,
  'residentLink.pausedForPowerSaver':
      FlareNotificationDiagnosticsText.residentLinkPausedForPowerSaver,
  'residentLink.notNeeded':
      FlareNotificationDiagnosticsText.residentLinkNotNeeded,
  'residentLink.forbidden':
      FlareNotificationDiagnosticsText.residentLinkForbidden,
  'residentLink.off': FlareNotificationDiagnosticsText.residentLinkOff,
  'residentLink.notRunning':
      FlareNotificationDiagnosticsText.residentLinkNotRunning,
  'batteryOptimization.restricted':
      FlareNotificationDiagnosticsText.batteryRestricted,
  'batteryOptimization.exempt': FlareNotificationDiagnosticsText.batteryExempt,
  'batteryOptimization.optimized':
      FlareNotificationDiagnosticsText.batteryOptimized,
  'standbyBucket.active': FlareNotificationDiagnosticsText.standbyActive,
  'standbyBucket.workingSet':
      FlareNotificationDiagnosticsText.standbyWorkingSet,
  'standbyBucket.frequent': FlareNotificationDiagnosticsText.standbyFrequent,
  'standbyBucket.rare': FlareNotificationDiagnosticsText.standbyRare,
  'standbyBucket.restricted':
      FlareNotificationDiagnosticsText.standbyRestricted,
  'lastExit.userRequested':
      FlareNotificationDiagnosticsText.lastExitUserRequested,
  'lastExit.lowMemory': FlareNotificationDiagnosticsText.lastExitLowMemory,
  'link.online': FlareNotificationDiagnosticsText.linkOnline,
  'link.syncing': FlareNotificationDiagnosticsText.connectionSyncing,
  'link.connecting': FlareNotificationDiagnosticsText.connectionConnecting,
  'link.switching': FlareNotificationDiagnosticsText.connectionConnecting,
  'link.reconnecting': FlareNotificationDiagnosticsText.connectionReconnecting,
  'link.waitingForNetwork':
      FlareNotificationDiagnosticsText.connectionWaitingForNetwork,
  'link.serviceUnavailable':
      FlareNotificationDiagnosticsText.connectionServiceUnavailable,
  'link.actionRequired': FlareNotificationDiagnosticsText.linkActionRequired,
};

const _statusTexts = {
  'notifications.ok': FlareNotificationDiagnosticsText.notificationsOk,
  'notifications.warn': FlareNotificationDiagnosticsText.notificationsNotAsked,
  'notifications.fail': FlareNotificationDiagnosticsText.notificationsDenied,
  'autoStart.advice': FlareNotificationDiagnosticsText.autoStartAdvice,
};

const _genericTexts = {
  'ok': FlareNotificationDiagnosticsText.statusOk,
  'advice': FlareNotificationDiagnosticsText.statusAdvice,
  'warn': FlareNotificationDiagnosticsText.statusWarn,
  'fail': FlareNotificationDiagnosticsText.statusFail,
};

/// The tone of a check status; null when the kit does not know it.
FlareStatusTone? flareReachStatusTone(String? status) => switch (status) {
  'ok' => FlareStatusTone.success,
  'advice' => FlareStatusTone.info,
  'warn' => FlareStatusTone.warning,
  'fail' => FlareStatusTone.danger,
  _ => null,
};

/// The registry icon of a check status, so a row does not say it by colour
/// alone.
String flareReachStatusIcon(String status) => switch (status) {
  'ok' => 'success',
  'advice' => 'info',
  'warn' => 'warning',
  _ => 'error',
};

/// The banner's level; an unknown one reads foreground.
FlareNotificationDiagnosticsLevel flareReachLevel(String? level) =>
    switch (level) {
      'push' => FlareNotificationDiagnosticsLevel.push,
      'link' => FlareNotificationDiagnosticsLevel.link,
      'periodic' => FlareNotificationDiagnosticsLevel.periodic,
      _ => FlareNotificationDiagnosticsLevel.foreground,
    };

/// A known check's words; [status] must be a known status.
FlareNotificationDiagnosticsText flareReachCheckText(
  String id,
  String status,
  String? value,
) =>
    _valueTexts['$id.$value'] ??
    _statusTexts['$id.$status'] ??
    _genericTexts[status]!;

/// What the page shows. [actions] are the action ids the host handles. Rules:
/// `spec/notification-diagnostics-vectors.json`, run by the Vue and Flutter
/// kits.
FlareNotificationDiagnosticsModel flareNotificationDiagnostics(
  FlareReachDiagnosis diagnosis,
  Set<String> actions,
) => FlareNotificationDiagnosticsModel(
  tone: flareReachStatusTone(diagnosis.status) ?? FlareStatusTone.neutral,
  level: flareReachLevel(diagnosis.level),
  rows: [
    for (final check in diagnosis.checks)
      if (flareReachCheckIds.contains(check.id))
        if (flareReachStatusTone(check.status) case final tone?)
          FlareNotificationDiagnosticsRow(
            id: check.id,
            status: check.status,
            tone: tone,
            text: flareReachCheckText(check.id, check.status, check.value),
            action:
                flareReachActions.contains(check.action) &&
                    actions.contains(check.action)
                ? check.action
                : null,
          ),
  ],
);

/// The banner's words for a level.
String flareNotificationDiagnosticsLevelLabel(
  FlareNotificationDiagnosticsLevel level,
  FlareStrings strings,
) => switch (level) {
  FlareNotificationDiagnosticsLevel.push =>
    strings.notificationDiagnosticsLevelPush,
  FlareNotificationDiagnosticsLevel.link =>
    strings.notificationDiagnosticsLevelLink,
  FlareNotificationDiagnosticsLevel.periodic =>
    strings.notificationDiagnosticsLevelPeriodic,
  FlareNotificationDiagnosticsLevel.foreground =>
    strings.notificationDiagnosticsLevelForeground,
};

/// A known check id's row title.
String flareReachCheckTitle(String id, FlareStrings strings) => switch (id) {
  'notifications' => strings.notificationDiagnosticsNotifications,
  'push' => strings.notificationDiagnosticsPush,
  'residentLink' => strings.notificationDiagnosticsResidentLink,
  'batteryOptimization' => strings.notificationDiagnosticsBatteryOptimization,
  'standbyBucket' => strings.notificationDiagnosticsStandbyBucket,
  'lastExit' => strings.notificationDiagnosticsLastExit,
  'autoStart' => strings.notificationDiagnosticsAutoStart,
  _ => strings.notificationDiagnosticsLink,
};

/// A known action's words at the end of its row.
String flareReachActionLabel(String action, FlareStrings strings) =>
    switch (action) {
      'requestNotificationPermission' =>
        strings.notificationDiagnosticsRequestNotificationPermission,
      'openNotificationSettings' =>
        strings.notificationDiagnosticsOpenNotificationSettings,
      'requestBatteryExemption' =>
        strings.notificationDiagnosticsRequestBatteryExemption,
      'openBatterySettings' =>
        strings.notificationDiagnosticsOpenBatterySettings,
      'openAutoStartSettings' =>
        strings.notificationDiagnosticsOpenAutoStartSettings,
      'enableResidentLink' => strings.notificationDiagnosticsEnableResidentLink,
      _ => strings.notificationDiagnosticsOpenConnectionDiagnostics,
    };

/// A row's words.
String flareNotificationDiagnosticsTextLabel(
  FlareNotificationDiagnosticsText text,
  FlareStrings strings,
) => switch (text) {
  FlareNotificationDiagnosticsText.notificationsOk =>
    strings.notificationDiagnosticsNotificationsOk,
  FlareNotificationDiagnosticsText.notificationsNotAsked =>
    strings.notificationDiagnosticsNotificationsNotAsked,
  FlareNotificationDiagnosticsText.notificationsDenied =>
    strings.notificationDiagnosticsNotificationsDenied,
  FlareNotificationDiagnosticsText.pushReady =>
    strings.notificationDiagnosticsPushReady,
  FlareNotificationDiagnosticsText.pushNotEnabled =>
    strings.notificationDiagnosticsPushNotEnabled,
  FlareNotificationDiagnosticsText.pushUnavailable =>
    strings.notificationDiagnosticsPushUnavailable,
  FlareNotificationDiagnosticsText.pushPending =>
    strings.notificationDiagnosticsPushPending,
  FlareNotificationDiagnosticsText.residentLinkRunning =>
    strings.notificationDiagnosticsResidentLinkRunning,
  FlareNotificationDiagnosticsText.residentLinkPausedForPowerSaver =>
    strings.notificationDiagnosticsResidentLinkPausedForPowerSaver,
  FlareNotificationDiagnosticsText.residentLinkNotNeeded =>
    strings.notificationDiagnosticsResidentLinkNotNeeded,
  FlareNotificationDiagnosticsText.residentLinkForbidden =>
    strings.notificationDiagnosticsResidentLinkForbidden,
  FlareNotificationDiagnosticsText.residentLinkOff =>
    strings.notificationDiagnosticsResidentLinkOff,
  FlareNotificationDiagnosticsText.residentLinkNotRunning =>
    strings.notificationDiagnosticsResidentLinkNotRunning,
  FlareNotificationDiagnosticsText.batteryRestricted =>
    strings.notificationDiagnosticsBatteryRestricted,
  FlareNotificationDiagnosticsText.batteryExempt =>
    strings.notificationDiagnosticsBatteryExempt,
  FlareNotificationDiagnosticsText.batteryOptimized =>
    strings.notificationDiagnosticsBatteryOptimized,
  FlareNotificationDiagnosticsText.standbyActive =>
    strings.notificationDiagnosticsStandbyActive,
  FlareNotificationDiagnosticsText.standbyWorkingSet =>
    strings.notificationDiagnosticsStandbyWorkingSet,
  FlareNotificationDiagnosticsText.standbyFrequent =>
    strings.notificationDiagnosticsStandbyFrequent,
  FlareNotificationDiagnosticsText.standbyRare =>
    strings.notificationDiagnosticsStandbyRare,
  FlareNotificationDiagnosticsText.standbyRestricted =>
    strings.notificationDiagnosticsStandbyRestricted,
  FlareNotificationDiagnosticsText.lastExitUserRequested =>
    strings.notificationDiagnosticsLastExitUserRequested,
  FlareNotificationDiagnosticsText.lastExitLowMemory =>
    strings.notificationDiagnosticsLastExitLowMemory,
  FlareNotificationDiagnosticsText.autoStartAdvice =>
    strings.notificationDiagnosticsAutoStartAdvice,
  FlareNotificationDiagnosticsText.linkOnline =>
    strings.notificationDiagnosticsLinkOnline,
  FlareNotificationDiagnosticsText.connectionSyncing =>
    strings.connectionSyncing,
  FlareNotificationDiagnosticsText.connectionConnecting =>
    strings.connectionConnecting,
  FlareNotificationDiagnosticsText.connectionReconnecting =>
    strings.connectionReconnecting,
  FlareNotificationDiagnosticsText.connectionWaitingForNetwork =>
    strings.connectionWaitingForNetwork,
  FlareNotificationDiagnosticsText.connectionServiceUnavailable =>
    strings.connectionServiceUnavailable,
  FlareNotificationDiagnosticsText.linkActionRequired =>
    strings.notificationDiagnosticsLinkActionRequired,
  FlareNotificationDiagnosticsText.statusOk =>
    strings.notificationDiagnosticsStatusOk,
  FlareNotificationDiagnosticsText.statusAdvice =>
    strings.notificationDiagnosticsStatusAdvice,
  FlareNotificationDiagnosticsText.statusWarn =>
    strings.notificationDiagnosticsStatusWarn,
  FlareNotificationDiagnosticsText.statusFail =>
    strings.notificationDiagnosticsStatusFail,
};
