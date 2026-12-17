import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'flare_bottom_sheet.dart';
import 'flare_icon_button.dart';
import 'flare_icon_tile.dart';
import 'flare_plugin_blocks_extra.dart'
    show FlarePluginImageResolver, FlarePluginImageView;
import 'flare_storage_usage.dart' show formatBytes;

import '../models/directory_data.dart';
import '../models/plugin_view.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_button.dart';
import 'flare_checkbox.dart';
import 'flare_empty_state.dart';
import 'flare_icon.dart';
import 'flare_plugin_view.dart' show FlarePluginPinnedBar;
import 'flare_progress_bar.dart';
import 'flare_screen.dart';
import 'flare_segmented_control.dart';
import 'flare_select.dart';
import 'flare_status_banner.dart';

part 'flare_task_detail.dart';
part 'flare_task_files.dart';
part 'flare_task_history.dart';

/// Keeps a selected task alongside its list when both panes fit.
class FlareTaskWorkspace extends StatelessWidget {
  const FlareTaskWorkspace({super.key, this.list, this.detail});
  final Widget? list, detail;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (list == null || box.maxWidth < FlareSizes.appShellCompactMinWidth) {
        return detail ?? list ?? const SizedBox.shrink();
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: FlareSizes.componentSheetWidth, child: list),
          VerticalDivider(
            width: 1,
            color: FlareColors.of(context).borderSecondary,
          ),
          Expanded(
            child:
                detail ??
                Center(
                  child: FlareEmptyState(
                    icon: 'success',
                    title: FlareAppStrings.of(context).taskEmptyDetail,
                  ),
                ),
          ),
        ],
      );
    },
  );
}

enum FlareTaskStatus {
  open,
  overdue,
  done,
  cancelled;

  String label(FlareAppStrings s) => switch (this) {
    open => s.taskOpen,
    overdue => s.taskOverdue,
    done => s.taskDone,
    cancelled => s.taskCancelled,
  };
  Color ink(FlareColors colors) => switch (this) {
    open => colors.primaryText,
    overdue => colors.errorText,
    done => colors.successText,
    cancelled => colors.textSecondary,
  };
}

enum FlareTaskAction { complete, reopen, readOnly }

typedef FlareTaskAssignee = ({FlarePluginMember member, bool done, bool me});

/// Display data for the conversation page and its detail. The host supplies
/// the SDK's ordering, permitted action, filter counts and member names.
@immutable
class FlareTaskItem {
  const FlareTaskItem({
    required this.id,
    required this.title,
    required this.creator,
    required this.status,
    required this.action,
    required this.doneCount,
    required this.assignees,
    this.deadline,
    this.description,
    this.cancelledBy,
    this.fileCount = 0,
  });

  final String id, title, creator;
  final String? deadline, description, cancelledBy;
  final FlareTaskStatus status;
  final FlareTaskAction action;
  final List<FlareTaskAssignee> assignees;
  final int doneCount, fileCount;

  String _progress(FlareAppStrings s) =>
      s.taskProgress(done: doneCount, total: assignees.length);
  String _button(FlareAppStrings s) =>
      action == FlareTaskAction.reopen ? s.taskReopen : s.taskComplete;
}

Widget _avatar(
  FlarePluginMember member, {
  double size = FlareSizes.avatarSize,
  bool group = false,
}) => FlareAvatar(
  userId: member.userId,
  displayName: member.name,
  avatarUrl: member.avatarUrl,
  size: size,
  group: group,
);

Widget _panel(
  FlareColors colors,
  List<Widget> children, {
  double padding = FlareSizes.spacingLg,
}) => Material(
  color: colors.bgPrimary,
  borderRadius: BorderRadius.circular(FlareSizes.radiusXl),
  clipBehavior: Clip.antiAlias,
  child: Padding(
    padding: EdgeInsets.all(padding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
);

TextStyle _quiet(FlareColors colors) =>
    TextStyle(fontSize: FlareSizes.fontSizeMd, color: colors.textSecondary);

Widget _badge(FlareTaskStatus status, FlareAppStrings s, FlareColors colors) {
  final ink = status.ink(colors);
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(
        dimension: FlareSizes.spacing2xs,
        child: DecoratedBox(
          decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
        ),
      ),
      const SizedBox(width: FlareSizes.spacingXs),
      Text(
        status.label(s),
        style: _quiet(colors).copyWith(color: ink, fontWeight: FontWeight.w600),
      ),
    ],
  );
}

