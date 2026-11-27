part of 'plugin_view.dart';

/// One display block of a resolved view; kinds the kit does not know are
/// skipped.
sealed class FlarePluginBlock {
  const FlarePluginBlock();

  static FlarePluginBlock? fromJson(Map<String, Object?> json) {
    switch (json['kind']) {
      case 'text':
        return FlarePluginTextBlock(
          text: _string(json['text']),
          maxLines: _optInt(json['maxLines']),
          style:
              _enum(FlarePluginTextStyle.values, json['style']) ??
              FlarePluginTextStyle.body,
        );
      case 'fields':
        return FlarePluginFieldsBlock(
          fields: [
            for (final f in _maps(json['fields'])) FlarePluginField.fromJson(f),
          ],
        );
      case 'choices':
        final action = json['action'];
        return FlarePluginChoicesBlock(
          options: [
            for (final o in _maps(json['options']))
              FlarePluginChoice(
                index: _int(o['index']),
                label: _string(o['label']),
                selected: _bool(o['selected']),
                count: _optInt(o['count']),
                percent: _optInt(o['percent']),
              ),
          ],
          multiple: _bool(json['multiple']),
          voted: _bool(json['voted']),
          closed: _bool(json['closed']),
          showResults: _bool(json['showResults']),
          total: _optInt(json['total']),
          inputName: _string(json['inputName']),
          maxSelections: _optInt(json['maxSelections']),
          action: action is Map
              ? FlarePluginAction.fromJson(action.cast<String, Object?>())
              : null,
        );
      case 'entries':
        return FlarePluginEntriesBlock(
          items: [
            for (final e in _maps(json['items']))
              FlarePluginEntry(
                index: _int(e['index']),
                text: _string(e['text']),
                name: _optString(e['name']),
                userId: _optString(e['userId']),
                group: e['group'] is Map
                    ? FlarePluginEntryGroup.fromJson(
                        (e['group'] as Map).cast<String, Object?>(),
                      )
                    : null,
                badge: FlarePluginBadge.fromJson(e['badge']),
                timeMs: flarePluginInstant(e['timeMs']),
              ),
          ],
          numbered: json['numbered'] != false,
          grouped: _bool(json['grouped']),
          total: _int(json['total']),
          more: _bool(json['more']),
          emptyText: _optString(json['emptyText']),
        );
      case 'people':
        return FlarePluginPeopleBlock(
          groups: [
            for (final g in _maps(json['groups']))
              FlarePluginPeopleGroup(
                label: _string(g['label']),
                userIds: [
                  for (final id
                      in (g['userIds'] is List
                          ? g['userIds'] as List
                          : const []))
                    if (id is String) id,
                ],
                count: _int(g['count']),
                tone: _enum(FlarePluginTone.values, g['tone']),
              ),
          ],
        );
      case 'status':
        return FlarePluginStatusBlock(
          label: _optString(json['label']),
          text: _string(json['text']),
          tone: flarePluginBadgeTone(json['tone']),
          unmapped: _bool(json['unmapped']),
        );
      case 'result':
        return FlarePluginResultBlock(
          state: _string(json['state']),
          title: _string(json['title']),
          tone: flarePluginBadgeTone(json['tone']),
          unmapped: _bool(json['unmapped']),
          amount: _optString(json['amount']),
          format: _optMap(json['format']),
          description: _optString(json['description']),
        );
      case 'progress':
        return FlarePluginProgressBlock(
          label: _optString(json['label']),
          value: _int(json['value']),
          total: _int(json['total']),
          percent: _int(json['percent']),
        );
      case 'time':
        // No instant a kit can draw: the block is left out, as in every kit.
        final at = flarePluginInstant(json['atMs']);
        if (at == null) return null;
        return FlarePluginTimeBlock(
          label: _optString(json['label']),
          atMs: at,
          endMs: flarePluginInstant(json['endMs']),
          countdown: _bool(json['countdown']),
        );
      case 'divider':
        return const FlarePluginDividerBlock();
      case 'note':
        return FlarePluginNoteBlock(
          text: _string(json['text']),
          tone: _enum(FlarePluginTone.values, json['tone']),
        );
      case 'rows':
        final filters = json['filters'];
        return FlarePluginRowsBlock(
          source: _string(json['source']),
          columns: [
            for (final c in _maps(json['columns']))
              FlarePluginColumn(
                label: _string(c['label']),
                format:
                    _enum(FlarePluginColumnFormat.values, c['format']) ??
                    FlarePluginColumnFormat.text,
              ),
          ],
          rows: [
            for (final r in _maps(json['rows']))
              FlarePluginRow(
                key: _string(r['key']),
                cells: [
                  for (final cell in _maps(r['cells']))
                    FlarePluginRowCell(
                      text: _string(cell['text']),
                      timeMs: flarePluginInstant(cell['timeMs']),
                      format: _optMap(cell['format']),
                      tone: cell['tone'] == null
                          ? null
                          : flarePluginBadgeTone(cell['tone']),
                      unmapped: _bool(cell['unmapped']),
                    ),
                ],
                actions: [
                  for (final a in _maps(r['actions']))
                    (id: _string(a['id']), input: a['input']),
                ],
                badge: FlarePluginBadge.fromJson(r['badge']),
              ),
          ],
          actions: [
            for (final a in _maps(json['actions']))
              FlarePluginAction.fromJson(a),
          ],
          emptyText: _optString(json['emptyText']),
          groupByDay: _bool(json['groupByDay']),
          // A name the kit draws; any other draws the plain list.
          icon: flareIconNames.contains(json['icon'])
              ? json['icon']! as String
              : null,
          filters: filters is List
              ? [
                  for (final id in filters)
                    if (id is String) id,
                ]
              : null,
        );
      case 'section':
        return FlarePluginSectionBlock(
          label: _optString(json['label']),
          collapsed: _bool(json['collapsed']),
          blocks: [
            for (final b in _maps(json['blocks']))
              if (b['kind'] != 'section')
                if (FlarePluginBlock.fromJson(b) case final block?) block,
          ],
        );
      case 'stats':
        return FlarePluginStatsBlock(
          items: [
            for (final i in _maps(json['items']))
              FlarePluginStat(
                label: _string(i['label']),
                value: _string(i['value']),
                format: _optMap(i['format']),
                trend: i['trend'] is Map
                    ? FlarePluginTrend(
                        text: _string((i['trend'] as Map)['text']),
                        direction: flarePluginTrendDirection(
                          (i['trend'] as Map)['direction'],
                        ),
                      )
                    : null,
                tone: i['tone'] == null
                    ? null
                    : flarePluginBadgeTone(i['tone']),
              ),
          ],
        );
      case 'chart':
        final chartKind = _enum(FlarePluginChartKind.values, json['chartKind']);
        if (chartKind == null) return null;
        return FlarePluginChartBlock(
          chartKind: chartKind,
          series: [
            for (final s in _maps(json['series']))
              FlarePluginChartSeries(
                label: _optString(s['label']),
                points: [
                  for (final p in _maps(s['points']))
                    if (_optDouble(p['value']) case final value?)
                      FlarePluginChartPoint(
                        label: _string(p['label']),
                        value: value,
                        text: _string(p['text']),
                      ),
                ],
              ),
          ],
          emptyText: _optString(json['emptyText']),
        );
      case 'image':
        return FlarePluginImageBlock(
          asset: _optString(json['asset']),
          fileId: _optString(json['fileId']),
          aspect: _string(json['aspect']),
          alt: _string(json['alt']),
        );
      case 'qr':
        return FlarePluginQrBlock(
          value: _string(json['value']),
          label: _optString(json['label']),
          caption: _optString(json['caption']),
          refreshOperation: _optString(json['refreshOperation']),
          valuePath: _string(json['valuePath']),
          expiresAtPath: _optString(json['expiresAtPath']),
          expiresAtMs: flarePluginInstant(json['expiresAtMs']),
        );
      case 'hero':
        return FlarePluginHeroBlock(
          label: _optString(json['label']),
          value: _string(json['value']),
          amount: _bool(json['amount']),
          format: _optMap(json['format']),
          subtitle: _optString(json['subtitle']),
          tone: flarePluginHeroTone(json['tone']),
          maskable: _bool(json['maskable']),
          actions: [
            for (final a in _maps(json['actions']))
              FlarePluginAction.fromJson(a),
          ],
        );
      case 'steps':
        return FlarePluginStepsBlock(
          items: [
            for (final i in _maps(json['items']))
              (
                label: _string(i['label']),
                state: flarePluginStepState(i['state']),
              ),
          ],
        );
      case 'banner':
        final action = json['action'];
        return FlarePluginBannerBlock(
          tone: flarePluginBannerTone(json['tone']),
          text: _string(json['text']),
          action: action is Map
              ? FlarePluginAction.fromJson(action.cast<String, Object?>())
              : null,
        );
      case 'protected-media':
        final action = json['action'];
        final urlPath = _string(json['urlPath']);
        final inputName = _string(json['inputName']);
        if (urlPath.isEmpty || inputName.isEmpty) return null;
        return FlarePluginProtectedMediaBlock(
          label: _optString(json['label']),
          items: [
            for (final i in _maps(json['items']))
              if (_string(i['id']).isNotEmpty)
                FlarePluginProtectedItem(
                  id: _string(i['id']),
                  label: _string(i['label']),
                  mediaType: _optString(i['mediaType']),
                  input: i['input'],
                ),
          ],
          action: action is Map
              ? FlarePluginAction.fromJson(action.cast<String, Object?>())
              : null,
          inputName: inputName,
          reasonInput: _optString(json['reasonInput']),
          urlPath: urlPath,
          emptyText: _optString(json['emptyText']),
        );
      case 'timeline':
        return FlarePluginTimelineBlock(
          items: [
            for (final i in _maps(json['items']))
              // An item without an instant a kit can draw is left out.
              if (flarePluginInstant(i['atMs']) case final at?)
                FlarePluginTimelineItem(
                  atMs: at,
                  title: _string(i['title']),
                  detail: _optString(i['detail']),
                  status: FlarePluginBadge.fromJson(i['status']),
                ),
          ],
          emptyText: _optString(json['emptyText']),
        );
    }
    return null;
  }
}

