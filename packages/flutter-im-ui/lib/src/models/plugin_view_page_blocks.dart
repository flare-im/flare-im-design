part of 'plugin_view.dart';

/// How a rows column formats its cells: [time] cells carry an instant.
enum FlarePluginColumnFormat { text, time }

@immutable
class FlarePluginColumn {
  const FlarePluginColumn({
    required this.label,
    this.format = FlarePluginColumnFormat.text,
  });
  final String label;
  final FlarePluginColumnFormat format;
}

@immutable
class FlarePluginRowCell {
  const FlarePluginRowCell({
    required this.text,
    this.timeMs,
    this.tone,
    this.unmapped = false,
    this.format,
  });
  final String text;

  /// What the resolved format adds to [text] (`{kind: person, userId}` for a
  /// person, money, …).
  final Map<String, Object?>? format;

  /// A person cell's user: drawn as the person's name, never the id
  /// (rules.rowsIcon).
  String? get userId =>
      format?['kind'] == 'person' && format?['userId'] is String
      ? format!['userId']! as String
      : null;

  /// Set in a time column: the instant, drawn in the device zone.
  final int? timeMs;

  /// A status column's tone: the cell draws as the kit tag
  /// (rules.statusValues).
  final FlarePluginTone? tone;

  /// Not among the column's declared values.
  final bool unmapped;
}

/// What a row action carries: the row's key and the input the view bound for
/// that action (`rows[].actions[].input`), handed back unchanged.
typedef FlarePluginRowInput = ({String key, Object? input});

/// One row of a rows block.
@immutable
class FlarePluginRow {
  const FlarePluginRow({
    required this.key,
    this.cells = const [],
    this.actions = const [],
    this.badge,
  });
  final String key;

  /// One per column, in column order.
  final List<FlarePluginRowCell> cells;

  /// The block actions this row offers, each with its bound input.
  final List<({String id, Object? input})> actions;

  /// Leads the row's first line.
  final FlarePluginBadge? badge;
}

/// Rows of a plugin page (`spec/plugin-view-vectors.json` rules.pageRows):
/// drawn as a list, one item per key — the badge and the first cell, then the
/// other cells, then the row's action keys. They page with the page (the
/// view's nextCursor), so the block has no load more of its own.
final class FlarePluginRowsBlock extends FlarePluginBlock {
  const FlarePluginRowsBlock({
    this.source = '',
    this.columns = const [],
    this.rows = const [],
    this.actions = const [],
    this.emptyText,
    this.filters,
    this.groupByDay = false,
    this.icon,
  });

  /// A kit icon name: each row draws as a record, the 5.8 ledger line
  /// ([flarePluginRecordLine]).
  final String? icon;

  /// The query operation the rows come from.
  final String source;
  final List<FlarePluginColumn> columns;
  final List<FlarePluginRow> rows;

  /// The actions rows may offer (style, confirm and form apply).
  final List<FlarePluginAction> actions;
  final String? emptyText;

  /// Ids of the view's inputs the page shows as its filters; null: every
  /// input ([flarePluginFilterInputs]).
  final List<String>? filters;

  /// Day headings over the rows by the first time column
  /// ([flarePluginRowDayHeadings]).
  final bool groupByDay;
}

// ── vocabulary 2 blocks (docs/plugin-components.md) ────────────────────────

/// Blocks under a heading, collapsible. Never holds a section, rows or
/// protected media; children of kinds the kit does not know are skipped.
final class FlarePluginSectionBlock extends FlarePluginBlock {
  const FlarePluginSectionBlock({
    this.label,
    this.collapsed = false,
    this.blocks = const [],
  });
  final String? label;
  final bool collapsed;
  final List<FlarePluginBlock> blocks;
}

enum FlarePluginTrendDirection { up, down, flat }

/// How a figure moved: the text as sent and its direction.
@immutable
class FlarePluginTrend {
  const FlarePluginTrend({
    required this.text,
    this.direction = FlarePluginTrendDirection.flat,
  });
  final String text;
  final FlarePluginTrendDirection direction;
}

