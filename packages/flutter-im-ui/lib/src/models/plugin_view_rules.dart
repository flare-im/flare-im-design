part of 'plugin_view.dart';

// ── pure rules (spec/plugin-view-vectors.json → rules) ──────────────────────

/// The clock plugin time blocks read (epoch milliseconds). Plugin times are the
/// server's clock, so this is the server's now ([FlareServerClock]); tests pin
/// it.
int Function() flarePluginNowMs = FlareServerClock.nowMs;

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
String _pad2(int n) => n.toString().padLeft(2, '0');

/// The wall clock of an instant: the device zone, or a fixed offset (tests).
/// An instant outside what `DateTime` holds is drawn at the nearest one it
/// does, never thrown on.
DateTime _wall(int ms, int? utcOffsetMinutes) {
  const limit = flarePluginMaxInstantMs - 86400000;
  final at = ms.clamp(-limit, limit);
  return utcOffsetMinutes == null
      ? DateTime.fromMillisecondsSinceEpoch(at)
      : DateTime.fromMillisecondsSinceEpoch(
          at + utcOffsetMinutes * 60000,
          isUtc: true,
        );
}

/// Renders a date-time pattern: y year, M month, MMM Jan..Dec, d day, HH
/// hour, mm minute; anything else is literal.
String flarePluginRenderPattern(String pattern, DateTime at) {
  final out = StringBuffer();
  var i = 0;
  while (i < pattern.length) {
    final c = pattern[i];
    if ('yMdHm'.contains(c)) {
      var j = i;
      while (j < pattern.length && pattern[j] == c) {
        j += 1;
      }
      final run = pattern.substring(i, j);
      out.write(switch (run) {
        'y' => '${at.year}',
        'M' => '${at.month}',
        'MMM' => _months[at.month - 1],
        'd' => '${at.day}',
        'HH' => _pad2(at.hour),
        'mm' => _pad2(at.minute),
        _ => run,
      });
      i = j;
    } else {
      out.write(c);
      i += 1;
    }
  }
  return out.toString();
}

/// One instant as plugin time blocks write it (the year only outside the
/// current one).
String flarePluginDateTime(
  int ms,
  int nowMs,
  FlareStrings strings, {
  int? utcOffsetMinutes,
}) {
  final at = _wall(ms, utcOffsetMinutes);
  final now = _wall(nowMs, utcOffsetMinutes);
  return flarePluginRenderPattern(
    at.year == now.year
        ? strings.pluginViewDateTimeFormat
        : strings.pluginViewDateTimeYearFormat,
    at,
  );
}

/// What a hidden value reads as (a maskable hero).
const flarePluginMaskedValue = '••••';

/// The date part of a date-time pattern (`M月d日 HH:mm` → `M月d日`).
String _datePattern(String pattern) => pattern
    .replaceFirst(RegExp(r'[\s,]*HH:mm[\s,]*'), ' ')
    .replaceFirst(RegExp(r'[\s,]+$'), '')
    .trim();

/// The day headings of a page list grouped by day
/// (`spec/plugin-view-vectors.json` rules.rowsGroupByDay): one per row,
/// present on the first row of each day — today, yesterday, else the date —
/// by the row's first time column; a row without a time starts no group.
List<String?> flarePluginRowDayHeadings(
  FlarePluginRowsBlock block,
  int nowMs,
  FlareStrings strings, {
  int? utcOffsetMinutes,
}) {
  final column = block.columns.indexWhere(
    (c) => c.format == FlarePluginColumnFormat.time,
  );
  if (!block.groupByDay || column < 0) {
    return List<String?>.filled(block.rows.length, null);
  }
  String key(DateTime at) => '${at.year}-${at.month}-${at.day}';
  final now = _wall(nowMs, utcOffsetMinutes);
  final today = key(now);
  final yesterday = key(_wall(nowMs - 86400000, utcOffsetMinutes));
  String? previous;
  return [
    for (final row in block.rows)
      () {
        final ms = column < row.cells.length ? row.cells[column].timeMs : null;
        if (ms == null) return null;
        final at = _wall(ms, utcOffsetMinutes);
        final day = key(at);
        if (day == previous) return null;
        previous = day;
        if (day == today) return strings.accountToday;
        if (day == yesterday) return strings.accountYesterday;
        return flarePluginRenderPattern(
          _datePattern(
            at.year == now.year
                ? strings.pluginViewDateTimeFormat
                : strings.pluginViewDateTimeYearFormat,
          ),
          at,
        );
      }(),
  ];
}

