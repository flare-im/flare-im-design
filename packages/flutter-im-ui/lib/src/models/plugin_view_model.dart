part of 'plugin_view.dart';

/// A resolved plugin view (core SDK ResolvedPluginView).
///
/// Two views built by [FlarePluginViewModel.fromJson] from the same JSON are
/// equal, so a host may re-parse on every build; views built with the
/// constructor compare by identity — keep the instance while it is current.
@immutable
class FlarePluginViewModel {
  const FlarePluginViewModel({
    required this.available,
    required this.title,
    this.fields = const [],
    this.actions = const [],
    this.blocks = const [],
    this.inputs = const [],
    this.detail = false,
    this.nextCursor,
    this.menuActions = const [],
    this.unavailableReason,
    this.presentation,
    this.minBuild,
  }) : _source = null;

  FlarePluginViewModel._json({
    required this.available,
    required this.title,
    required this.fields,
    required this.actions,
    required this.blocks,
    required this.inputs,
    required this.detail,
    required this.nextCursor,
    required this.menuActions,
    required this.unavailableReason,
    required this.presentation,
    required this.minBuild,
    required String source,
  }) : _source = source;

  factory FlarePluginViewModel.fromJson(Map<String, Object?> json) =>
      FlarePluginViewModel._json(
        available: _bool(json['available']),
        title: _string(json['title']),
        fields: [
          for (final f in _maps(json['fields'])) FlarePluginField.fromJson(f),
        ],
        actions: [
          for (final a in _maps(json['actions'])) FlarePluginAction.fromJson(a),
        ],
        blocks: [
          for (final b in _maps(json['blocks']))
            if (FlarePluginBlock.fromJson(b) case final block?) block,
        ],
        inputs: [
          for (final i in _maps(json['inputs']))
            if (FlarePluginInput.fromJson(i) case final input?) input,
        ],
        detail: _bool(json['detail']),
        nextCursor: _optString(json['nextCursor']),
        menuActions: [
          for (final a in _maps(json['menuActions']))
            FlarePluginAction.fromJson(a),
        ],
        unavailableReason: _reasonOf(json['unavailableReason']),
        presentation: json['presentation'] is Map
            ? Map<String, Object?>.from(json['presentation'] as Map)
            : null,
        minBuild: _optInt(json['minBuild']),
        source: jsonEncode(json),
      );

  final bool available;

  /// Preserve the readable card while stripping action bindings, even when
  /// the host receives a live presentation for a forwarded preview.
  FlarePluginViewModel readOnlyCopy() => available
      ? FlarePluginViewModel(
          available: true,
          title: title,
          fields: fields,
          blocks: [
            for (final block in blocks)
              // A preview has no active expand key. Keep its text readable.
              if (block is FlarePluginTextBlock)
                FlarePluginTextBlock(text: block.text, style: block.style)
              else
                block,
          ],
          presentation: presentation,
          unavailableReason: FlarePluginUnavailableReason.unboundCopy,
        )
      : this;

  final Map<String, Object?>? presentation;
  final String title;
  final List<FlarePluginField> fields;

  /// Footer actions; actions a block owns are not here.
  final List<FlarePluginAction> actions;

  /// Actions the plugin placed in the card's ⋯ menu (placement menu), in
  /// order; they run like [actions].
  final List<FlarePluginAction> menuActions;

  /// Why the view is unavailable, or read-only ([FlarePluginUnavailableReason.unboundCopy]).
  final FlarePluginUnavailableReason? unavailableReason;

  /// [FlarePluginUnavailableReason.upgradeRequired]: the first build that
  /// draws it, when the plugin declared one.
  final int? minBuild;

  /// The build floor an upgrade notice asks the host about
  /// ([FlarePluginUpgradeNotice]'s status): null when the view needs no
  /// update, 0 when the plugin named none.
  int? get upgradeFloor =>
      !available &&
          unavailableReason == FlarePluginUnavailableReason.upgradeRequired
      ? minBuild ?? 0
      : null;
  final List<FlarePluginBlock> blocks;

  /// Every input of the document; an action's form names the ones it collects.
  final List<FlarePluginInput> inputs;

  /// The contribution has a detail view ("see all").
  final bool detail;