@immutable
class FlarePluginStat {
  const FlarePluginStat({
    required this.label,
    required this.value,
    this.format,
    this.trend,
    this.tone,
  });
  final String label;

  /// The plain text, whatever [format] says.
  final String value;
  final Map<String, Object?>? format;
  final FlarePluginTrend? trend;
  final FlarePluginTone? tone;
}

/// 2 to 6 figures side by side.
final class FlarePluginStatsBlock extends FlarePluginBlock {
  const FlarePluginStatsBlock({required this.items});
  final List<FlarePluginStat> items;
}

enum FlarePluginChartKind { bar, line, donut }

@immutable
class FlarePluginChartPoint {
  const FlarePluginChartPoint({
    required this.label,
    required this.value,
    required this.text,
  });
  final String label;
  final double value;

  /// The value as text, through the block's format.
  final String text;
}

@immutable
class FlarePluginChartSeries {
  const FlarePluginChartSeries({this.label, this.points = const []});
  final String? label;
  final List<FlarePluginChartPoint> points;
}

/// Up to 3 series (one for a donut) of up to 60 points, drawn with Canvas
/// from kit colours; no chart library.
final class FlarePluginChartBlock extends FlarePluginBlock {
  const FlarePluginChartBlock({
    required this.chartKind,
    this.series = const [],
    this.emptyText,
  });
  final FlarePluginChartKind chartKind;
  final List<FlarePluginChartSeries> series;
  final String? emptyText;
}

/// A picture at its declared aspect: a package [asset] or a private
/// [fileId]; the host's `resolveImage` turns either into an image.
final class FlarePluginImageBlock extends FlarePluginBlock {
  const FlarePluginImageBlock({
    this.asset,
    this.fileId,
    required this.aspect,
    required this.alt,
  });
  final String? asset;
  final String? fileId;

  /// `1:1`, `4:3`, `16:9` or `3:4` ([flarePluginImageRatio]).
  final String aspect;
  final String alt;
}

/// What `onQrRefresh` carries: the host runs [operation] and passes back a
/// view with the fresh code.
typedef FlarePluginQrRefresh = ({
  String operation,
  String valuePath,
  String? expiresAtPath,
});

/// A QR code of [value]; [refreshOperation] (a query) returns a fresh one.
final class FlarePluginQrBlock extends FlarePluginBlock {
  const FlarePluginQrBlock({
    required this.value,
    this.label,
    this.caption,
    this.refreshOperation,
    this.valuePath = '',
    this.expiresAtPath,
    this.expiresAtMs,
  });
  final String value;
  final String? label;
  final String? caption;
  final String? refreshOperation;
  final String valuePath;
  final String? expiresAtPath;
  final int? expiresAtMs;
}

enum FlarePluginHeroTone { neutral, positive, warning, brand }

/// The page's lead figure (one per document) with up to 3 owned actions.
final class FlarePluginHeroBlock extends FlarePluginBlock {
  const FlarePluginHeroBlock({
    this.label,
    required this.value,
    this.amount = false,
    this.format,
    this.subtitle,
    this.tone = FlarePluginHeroTone.neutral,
    this.actions = const [],
    this.maskable = false,
  });
  final String? label;
  final String value;
  final bool amount;
  final Map<String, Object?>? format;
  final String? subtitle;
  final FlarePluginHeroTone tone;
  final List<FlarePluginAction> actions;

  /// The viewer may hide [value] behind an eye toggle.
  final bool maskable;
}

enum FlarePluginStepState { pending, current, done, failed }

/// 2 to 6 steps of a process.
final class FlarePluginStepsBlock extends FlarePluginBlock {
  const FlarePluginStepsBlock({required this.items});
  final List<({String label, FlarePluginStepState state})> items;
}

enum FlarePluginBannerTone { info, success, warning, danger }