/// A time block's text: an instant, a range on one day (`…14:00–15:00`) or
/// across days (`… – …`).
String flarePluginTimeText(
  int atMs,
  int? endMs,
  int nowMs,
  FlareStrings strings, {
  int? utcOffsetMinutes,
}) {
  final start = flarePluginDateTime(
    atMs,
    nowMs,
    strings,
    utcOffsetMinutes: utcOffsetMinutes,
  );
  if (endMs == null) return start;
  final a = _wall(atMs, utcOffsetMinutes);
  final b = _wall(endMs, utcOffsetMinutes);
  if (a.year == b.year && a.month == b.month && a.day == b.day) {
    return '$start–${_pad2(b.hour)}:${_pad2(b.minute)}';
  }
  return '$start – ${flarePluginDateTime(endMs, nowMs, strings, utcOffsetMinutes: utcOffsetMinutes)}';
}

/// The countdown to [atMs] and when to draw it again (null once passed).
({String text, int? refreshMs}) flarePluginCountdown(
  int atMs,
  int nowMs,
  FlareStrings strings, {
  bool untilStart = false,
}) {
  final r = atMs - nowMs;
  if (r <= 0) return (text: strings.pluginViewDeadlinePassed, refreshMs: null);
  String unit(String template, int n) => template.replaceAll('{n}', '$n');
  String remaining(String time) =>
      (untilStart ? strings.pluginViewStartsIn : strings.pluginViewRemaining)
          .replaceAll('{time}', time);
  if (r < 3600000) {
    final s = r ~/ 1000;
    return (
      text: remaining('${_pad2(s ~/ 60)}:${_pad2(s % 60)}'),
      refreshMs: 1000,
    );
  }
  final String time;
  if (r < 86400000) {
    final h = r ~/ 3600000;
    final m = (r % 3600000) ~/ 60000;
    time =
        unit(strings.myInviteUnitHours, h) +
        (m > 0 ? ' ${unit(strings.myInviteUnitMinutes, m)}' : '');
  } else {
    final d = r ~/ 86400000;
    final h = (r % 86400000) ~/ 3600000;
    time =
        unit(strings.myInviteUnitDays, d) +
        (h > 0 ? ' ${unit(strings.myInviteUnitHours, h)}' : '');
  }
  return (text: remaining(time), refreshMs: 60000);
}

/// Whether a card draws its own view details key (spec rules.detailKey): the
/// view has a detail, is available and is not [embedded], no entries block
/// shows its see all and it has no rows block. The card also needs an
/// `onOpenDetail`.
bool flarePluginShowsDetailKey(
  FlarePluginViewModel view, {
  required bool embedded,
}) =>
    view.detail &&
    view.available &&
    !embedded &&
    !view.blocks.any(
      (b) =>
          b is FlarePluginRowsBlock || (b is FlarePluginEntriesBlock && b.more),
    );

// ── the choices cap (rules.maxSelections) ──────────────────────────────────

/// A multiple choice's cap, or null (a single choice, absent or not a
/// positive count).
int? flarePluginChoiceCap(FlarePluginChoicesBlock block) {
  final max = block.maxSelections;
  return block.multiple && max != null && max > 0 ? max : null;
}

/// Whether option [index] is held back by the cap: the [draft] is full and
/// does not hold it. Ticked options always stay tappable, so unticking one
/// frees the rest.
bool flarePluginChoiceCapped(
  FlarePluginChoicesBlock block,
  List<int> draft,
  int index,
) {
  final cap = flarePluginChoiceCap(block);
  return cap != null && draft.length >= cap && !draft.contains(index);
}

/// Whether [draft] fits the cap (always without one). A selection above a
/// lowered cap does not, so its submit waits until the draft shrinks.
bool flarePluginWithinCap(FlarePluginChoicesBlock block, List<int> draft) {
  final cap = flarePluginChoiceCap(block);
  return cap == null || draft.length <= cap;
}

/// The hint that leads a capped block's footer while it can be chosen
/// ("最多选 2 项"), or null.
String? flarePluginChoiceCapHint(
  FlarePluginChoicesBlock block,
  FlareStrings strings,
) {
  final cap = flarePluginChoiceCap(block);
  return cap != null && block.action != null && !block.closed
      ? strings.pluginViewMaxSelections.replaceAll('{n}', '$cap')
      : null;
}

// ── rows and plugin pages (rules.pageRows, page, pageFilters) ──────────────

