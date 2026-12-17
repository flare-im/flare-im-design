import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';

import '../models/access_diagnostics.dart'
    show flareAccessExportFeedback, flareAccessExportLabel;
import '../models/directory_data.dart';
import '../models/notification_diagnostics.dart';
import '../models/time_format.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_section_title.dart' show flarePageInset;
import 'flare_settings_list.dart';
import 'flare_skeleton.dart';
import 'flare_status_banner.dart';

const _exportRow = 'export';
const _lastAlertRow = 'lastAlert';
const _catchUpRow = 'catchUpAlerts';

/// The notification check page's body. Spec: Feedback/NotificationDiagnostics
/// (`FlareNotificationDiagnostics`).
///
/// The host passes what `diagnostics.reach` returned as plain data and runs
/// every action: a row's action id goes to [onAction] (the host maps it to the
/// platform's settings or permission entry), copy goes to [onExport] (the host
/// writes the result's `report` to the clipboard and feeds back
/// [exportOutcome]). Which checks show, their order and their actions are the
/// engine's; their words, tones and buttons are [flareNotificationDiagnostics]'s
/// (`spec/notification-diagnostics-vectors.json`). A row offers its action only
/// when [actions] names it. The widget holds no SDK and never touches the
/// clipboard.
class FlareNotificationDiagnostics extends StatefulWidget {
  const FlareNotificationDiagnostics({
    super.key,
    required this.diagnosis,
    this.failed = false,
    this.actions = const {},
    this.exporting = false,
    this.exportOutcome,
    this.onAction,
    this.onExport,
    this.onRetry,
  });

  /// What `diagnostics.reach` returned; null while it is read (a skeleton).
  final FlareReachDiagnosis? diagnosis;

  /// The read failed: a notice with retry instead of the page.
  final bool failed;

  /// The action ids the host handles.
  final Set<String> actions;

  /// The host is copying the report.
  final bool exporting;

  /// The host's word on the clipboard: `copied` or `failed`.
  final String? exportOutcome;

  /// Run this action id (one of [actions]).
  final ValueChanged<String>? onAction;

  /// Copy the diagnosis' `report`; without it the copy row is not drawn.
  final VoidCallback? onExport;

  /// Read again after a failure.
  final VoidCallback? onRetry;

  @override
  State<FlareNotificationDiagnostics> createState() =>
      _FlareNotificationDiagnosticsState();
}

class _FlareNotificationDiagnosticsState
    extends State<FlareNotificationDiagnostics> {
  String? _announced;

  // The banner and the copy answer are drawn silently; the newest of them is
  // what a screen reader hears, once per change.
  void _announce(String? message) {
    if (message == _announced) return;
    _announced = message;
    if (message == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(MediaQuery.maybeSupportsAnnounceOf(context) ?? false)) {
        return;
      }
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      );
    });
  }

  String _locale(BuildContext context) =>
      Localizations.maybeLocaleOf(context)?.toLanguageTag() ??
      SchedulerBinding.instance.platformDispatcher.locale.toLanguageTag();

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: flarePageInset,
      vertical: FlareSizes.spacingSm,
    ),
    child: child,
  );

  List<FlareSettingsSection> _sections(
    FlareNotificationDiagnosticsModel model,
    FlareReachDiagnosis diagnosis,
    FlareStrings strings,
  ) {
    final lastAlert = diagnosis.lastAlertAtMs;
    return [
      if (model.rows.isNotEmpty)
        FlareSettingsSection(
          items: [
            for (final row in model.rows)
              FlareSettingsItem(
                key: row.id,
                label: flareReachCheckTitle(row.id, strings),
                icon: flareReachStatusIcon(row.status),
                sub: flareNotificationDiagnosticsTextLabel(row.text, strings),
                kind: row.action == null
                    ? FlareSettingKind.value
                    : FlareSettingKind.navigation,
                detail: row.action == null
                    ? null
                    : flareReachActionLabel(row.action!, strings),
              ),
          ],
        ),
      FlareSettingsSection(
        items: [
          FlareSettingsItem(
            key: _lastAlertRow,
            label: strings.notificationDiagnosticsLastAlert,
            kind: FlareSettingKind.value,
            detail: lastAlert == null
                ? strings.notificationDiagnosticsLastAlertNone
                : FlareTimeFormat.conversationTime(
                    DateTime.fromMillisecondsSinceEpoch(lastAlert),
                    yesterday: strings.yesterday,
                    locale: _locale(context),
                  ),
          ),
          FlareSettingsItem(
            key: _catchUpRow,
            label: strings.notificationDiagnosticsCatchUpAlerts,
            kind: FlareSettingKind.value,
            detail: '${diagnosis.catchUpAlerts}',
          ),
          if (widget.onExport != null)
            FlareSettingsItem(
              key: _exportRow,
              label: strings.notificationDiagnosticsExport,
              kind: FlareSettingKind.action,
              disabled: widget.exporting,
            ),
        ],
      ),
    ];
  }

  void _select(
    FlareSettingsItem item,
    FlareNotificationDiagnosticsModel model,
  ) {
    if (item.key == _exportRow) {
      widget.onExport?.call();
      return;
    }
    final action = model.rows.where((row) => row.id == item.key).firstOrNull;
    if (action?.action case final id?) widget.onAction?.call(id);
  }

  Widget _region(FlareStrings strings, List<Widget> children) => Semantics(
    container: true,
    label: strings.notificationDiagnosticsEntry,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    if (widget.failed) {
      _announce(strings.notificationDiagnosticsReadFailed);
      return _region(strings, [
        _inset(
          FlareStatusBanner(
            text: strings.notificationDiagnosticsReadFailed,
            tone: FlareStatusTone.danger,
            actionText: strings.retry,
            onAction: widget.onRetry,
            actionDisabled: widget.onRetry == null,
          ),
        ),
      ]);
    }
    final diagnosis = widget.diagnosis;
    if (diagnosis == null) {
      return _region(strings, [
        const FlareSkeleton(variant: FlareSkeletonVariant.list),
      ]);
    }
    final model = flareNotificationDiagnostics(diagnosis, widget.actions);
    final level = flareNotificationDiagnosticsLevelLabel(model.level, strings);
    final export = flareAccessExportFeedback(widget.exportOutcome);
    final exportText = export == null
        ? null
        : flareAccessExportLabel(export.text, strings);
    _announce(exportText ?? level);
    return _region(strings, [
      _inset(FlareStatusBanner(text: level, tone: model.tone)),
      FlareSettingsList(
        shrinkWrap: true,
        sections: _sections(model, diagnosis, strings),
        onSelect: (item) => _select(item, model),
      ),
      if (export != null && exportText != null)
        _inset(
          FlareStatusBanner(text: exportText, tone: export.tone, dot: false),
        ),
    ]);
  }
}