/// Text cut at [maxLines], with "expand" when it overflows.
final class FlarePluginTextBlock extends FlarePluginBlock {
  const FlarePluginTextBlock({
    required this.text,
    this.maxLines,
    this.style = FlarePluginTextStyle.body,
  });
  final String text;
  final int? maxLines;
  final FlarePluginTextStyle style;
}

/// Label/value rows.
final class FlarePluginFieldsBlock extends FlarePluginBlock {
  const FlarePluginFieldsBlock({required this.fields});
  final List<FlarePluginField> fields;
}

/// One option of a choices block.
@immutable
class FlarePluginChoice {
  const FlarePluginChoice({
    required this.index,
    required this.label,
    this.selected = false,
    this.count,
    this.percent,
  });
  final int index;
  final String label;
  final bool selected;

  /// Votes and 0..100, present when results show.
  final int? count;
  final int? percent;
}

/// Options; [action] is the block's submit action, present while the viewer
/// can choose.
final class FlarePluginChoicesBlock extends FlarePluginBlock {
  const FlarePluginChoicesBlock({
    required this.options,
    this.multiple = false,
    this.voted = false,
    this.closed = false,
    this.showResults = false,
    this.total,
    this.inputName = 'selection',
    this.maxSelections,
    this.action,
  });
  final List<FlarePluginChoice> options;
  final bool multiple;
  final bool voted;
  final bool closed;
  final bool showResults;
  final int? total;
  final String inputName;

