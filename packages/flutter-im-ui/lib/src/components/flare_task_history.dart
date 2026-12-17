part of 'flare_task_list.dart';

typedef FlareTaskRecipient = ({FlarePluginMember member, String kind});

@immutable
class FlareTaskChange {
  const FlareTaskChange({
    required this.field,
    this.before,
    this.after,
    this.added = const [],
    this.removed = const [],
  });
  final String field;
  final String? before, after;
  final List<String> added, removed;

  String label(FlareAppStrings s) => switch (field) {
    'title' => s.taskTitle,
    'description' => s.taskDescription,
    'deadlineMs' => s.taskDue,
    'assigneeIds' => s.taskAssignees,
    'attachments' => s.taskAttachments,
    _ => s.taskUpdated,
  };
}

@immutable
class FlareTaskRevision {
  const FlareTaskRevision({
    required this.actor,
    required this.time,
    required this.changes,
    required this.recipients,
  });
  final FlarePluginMember actor;
  final String time;
  final List<FlareTaskChange> changes;
  final List<FlareTaskRecipient> recipients;
}

Widget _taskLink(
  String icon,
  String title,
  String value,
  VoidCallback? onTap,
  FlareColors colors,
) => Material(
  color: colors.bgPrimary,
  child: InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingXs,
        vertical: FlareSizes.spacingSm,
      ),
      constraints: const BoxConstraints(minHeight: FlareSizes.touchTarget),
      child: Row(
        children: [
          FlareIcon(
            icon,
            size: FlareSizes.iconSizeMd,
            color: colors.primaryText,
          ),
          const SizedBox(width: FlareSizes.spacingSm),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
          Text(value, style: _quiet(colors)),
          if (onTap != null)
            FlareIcon(
              'chevron-right',
              size: FlareSizes.iconSizeSm,
              color: colors.textSecondary,
            ),
        ],
      ),
    ),
  ),
);

/// In edit mode the host supplies the SDK preview. For a saved revision the
/// host supplies the immutable recipients the server returned for this viewer.
class FlareTaskRecipients extends StatelessWidget {
  const FlareTaskRecipients({
    super.key,
    required this.people,
    this.preview = false,
  });
  final List<FlareTaskRecipient> people;
  final bool preview;
  @override
  Widget build(BuildContext context) {
    final s = FlareAppStrings.of(context), colors = FlareColors.of(context);
    final title = preview ? s.taskNotify : s.taskRecipients;
    return _taskLink(
      'notification',
      title,
      people.isEmpty ? s.taskNoNotify : s.taskPeople(count: people.length),
      people.isEmpty
          ? null
          : () => FlareBottomSheet.show<void>(
              context,
              title: title,
              builder: (_) => SingleChildScrollView(
                padding: const EdgeInsets.all(FlareSizes.spacingLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (preview) Text(s.taskSaveHint),
                    for (final person in people) _row(s, colors, person),
                  ],
                ),
              ),
            ),
      colors,
    );
  }

  Widget _row(
    FlareAppStrings s,
    FlareColors colors,
    FlareTaskRecipient person,
  ) {
    final (label, hint) = switch (person.kind) {
      'remove' => (s.taskRemove, s.taskRemoveHint),
      'add' => (s.taskAdd, s.taskAddHint),
      _ => (s.taskKeep, s.taskKeepHint),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingMd),
      child: Row(
        children: [
          _avatar(person.member, size: FlareSizes.iconSizeXl),
          const SizedBox(width: FlareSizes.spacingSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: FlareSizes.spacingSm,
                  children: [
                    Text(person.member.name),
                    Text(label, style: _quiet(colors)),
                  ],
                ),
                Text(hint, style: _quiet(colors)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FlareTaskHistory extends StatefulWidget {
  const FlareTaskHistory({
    super.key,
    required this.source,
    required this.item,
    required this.historyCount,
    required this.entries,
    required this.onBack,
  });
  final FlarePluginMember source;
  final FlareTaskItem item;
  final int historyCount;
  final List<FlareTaskRevision> entries;
  final VoidCallback onBack;
  @override
  State<FlareTaskHistory> createState() => _HistoryState();
}

class _HistoryState extends State<FlareTaskHistory> {
  int expanded = 0;
  @override
  Widget build(BuildContext context) {
    final s = FlareAppStrings.of(context), colors = FlareColors.of(context);
    return FlareScreen(
      title: s.taskHistory,
      onBack: widget.onBack,
      detail: true,
      surface: FlareScreenSurface.canvas,
      padded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.source.name} · ${s.taskHistoryCount(count: widget.historyCount)}',
            style: _quiet(colors),
          ),
          Text(
            widget.item.title,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: FlareTextRoles.title.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (widget.entries.isEmpty)
            FlareEmptyState(icon: 'clock', title: s.taskHistoryEmpty),
          for (final (index, entry) in widget.entries.indexed) ...[
            const SizedBox(height: FlareSizes.spacingLg),
            _panel(colors, [
              Semantics(
                expanded: expanded == index,
                button: true,
                child: InkWell(
                  onTap: () =>
                      setState(() => expanded = expanded == index ? -1 : index),
                  child: Row(
                    children: [
                      _avatar(entry.actor, size: FlareSizes.iconSizeXl),
                      const SizedBox(width: FlareSizes.spacingMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.taskActor(name: entry.actor.name),
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              [
                                entry.time,
                                if (index == 0) s.taskLatest,
                              ].join(' · '),
                              style: _quiet(colors),
                            ),
                            if (expanded != index)
                              Text(
                                entry.changes
                                    .map((v) => v.label(s))
                                    .join(' · '),
                                style: _quiet(colors),
                              ),
                          ],
                        ),
                      ),
                      FlareIcon(
                        expanded == index ? 'chevron-down' : 'chevron-right',
                        color: colors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              if (expanded == index) ...[
                for (final change in entry.changes) ...[
                  Divider(color: colors.borderSecondary),
                  Text(
                    change.label(s),
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (change.added.isEmpty && change.removed.isEmpty) ...[
                    _pair(
                      s.taskBefore,
                      change.before ?? s.taskUnspecified,
                      colors.textSecondary,
                    ),
                    _pair(
                      s.taskAfter,
                      change.after ?? s.taskUnspecified,
                      colors.primaryText,
                    ),
                  ],
                  for (final v in change.added)
                    _pair(s.taskAdded, v, colors.primaryText),
                  for (final v in change.removed)
                    _pair(s.taskRemoved, v, colors.textSecondary),
                ],
                if (entry.recipients.isNotEmpty)
                  FlareTaskRecipients(people: entry.recipients),
              ],
            ]),
          ],
        ],
      ),
    );
  }

  Widget _pair(String label, String value, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingXs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: color)),
        const SizedBox(width: FlareSizes.spacingLg),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