  /// Detail views only: the cursor of the next page. While it is set
  /// `FlarePluginDetailSheet` offers load more; the host fetches that page and
  /// passes back the merged view (the core SDK appends pages).
  final String? nextCursor;

  /// [nextCursor] when it names a page: null when absent or blank (the last
  /// page).
  String? get nextPageCursor {
    final cursor = nextCursor;
    return cursor != null && cursor.trim().isNotEmpty ? cursor : null;
  }

  final String? _source;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FlarePluginViewModel &&
          other.runtimeType == runtimeType &&
          _source != null &&
          other._source == _source);

  @override
  int get hashCode => _source?.hashCode ?? identityHashCode(this);
}

/// The page a `FlarePluginPage` shows, as invokePageAction names it.
@immutable
class FlarePluginPageRef {
  const FlarePluginPageRef({required this.pluginId, required this.page});

  /// The plugin's id.
  final String pluginId;

  /// The page contribution's id.
  final String page;

  Map<String, Object?> toJson() => {'pluginId': pluginId, 'page': page};

  @override
  bool operator ==(Object other) =>
      other is FlarePluginPageRef &&
      other.pluginId == pluginId &&
      other.page == page;

  @override
  int get hashCode => Object.hash(pluginId, page);

  @override
  String toString() => 'FlarePluginPageRef($pluginId, $page)';
}

/// A resolved plugin page (the core SDK's pluginPage result): every
/// [FlarePluginViewModel] field — its nextCursor is the page's next page, and
/// rows and entries page with it — plus [data]. An unavailable page is
/// `{available: false, title: "", unavailableReason}`.
///
/// Equality works as on [FlarePluginViewModel].
@immutable
class FlarePluginPageViewModel extends FlarePluginViewModel {
  const FlarePluginPageViewModel({
    required super.available,
    required super.title,
    super.fields,
    super.actions,
    super.blocks,
    super.inputs,
    super.nextCursor,
    super.menuActions,
    super.unavailableReason,
    super.presentation,
    super.minBuild,
    this.data,
    this.refreshMs,
    this.tabs = const [],
  });

  FlarePluginPageViewModel._json({
    required super.available,
    required super.title,
    required super.fields,
    required super.actions,
    required super.blocks,
    required super.inputs,
    required super.nextCursor,
    required super.menuActions,
    required super.unavailableReason,
    required super.presentation,
    required super.minBuild,
    required this.data,
    required this.refreshMs,
    required this.tabs,
    required super.source,
  }) : super._json(detail: false);

  factory FlarePluginPageViewModel.fromJson(Map<String, Object?> json) {
    final view = FlarePluginViewModel.fromJson(json);
    final data = json['data'];
    return FlarePluginPageViewModel._json(
      available: view.available,
      title: view.title,
      fields: view.fields,
      actions: view.actions,
      blocks: view.blocks,
      inputs: view.inputs,
      nextCursor: view.nextCursor,
      menuActions: view.menuActions,
      unavailableReason: view.unavailableReason,
      presentation: view.presentation,
      minBuild: view.minBuild,
      data: data is Map ? data.cast<String, Object?>() : null,
      refreshMs: (json['refreshMs'] as num?)?.toInt(),
      tabs: [
        for (final t in _maps(json['tabs']))
          if (_string(t['page']).isNotEmpty)
            FlarePluginPageTab(
              page: _string(t['page']),
              label: _string(t['label']),
              selected: _bool(t['selected']),
            ),
      ],
      source: jsonEncode(json),
    );
  }

  /// What the page was resolved against (the first page's source result, or
  /// the arguments of a page without a source); only while available. Page
  /// actions carry it back unchanged.
  final Map<String, Object?>? data;
  final int? refreshMs;

  /// Sibling pages of the plugin shown as tabs at the top (§4.7,
  /// rules.pageTabs); part of the view's source, so of its equality.
  final List<FlarePluginPageTab> tabs;
}

/// One tab of a page view (rules.pageTabs): a sibling page of the plugin.
@immutable
class FlarePluginPageTab {
  const FlarePluginPageTab({
    required this.page,
    required this.label,
    this.selected = false,
  });
  final String page;
  final String label;
  final bool selected;