Widget _offline(BuildContext context, VoidCallback? reconnect) =>
    FlareStatusBanner(
      text: FlareAppStrings.of(context).taskOffline,
      tone: FlareStatusTone.warning,
      actionText: reconnect == null
          ? null
          : FlareStrings.of(context).connectionRetry,
      onAction: reconnect,
    );

/// Renders one filtered list. Offline only disables mutations. Navigation,
/// including switching status, is backed by the host's local projection.
class FlareTaskList extends StatelessWidget {
  const FlareTaskList({
    super.key,
    required this.source,
    required this.items,
    required this.outstanding,
    required this.overdue,
    required this.status,
    required this.offline,
    required this.onStatus,
    required this.onOpen,
    required this.onToggle,
    this.selectedId,
    this.onCreate,
    this.onBack,
    this.onReconnect,
    this.busy = false,
    this.notice,
  });
  final FlarePluginMember source;
  final String? selectedId;
  final List<FlareTaskItem> items;
  final int outstanding, overdue;
  final FlareTaskStatus? status;
  final bool offline, busy;
  final ValueChanged<FlareTaskStatus?> onStatus;
  final ValueChanged<String> onOpen, onToggle;
  final VoidCallback? onCreate, onBack, onReconnect;
  final Widget? notice;

  @override
  Widget build(BuildContext context) {
    final s = FlareAppStrings.of(context);
    final colors = FlareColors.of(context);
    final summary = [
      outstanding == 0 ? s.taskNoTodo : s.taskTodo(count: outstanding),
      if (overdue > 0) s.taskLate(count: overdue),
    ].join(' · ');
    return FlareScreen(
      surface: FlareScreenSurface.canvas,
      title: s.taskMine,
      onBack: onBack,
      detail: true,
      scroll: false,
      actions: [
        if (onCreate != null)
          FlareButton(
            icon: 'add',
            label: s.taskCreate,
            appearance: FlareButtonAppearance.text,
            disabled: offline || busy,
            onPressed: onCreate,
          ),
      ],
      child: ListView(
        key: PageStorageKey((source.userId, status)),
        padding: const EdgeInsets.all(FlareSizes.spacingLg),
        children: [
          if (offline) _offline(context, onReconnect),
          ?notice,
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingXs,
              vertical: FlareSizes.spacingSm,
            ),
            child: Row(
              children: [
                _avatar(source, group: true),
                const SizedBox(width: FlareSizes.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        source.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                          fontSize: FlareSizes.fontSize3xl,
                        ),
                      ),
                      const SizedBox(height: FlareSizes.spacingXs),
                      Text(summary, style: _quiet(colors)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: FlareSizes.spacingMd),
          _filters(context, s),
          Padding(
            padding: const EdgeInsets.only(
              top: FlareSizes.spacingLg,
              bottom: FlareSizes.spacingSm,
              left: FlareSizes.spacingXs,
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                s.taskResult(
                  status: status?.label(s) ?? s.taskAssigned,
                  count: items.length,
                ),
                style: _quiet(colors).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          if (items.isEmpty)
            FlareEmptyState(
              icon: 'success',
              title: status == null
                  ? s.taskNoItems
                  : s.taskEmpty(status: status!.label(s)),
              actionText: status == null ? null : s.taskShowAll,
              onAction: status == null ? null : () => onStatus(null),
            )
          else
            _panel(colors, [
              for (final item in items) _row(item, s, colors),
            ], padding: 0),
        ],
      ),
    );
  }

  Widget _filters(BuildContext context, FlareAppStrings s) {
    final options = [null, ...FlareTaskStatus.values];
    final labels = [
      s.taskAll,
      ...FlareTaskStatus.values.map((value) => value.label(s)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = MediaQuery.textScalerOf(
          context,
        ).scale(FlareSizes.fontSizeLg);
        if (constraints.maxWidth < size * (s.localeTag == 'en-US' ? 30 : 22)) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(s.taskStatus)),
              Expanded(
                child: FlareSelect(
                  title: s.taskStatus,
                  value: status?.name ?? 'all',
                  options: [
                    for (final (i, option) in options.indexed)
                      FlareSelectOption(
                        value: option?.name ?? 'all',
                        label: labels[i],
                      ),
                  ],
                  onChanged: (value) => onStatus(
                    value == 'all'
                        ? null
                        : FlareTaskStatus.values.byName(value),
                  ),
                ),
              ),
            ],
          );
        }
        return FlareSegmentedControl(
          options: labels,
          selectedIndex: options.indexOf(status),
          onSelect: (index) => onStatus(options[index]),
        );
      },
    );
  }

  Widget _row(FlareTaskItem item, FlareAppStrings s, FlareColors colors) {
    final checked = item.action == FlareTaskAction.reopen;
    final subtitle = switch (item.status) {
      FlareTaskStatus.cancelled => s.taskCancelledBy(
        name: item.cancelledBy ?? item.creator,
      ),
      FlareTaskStatus.done => s.taskFinished,
      _ => item.deadline ?? s.taskNoDeadline,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _control(item, s, colors, checked),
        Expanded(
          child: InkWell(
            onTap: () => onOpen(item.id),
            child: Ink(
              color: selectedId == item.id ? colors.bgSecondary : null,
              child: Container(
                margin: const EdgeInsets.only(right: FlareSizes.spacingLg),
                padding: const EdgeInsets.symmetric(
                  vertical: FlareSizes.spacingMd,
                ),
                decoration: item == items.last
                    ? null
                    : BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: colors.borderSecondary),
                        ),
                      ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: FlareSizes.fontSize2xl,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        _badge(item.status, s, colors),
                      ],
                    ),
                    const SizedBox(height: FlareSizes.spacingXs),
                    Wrap(
                      spacing: FlareSizes.spacingSm,
                      children: [
                        Text(subtitle, style: _quiet(colors)),
                        if (item.fileCount > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FlareIcon(
                                'attachment',
                                size: FlareSizes.iconSizeSm,
                                color: colors.textSecondary,
                              ),
                              Text('${item.fileCount}', style: _quiet(colors)),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: FlareSizes.spacingSm),
                    Row(
                      children: [
                        for (final a in item.assignees.take(3))
                          _avatar(a.member, size: FlareSizes.iconSizeMd),
                        const SizedBox(width: FlareSizes.spacingSm),
                        Expanded(
                          child: Wrap(
                            spacing: FlareSizes.spacingSm,
                            children: [
                              Text(item._progress(s), style: _quiet(colors)),
                              if (checked &&
                                  item.status != FlareTaskStatus.done)
                                Text(
                                  s.taskMyDone,
                                  style: _quiet(
                                    colors,
                                  ).copyWith(color: colors.successText),
                                ),
                            ],
                          ),
                        ),
                        FlareIcon(
                          'chevron-right',
                          size: FlareSizes.iconSizeSm,
                          color: colors.textSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _control(
    FlareTaskItem item,
    FlareAppStrings s,
    FlareColors colors,
    bool checked,
  ) => SizedBox.square(
    dimension: FlareSizes.touchTarget,
    child: Center(
      child: item.status == FlareTaskStatus.cancelled
          ? FlareIcon(
              'block',
              size: FlareSizes.iconSizeMd,
              color: colors.textSecondary,
            )
          : Semantics(
              label: '${item._button(s)} · ${item.title}',
              child: FlareCheckbox(
                value: checked,
                round: true,
                disabled:
                    offline || busy || item.action == FlareTaskAction.readOnly,
                onChanged: (_) => onToggle(item.id),
              ),
            ),
    ),
  );
}
