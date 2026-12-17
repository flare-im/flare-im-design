part of 'flare_task_list.dart';

/// The same resolved task is shown from a card or from a list row.
class FlareTaskDetail extends StatelessWidget {
  const FlareTaskDetail({
    super.key,
    required this.source,
    required this.item,
    required this.offline,
    required this.onToggle,
    this.onBack,
    this.onReconnect,
    this.notice,
    this.busy = false,
    this.onCancel,
    this.onAdjust,
    this.onEdit,
    this.onHistory,
    this.historyCount = 0,
    this.files = const [],
    this.onPreview,
    this.resolveImage,
  });

  final FlarePluginMember source;
  final FlareTaskItem item;
  final bool offline, busy;
  final ValueChanged<String> onToggle;
  final VoidCallback? onBack, onReconnect, onCancel, onAdjust;
  final Widget? notice;
  final VoidCallback? onEdit, onHistory;
  final int historyCount;
  final List<FlareTaskFile> files;
  final ValueChanged<String>? onPreview;
  final FlarePluginImageResolver? resolveImage;

  @override
  Widget build(BuildContext context) {
    final s = FlareAppStrings.of(context);
    final colors = FlareColors.of(context);
    final cancelled = item.status == FlareTaskStatus.cancelled;
    final finished = item.action == FlareTaskAction.reopen;
    return FlareScreen(
      title: s.taskDetail,
      actions: [
        if (onEdit != null)
          FlareButton(
            icon: 'edit',
            label: s.taskEdit,
            appearance: FlareButtonAppearance.text,
            disabled: offline || busy,
            onPressed: onEdit,
          ),
      ],
      onBack: onBack,
      detail: true,
      surface: FlareScreenSurface.canvas,
      padded: true,
      footer: item.action == FlareTaskAction.readOnly
          ? null
          : FlarePluginPinnedBar(
              child: FlareButton(
                label: item._button(s),
                size: FlareControlSize.lg,
                disabled: offline || busy,
                block: true,
                variant: finished
                    ? FlareButtonVariant.secondary
                    : FlareButtonVariant.primary,
                onPressed: () => onToggle(item.id),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (offline) _offline(context, onReconnect),
          ?notice,
          _lead(s, colors),
          if (files.isNotEmpty)
            FlareTaskFiles(
              files: files,
              onPreview: onPreview,
              resolveImage: resolveImage,
              disabled: offline,
            ),
          const SizedBox(height: FlareSizes.spacingXl),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                s.taskAssignees,
                style: _quiet(colors).copyWith(fontWeight: FontWeight.w600),
              ),
              Text(item._progress(s), style: _quiet(colors)),
            ],
          ),
          const SizedBox(height: FlareSizes.spacingMd),
          _panel(colors, [
            FlareProgressBar(
              value: item.assignees.isEmpty
                  ? 0
                  : item.doneCount / item.assignees.length,
              label: item._progress(s),
            ),
            for (final a in item.assignees) _person(a, s, colors, cancelled),
          ]),
          if (cancelled || finished)
            Padding(
              padding: const EdgeInsets.only(top: FlareSizes.spacingLg),
              child: Text(
                cancelled
                    ? s.taskClosed
                    : item.status == FlareTaskStatus.done
                    ? s.taskFinishedAll
                    : s.taskWaiting,
                style: _quiet(colors).copyWith(
                  color: cancelled ? colors.textSecondary : colors.successText,
                ),
              ),
            ),
          if (onCancel != null || onAdjust != null)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                if (onAdjust != null)
                  FlareButton(
                    icon: 'calendar',
                    label: s.taskAdjust,
                    disabled: offline || busy,
                    appearance: FlareButtonAppearance.text,
                    onPressed: onAdjust,
                  ),
                if (onCancel != null)
                  FlareButton(
                    label: s.taskCancel,
                    variant: FlareButtonVariant.danger,
                    disabled: offline || busy,
                    appearance: FlareButtonAppearance.text,
                    onPressed: onCancel,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _lead(FlareAppStrings s, FlareColors colors) {
    final due = item.status == FlareTaskStatus.overdue
        ? colors.errorText
        : colors.textSecondary;
    return _panel(colors, [
      Row(
        children: [
          _avatar(source, group: true, size: FlareSizes.iconSizeXl),
          const SizedBox(width: FlareSizes.spacingSm),
          Expanded(child: Text(source.name, style: _quiet(colors))),
          _badge(item.status, s, colors),
        ],
      ),
      const SizedBox(height: FlareSizes.spacingMd),
      Text(
        item.title,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: FlareTextRoles.title.fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      if (item.description case final text? when text.isNotEmpty) ...[
        const SizedBox(height: FlareSizes.spacingSm),
        Text(
          text,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: FlareSizes.fontSize2xl,
            height: FlareTextRoles.message.lineHeight,
          ),
        ),
      ],
      const SizedBox(height: FlareSizes.spacingLg),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        runSpacing: FlareSizes.spacingSm,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FlareIcon('clock', size: FlareSizes.iconSizeSm, color: due),
              const SizedBox(width: FlareSizes.spacingXs),
              Flexible(
                child: Text(
                  item.deadline == null
                      ? s.taskNoDeadline
                      : s.taskDeadline(time: item.deadline!),
                  style: _quiet(colors).copyWith(color: due),
                ),
              ),
            ],
          ),
          Text(s.taskCreator(name: item.creator), style: _quiet(colors)),
        ],
      ),
      if (onHistory != null) ...[
        Divider(color: colors.borderSecondary),
        _taskLink(
          'clock',
          s.taskHistory,
          historyCount == 0
              ? s.taskHistoryNone
              : s.taskHistoryCount(count: historyCount),
          onHistory,
          colors,
        ),
      ],
    ]);
  }

  Widget _person(
    FlareTaskAssignee a,
    FlareAppStrings s,
    FlareColors colors,
    bool cancelled,
  ) => Container(
    constraints: const BoxConstraints(minHeight: FlareSizes.touchTarget),
    decoration: a == item.assignees.last
        ? null
        : BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.borderSecondary)),
          ),
    child: Row(
      children: [
        _avatar(a.member, size: FlareSizes.iconSizeXl),
        const SizedBox(width: FlareSizes.spacingSm),
        Expanded(
          child: Text(
            a.me ? s.taskMe(name: a.member.name) : a.member.name,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: FlareSizes.fontSize2xl,
            ),
          ),
        ),
        if (!cancelled && a.done)
          FlareIcon(
            'success',
            size: FlareSizes.iconSizeSm,
            color: colors.successText,
          ),
        Text(
          cancelled
              ? s.taskCancelled
              : a.done
              ? s.taskDone
              : s.taskPending,
          style: _quiet(colors).copyWith(
            color: !cancelled && a.done
                ? colors.successText
                : colors.textSecondary,
          ),
        ),
      ],
    ),
  );
}