  /// A multiple choice's cap (1..=options): once the draft holds this many,
  /// the other options are disabled. Read it through [flarePluginChoiceCap].
  final int? maxSelections;
  final FlarePluginAction? action;
}

/// The group an entry opens in a grouped list (a poll option with its votes):
/// the kit draws a header row "label · N 票 · P%" before that entry.
@immutable
class FlarePluginEntryGroup {
  const FlarePluginEntryGroup({
    required this.key,
    required this.label,
    this.count,
    this.total,
    this.percent,
  });
  factory FlarePluginEntryGroup.fromJson(Map<String, Object?> json) =>
      FlarePluginEntryGroup(
        key: _string(json['key']),
        label: _string(json['label']),
        count: _optInt(json['count']),
        total: _optInt(json['total']),
        percent: _optInt(json['percent']),
      );
  final String key;

  /// Data, not translated.
  final String label;
  final int? count;
  final int? total;
  final int? percent;
}

@immutable
class FlarePluginEntry {
  const FlarePluginEntry({
    required this.index,
    required this.text,
    this.name,
    this.userId,
    this.group,
    this.badge,
    this.timeMs,
  });

  /// 1-based position in the data (within its group in a grouped list).
  final int index;
  final String text;
  final String? name;
  final String? userId;

  /// Set on the first entry of each group of a grouped list.
  final FlarePluginEntryGroup? group;