/// A page's filter inputs, in the view's input order: the ones its rows block
/// lists in `filters`, or every input when the block lists none; the other
/// inputs belong to row action forms (`spec/plugin-view-vectors.json`
/// filterInputs).
List<FlarePluginInput> flarePluginFilterInputs(FlarePluginViewModel view) {
  final rows = view.blocks.whereType<FlarePluginRowsBlock>().firstOrNull;
  final listed = rows?.filters;
  if (listed == null) return List.of(view.inputs);
  return [
    for (final input in view.inputs)
      if (listed.contains(input.id)) input,
  ];
}

/// The rows to draw: in order, each key once, the first kept.
List<FlarePluginRow> flarePluginRowsOnce(List<FlarePluginRow> rows) {
  final seen = <String>{};
  return [
    for (final row in rows)
      if (seen.add(row.key)) row,
  ];
}

/// A list item's two lines: the first cell, and the other cells in column
/// order (time columns formatted as plugin time blocks are, blank cells
/// skipped) joined with " · ", or null when none is left.
({String primary, String? secondary}) flarePluginRowLines(
  FlarePluginRowsBlock block,
  FlarePluginRow row,
  int nowMs,
  FlareStrings strings, {
  int? utcOffsetMinutes,
}) {
  final texts = [
    for (var i = 0; i < block.columns.length; i += 1)
      switch ((
        block.columns[i].format,
        i < row.cells.length ? row.cells[i] : null,
      )) {
        (FlarePluginColumnFormat.time, FlarePluginRowCell(:final timeMs?)) =>
          flarePluginDateTime(
            timeMs,
            nowMs,
            strings,
            utcOffsetMinutes: utcOffsetMinutes,
          ),
        (_, final cell?) => flarePluginFormatText(
          cell.text,
          cell.format,
          strings,
        ),
        (_, null) => '',
      },
  ];
  final rest = texts.skip(1).where((text) => text.trim().isNotEmpty).toList();
  return (
    primary: texts.isEmpty ? '' : texts.first,
    secondary: rest.isEmpty ? null : rest.join(' · '),
  );
}

/// What a plugin page shows (spec PluginPage states).
enum FlarePluginPageState { loading, error, unavailable, loaded }

/// A page's state from what the host passes (rules.page): a view is loaded or
/// unavailable; without one, a failure that is not being retried is the
/// error, anything else is loading.
FlarePluginPageState flarePluginPageState(
  FlarePluginViewModel? view, {
  required bool loading,
  required String? error,
}) {
  if (view != null) {
    return view.available
        ? FlarePluginPageState.loaded
        : FlarePluginPageState.unavailable;
  }
  return (error ?? '').isNotEmpty && !loading
      ? FlarePluginPageState.error
      : FlarePluginPageState.loading;
}

/// The empty state of an unavailable page: the reason's copy, or
/// pluginViewEmpty when the view names none.
String flarePluginPageUnavailableText(
  FlarePluginViewModel view,
  FlareStrings strings,
) => switch (view.unavailableReason) {
  final reason? => flarePluginUnavailableReasonText(reason, strings),
  null => strings.pluginViewEmpty,
};

/// One select filter of a page: its tabs, all (value null) first, and the
/// selected choice's value (null: all).
@immutable
class FlarePluginPageFilter {
  const FlarePluginPageFilter({
    required this.input,
    required this.tabs,
    this.selected,
  });
  final FlarePluginInput input;
  final List<({String? value, String label})> tabs;
  final String? selected;
}

/// A page's select filters: with a rows block, the [flarePluginFilterInputs]
/// of kind select, each with [all] and then its choices; selected is the
/// host's value in [filters] when it is one of the choices, else all.
List<FlarePluginPageFilter> flarePluginPageFilters(
  FlarePluginViewModel view,
  Map<String, Object?> filters,
  String all,
) {
  if (!view.blocks.any((b) => b is FlarePluginRowsBlock)) return const [];
  return [
    for (final input in flarePluginFilterInputs(view))
      if (input.kind == FlarePluginInputKind.select && input.choices.isNotEmpty)
        FlarePluginPageFilter(
          input: input,
          tabs: [
            (value: null, label: all),
            for (final choice in input.choices)
              (value: choice.value, label: choice.label),
          ],
          selected: switch (filters[input.id]) {
            final String value
                when input.choices.any((c) => c.value == value) =>
              value,
            _ => null,
          },
        ),
  ];
}