/// A prominent notice (at most 2 per document) with an optional owned action.
final class FlarePluginBannerBlock extends FlarePluginBlock {
  const FlarePluginBannerBlock({
    this.tone = FlarePluginBannerTone.info,
    required this.text,
    this.action,
  });
  final FlarePluginBannerTone tone;
  final String text;
  final FlarePluginAction? action;
}

@immutable
class FlarePluginTimelineItem {
  const FlarePluginTimelineItem({
    required this.atMs,
    required this.title,
    this.detail,
    this.status,
  });
  final int atMs;
  final String title;
  final String? detail;
  final FlarePluginBadge? status;
}

/// One item of a protected media block; nothing about its content is in the
/// view.
@immutable
class FlarePluginProtectedItem {
  const FlarePluginProtectedItem({
    required this.id,
    required this.label,
    this.mediaType,
    this.input,
  });
  final String id;
  final String label;
  final String? mediaType;

  /// The action's declared input, bound from the resolved data.
  final Object? input;

  bool get isImage => mediaType == null || mediaType!.startsWith('image/');
}

/// Private material read one item at a time through [action]: with a stated
/// reason when [reasonInput] is declared (a console), with one tap on the
/// owner's own page (no [reasonInput]; the operation is owner-scoped).
final class FlarePluginProtectedMediaBlock extends FlarePluginBlock {
  const FlarePluginProtectedMediaBlock({
    this.label,
    this.items = const [],
    this.action,
    required this.inputName,
    this.reasonInput,
    required this.urlPath,
    this.emptyText,
  });
  final String? label;
  final List<FlarePluginProtectedItem> items;

  /// Absent on a read-only copy.
  final FlarePluginAction? action;
  final String inputName;
  final String? reasonInput;

  /// Reads the action's result (a JSON pointer): the address to draw.
  final String urlPath;
  final String? emptyText;

  /// Whether a read first asks the viewer why
  /// (spec/capability-ui-vectors.json protectedMediaReason).
  bool get asksReason => reasonInput != null && reasonInput!.isNotEmpty;
}

/// What the host has for a protected media item.
@immutable
class FlarePluginProtectedMediaState {
  const FlarePluginProtectedMediaState({
    this.url,
    this.loading = false,
    this.error,
  });

  /// The read's address: the server's short-lived https address
  /// (`?grant=`), or a data:image the host fetched.
  final String? url;
  final bool loading;
  final String? error;
}

/// A protected media read for the host to run and audit.
@immutable
class FlarePluginProtectedMediaRead {
  const FlarePluginProtectedMediaRead({
    required this.action,
    required this.item,
    required this.reason,
    required this.urlPath,
    required this.formValues,
  });
  final FlarePluginAction action;
  final FlarePluginProtectedItem item;

  /// Empty when the block asks for none.
  final String reason;
  final String urlPath;

  /// The item under `inputName` and, when declared, the reason.
  final Map<String, Object?> formValues;
}

/// The address of [url] a protected media block may draw: https (the
/// server's grant address) or data:image; never anything else.
Uri? flarePluginProtectedMediaSource(String? url) {
  if (url == null || url.isEmpty) return null;
  final lower = url.toLowerCase();
  if (lower.startsWith('data:image/')) return Uri.tryParse(url);
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
  return uri;
}

/// The address at [urlPath] (a JSON pointer) of a protected media action's
/// result.
String? flarePluginProtectedMediaUrl(Object? result, String urlPath) {
  var value = result;
  for (final key in urlPath.split('/').skip(1)) {
    if (value is! Map) return null;
    value = value[key];
  }
  return value is String && value.isNotEmpty ? value : null;
}

/// Up to 50 dated items, in the plugin's order.
final class FlarePluginTimelineBlock extends FlarePluginBlock {
  const FlarePluginTimelineBlock({this.items = const [], this.emptyText});
  final List<FlarePluginTimelineItem> items;
  final String? emptyText;
}