  FlarePluginPageTab copyWith({bool? selected}) => FlarePluginPageTab(
    page: page,
    label: label,
    selected: selected ?? this.selected,
  );

  @override
  bool operator ==(Object other) =>
      other is FlarePluginPageTab &&
      other.page == page &&
      other.label == label &&
      other.selected == selected;

  @override
  int get hashCode => Object.hash(page, label, selected);
}

/// The tabs a page draws (rules.pageTabs): the view's own when it is
/// available with ≥ 2; before [page] has a view, the [last] ones drawn with
/// [page] selected; otherwise none.
List<FlarePluginPageTab> flarePluginPageTabs(
  FlarePluginPageViewModel? view,
  String page,
  List<FlarePluginPageTab> last,
) {
  if (view != null) {
    return view.available && view.tabs.length >= 2 ? view.tabs : const [];
  }
  if (!last.any((tab) => tab.page == page)) return const [];
  return [for (final tab in last) tab.copyWith(selected: tab.page == page)];
}

/// The page segment [index] opens: an unselected tab's; the selected one
/// opens nothing.
String? flarePluginPageTabChoice(List<FlarePluginPageTab> tabs, int index) {
  final tab = index >= 0 && index < tabs.length ? tabs[index] : null;
  return tab == null || tab.selected ? null : tab.page;
}

/// A record row's words (5.8, rules.rowsIcon): the second cell titles it,
/// the other cells but the first and the toned or unmapped ones make the
/// line under it, the first cell is the value and the toned cells its Tags
/// (a completed — success — one stays quiet). A person cell reads as
/// [nameOf] its user (the fallback name by default).
({String title, String? line, String value, List<FlarePluginRowCell> tags})
flarePluginRecordLine(
  FlarePluginRowsBlock block,
  FlarePluginRow row,
  int nowMs,
  FlareStrings strings, {
  String Function(String userId)? nameOf,
}) {
  String words(FlarePluginRowCell cell) => switch (cell.userId) {
    final id? => (nameOf ?? flarePluginFallbackName)(id),
    null => cell.text,
  };
  final tagged = {
    for (final (i, cell) in row.cells.indexed)
      if (i > 0 && (cell.tone != null || cell.unmapped)) i,
  };
  final kept = [
    for (var i = 1; i < block.columns.length; i += 1)
      if (!tagged.contains(i)) i,
  ];
  final lines = flarePluginRowLines(
    FlarePluginRowsBlock(columns: [for (final i in kept) block.columns[i]]),
    FlarePluginRow(
      key: row.key,
      cells: [
        for (final i in kept)
          if (row.cells.elementAtOrNull(i) case final cell?)
            FlarePluginRowCell(
              text: words(cell),
              timeMs: cell.timeMs,
              format: cell.format,
            )
          else
            const FlarePluginRowCell(text: ''),
      ],
    ),
    nowMs,
    strings,
  );
  final first = row.cells.firstOrNull;
  return (
    title: lines.primary,
    line: lines.secondary,
    value: first == null
        ? ''
        : flarePluginFormatText(words(first), first.format, strings),
    tags: [
      for (final i in tagged.toList()..sort())
        if (row.cells[i].unmapped ||
            row.cells[i].tone != FlarePluginTone.success)
          row.cells[i],
    ],
  );
}

/// What `FlarePluginPage`'s onAction carries: the request invokePageAction
/// takes, without the platform and the gesture.
@immutable
class FlarePluginPageActionPayload extends FlarePluginActionPayload {
  const FlarePluginPageActionPayload({
    required this.page,
    this.data,
    super.row,
    super.selection,
    super.formValues,
  });

  /// The page, from the page's reference.
  final FlarePluginPageRef page;

  /// The view's data, when it has one.
  /// Pass it through with `journal.commandId` from the rendered recovery page
  /// when retrying a command or acknowledging its result.
  final Map<String, Object?>? data;

  @override
  Map<String, Object?> toJson() => {
    'page': page.toJson(),
    if (data != null) 'data': data,
    ...super.toJson(),
  };

  @override
  String toString() => 'FlarePluginPageActionPayload(${jsonEncode(toJson())})';
}

/// An action run on a plugin page, as the page action request.
typedef FlarePluginPageActionCallback =
    void Function(String actionId, FlarePluginPageActionPayload payload);