/// The host's [filters] with [inputId] set to [value], or without it for all
/// (null).
Map<String, Object?> flarePluginPageFilterValues(
  Map<String, Object?> filters,
  String inputId,
  String? value,
) {
  final next = Map<String, Object?>.of(filters);
  if (value == null) {
    next.remove(inputId);
  } else {
    next[inputId] = value;
  }
  return next;
}

/// The payload of an action run on a page: the page, the view's data when it
/// has one, and what the action carries.
FlarePluginPageActionPayload flarePluginPagePayload(
  FlarePluginPageRef page,
  FlarePluginViewModel? view,
  FlarePluginActionPayload payload,
) => FlarePluginPageActionPayload(
  page: page,
  data: view is FlarePluginPageViewModel ? view.data : null,
  row: payload.row,
  selection: payload.selection,
  formValues: payload.formValues,
);

/// The words for [reason] (`spec/plugin-view-vectors.json` → unavailableReasons).
String flarePluginUnavailableReasonText(
  FlarePluginUnavailableReason reason,
  FlareStrings strings,
) => switch (reason) {
  FlarePluginUnavailableReason.disabled =>
    strings.pluginViewUnavailableDisabled,
  FlarePluginUnavailableReason.notInstalled =>
    strings.pluginViewUnavailableNotInstalled,
  FlarePluginUnavailableReason.noPermission =>
    strings.pluginViewUnavailableNoPermission,
  FlarePluginUnavailableReason.unsupportedPlatform =>
    strings.pluginViewUnavailableUnsupportedPlatform,
  FlarePluginUnavailableReason.incompatibleVersion =>
    strings.pluginViewUnavailableIncompatibleVersion,
  FlarePluginUnavailableReason.catalogUnreachable =>
    strings.pluginViewUnavailableCatalogUnreachable,
  FlarePluginUnavailableReason.unboundCopy =>
    strings.pluginViewUnavailableUnboundCopy,
  FlarePluginUnavailableReason.upgradeRequired =>
    strings.pluginViewUnavailableUpgradeRequired,
};

/// The reason line of a view (rules.unavailableReason): an unavailable view
/// says why, led by the envelope's [displayName] and " · " when there is one
/// ("投票 · 插件已停用"); a read-only copy closes with "副本，仅供查看"; a view
/// without a reason has no line.
String? flarePluginReasonLine(
  FlarePluginViewModel view,
  FlareStrings strings, {
  String? displayName,
}) {
  final reason = view.unavailableReason;
  if (reason == null) return null;
  final text = flarePluginUnavailableReasonText(reason, strings);
  if (reason == FlarePluginUnavailableReason.unboundCopy) return text;
  if (view.available) return null;
  final name = displayName?.trim() ?? '';
  return name.isEmpty ? text : '$name · $text';
}

/// Whether the view is a read-only copy (unbound_copy).
bool flarePluginReadOnly(FlarePluginViewModel view) =>
    view.unavailableReason == FlarePluginUnavailableReason.unboundCopy;

/// An explicitly selected top-level form may be composed into a page.
/// Confirmation and password forms retain the existing guarded sheet path.
FlarePluginAction? flarePluginInlineFormAction(
  FlarePluginViewModel view,
  String? id, {
  required bool interactive,
}) {
  if (!interactive ||
      !view.available ||
      flarePluginReadOnly(view) ||
      id == null)
    return null;
  final action = view.actions.where((a) => a.id == id).firstOrNull;
  if (action == null ||
      action.form.isEmpty ||
      (action.confirm?.isNotEmpty ?? false))
    return null;
  for (final inputId in action.form) {
    final input = view.inputs.where((input) => input.id == inputId).firstOrNull;
    if (input == null || input.kind == FlarePluginInputKind.password)
      return null;
  }
  return action;
}

/// The header row of a group in a grouped entries list (rules.entriesGrouped):
/// the label, then "N 票" when the count is known (plural by [locale]) and
/// "P%" when the percent is, joined with " · ".
String flarePluginEntryGroupHeader(
  FlarePluginEntryGroup group,
  FlareStrings strings, {
  String? locale,
}) => [
  group.label,
  if (group.count != null) strings.pluginViewVotesCount(group.count!, locale),
  if (group.percent != null) '${group.percent}%',
].join(' · ');

/// The name drawn for a user id the host could not resolve: the id's tail,
/// [flareIdTail] (its last 4 scalars).
String flarePluginFallbackName(String userId) => flareIdTail(userId);