  /// Drawn after the name and the "我" tag, before [text].
  final FlarePluginBadge? badge;

  /// When it happened, drawn after [text] in the device zone.
  final int? timeMs;
}

/// Entries — sign-ups, voters; [more] offers "see all". A [grouped] list is
/// one flat list whose entries that carry a group open it with a header row.
final class FlarePluginEntriesBlock extends FlarePluginBlock {
  const FlarePluginEntriesBlock({
    required this.items,
    this.numbered = true,
    this.grouped = false,
    this.total = 0,
    this.more = false,
    this.emptyText,
  });
  final List<FlarePluginEntry> items;
  final bool numbered;
  final bool grouped;
  final int total;
  final bool more;
  final String? emptyText;
}

@immutable
class FlarePluginPeopleGroup {
  const FlarePluginPeopleGroup({
    required this.label,
    this.userIds = const [],
    this.count = 0,
    this.tone,
  });
  final String label;

  /// At most the block's max, in data order.
  final List<String> userIds;
  final int count;
  final FlarePluginTone? tone;
}

/// One row of avatars and a count per group.
final class FlarePluginPeopleBlock extends FlarePluginBlock {
  const FlarePluginPeopleBlock({required this.groups});
  final List<FlarePluginPeopleGroup> groups;
}

/// A badge.
final class FlarePluginStatusBlock extends FlarePluginBlock {
  const FlarePluginStatusBlock({
    this.label,
    required this.text,
    this.tone = FlarePluginTone.neutral,
    this.unmapped = false,
  });
  final String? label;
  final String text;
  final FlarePluginTone tone;

  /// Not among the plugin's declared values (rules.statusValues).
  final bool unmapped;
}

/// The outcome of a money action, a verification submit or a failed send
/// (rules.result): drawn as `FlareResultView` at the top of the page.
final class FlarePluginResultBlock extends FlarePluginBlock {
  const FlarePluginResultBlock({
    required this.state,
    required this.title,
    this.tone = FlarePluginTone.neutral,
    this.unmapped = false,
    this.amount,
    this.format,
    this.description,
  });

  /// The raw state (`pending` polls).
  final String state;

  /// The state's label.
  final String title;
  final FlarePluginTone tone;
  final bool unmapped;
  final String? amount;
  final Map<String, Object?>? format;
  final String? description;
}

/// A bar with value/total.
final class FlarePluginProgressBlock extends FlarePluginBlock {
  const FlarePluginProgressBlock({
    this.label,
    required this.value,
    required this.total,
    required this.percent,
  });
  final String? label;
  final int value;
  final int total;
  final int percent;
}

/// An instant or a range, optionally counting down to [atMs].
final class FlarePluginTimeBlock extends FlarePluginBlock {
  const FlarePluginTimeBlock({
    this.label,
    required this.atMs,
    this.endMs,
    this.countdown = false,
  });
  final String? label;
  final int atMs;
  final int? endMs;
  final bool countdown;
}

final class FlarePluginDividerBlock extends FlarePluginBlock {
  const FlarePluginDividerBlock();
}

/// A tinted note.
final class FlarePluginNoteBlock extends FlarePluginBlock {
  const FlarePluginNoteBlock({required this.text, this.tone});
  final String text;
  final FlarePluginTone? tone;
}
