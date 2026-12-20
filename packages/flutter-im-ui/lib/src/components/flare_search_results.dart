import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_icon.dart';

/// Global search results — kind-grouped rows with query highlighting and
/// per-group "View all". Spec: Search/SearchResults (`FlareSearchResults`).
///
/// Every row is the prototype's `.row`: a 35 avatar (a group's is the rounded
/// square) or a bare icon, the name, an optional [FlareSearchResultItem.meta]
/// hint and a chevron. A message row draws the conversation icon and its
/// snippet line, a service row its [FlareSearchResultItem.icon].
///
/// With [onLookup] the last row is 查找用户或群号 ([lookupLabel]) with its
/// hint line, also under the empty text: the host searches the remote
/// directory only when it is tapped (spec/global-search-layout-vectors.json,
/// `lookup`).
///
/// [dense] is the desktop palette (54-high rounded rows, 12px headings); with
/// [highlightFirst] the first row is drawn selected while no row has focus,
/// the row Enter in the field opens.
class FlareSearchResults extends StatefulWidget {
  const FlareSearchResults({
    super.key,
    required this.groups,
    required this.query,
    this.onOpen,
    this.onViewAll,
    this.emptyText,
    this.viewAllText,
    this.onLookup,
    this.lookupLabel,
    this.dense = false,
    this.highlightFirst = false,
  });

  final List<FlareSearchResultGroup> groups;
  final String query;
  final void Function(FlareSearchResultItem)? onOpen;
  final void Function(FlareSearchResultKind)? onViewAll;

  /// Shown when no group has a row; defaults to the strings table's
  /// `noResults`.
  final String? emptyText;

  /// Formats the per-group "view all" row (defaults to "查看全部 N").
  final String Function(int total)? viewAllText;

  /// Draws the closing lookup row; the host runs the remote search.
  final VoidCallback? onLookup;

  /// The lookup row's text; defaults to the app strings' `search.lookupRemote`.
  final String? lookupLabel;
  final bool dense;
  final bool highlightFirst;

  /// Split [text] into highlighted / plain spans around case-insensitive
  /// occurrences of [query].
  static List<TextSpan> highlightSpans(
    String text,
    String query, {
    required Color baseColor,
    required Color matchColor,
  }) {
    final baseStyle = TextStyle(color: baseColor);
    final q = query.trim();
    if (q.isEmpty) return [TextSpan(text: text, style: baseStyle)];
    final spans = <TextSpan>[];
    var start = 0;
    for (final match in RegExp(
      RegExp.escape(q),
      caseSensitive: false,
      unicode: true,
    ).allMatches(text)) {
      if (match.start > start) {
        spans.add(
          TextSpan(text: text.substring(start, match.start), style: baseStyle),
        );
      }
      spans.add(
        TextSpan(
          text: text.substring(match.start, match.end),
          style: TextStyle(color: matchColor, fontWeight: FontWeight.w600),
        ),
      );
      start = match.end;
    }
    if (start < text.length)
      spans.add(TextSpan(text: text.substring(start), style: baseStyle));
    return spans;
  }

  @override
  State<FlareSearchResults> createState() => _FlareSearchResultsState();
}

class _FlareSearchResultsState extends State<FlareSearchResults> {
  /// A row has keyboard focus: it, not the first row, is the selected one.
  bool _focusInside = false;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final nonEmpty = widget.groups.where((g) => g.items.isNotEmpty).toList();
    final lookup = widget.onLookup == null ? null : _lookup(context, colors);
    if (nonEmpty.isEmpty) {
      final empty = Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 40,
          horizontal: FlareSizes.spacingLg,
        ),
        child: Center(
          child: Text(
            widget.emptyText ?? FlareStrings.of(context).noResults,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeMd,
            ),
          ),
        ),
      );
      if (lookup == null) return empty;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [empty, lookup],
      );
    }
    final first = widget.highlightFirst && !_focusInside
        ? nonEmpty.first.items.first
        : null;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (inside) => setState(() => _focusInside = inside),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final g in nonEmpty) ..._section(context, colors, g, first),
          ?lookup,
        ],
      ),
    );
  }

  Widget _lookup(BuildContext context, FlareColors colors) {
    final strings = FlareAppStrings.of(context);
    return _row(
      colors,
      key: const ValueKey('flare-search-lookup'),
      onTap: widget.onLookup,
      leading: _iconTile(colors, 'globe'),
      title: Text(
        widget.lookupLabel ?? strings.searchLookupRemote,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.textPrimary, fontSize: _titleSize),
      ),
      subtitle: strings.searchLookupRemoteHint,
    );
  }

  double get _titleSize => widget.dense
      ? FlareTextRoles.listRow.fontSize
      : FlareTextRoles.listRowMobile.fontSize;

  /// A bare 20 glyph in the avatar's place (a message, a service, the lookup
  /// row): ink on a phone, secondary in the palette.
  Widget _iconTile(FlareColors colors, String icon, {Color? color}) =>
      FlareIcon(
        icon,
        size: FlareSizes.iconSizeMd,
        color:
            color ?? (widget.dense ? colors.textSecondary : colors.textPrimary),
      );

  List<Widget> _section(
    BuildContext context,
    FlareColors colors,
    FlareSearchResultGroup g,
    FlareSearchResultItem? selected,
  ) {
    return [
      Padding(
        padding: widget.dense
            ? const EdgeInsets.fromLTRB(10, 12, 10, 5)
            : const EdgeInsets.fromLTRB(18, FlareSizes.spacingSm, 18, 5),
        child: Text(
          g.label,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: widget.dense
                ? FlareSizes.fontSizeSm
                : FlareTextRoles.section.fontSize,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      for (final item in g.items)
        _item(colors, item, identical(item, selected)),
      if (g.counted || g.hasMore) _viewAll(context, colors, g),
    ];
  }

  Widget _item(FlareColors colors, FlareSearchResultItem item, bool selected) {
    final accent = selected ? colors.primaryText : null;
    final leading = switch (item.kind) {
      FlareSearchResultKind.service => _iconTile(
        colors,
        item.icon ?? 'plugin',
        color: accent,
      ),
      FlareSearchResultKind.message => _iconTile(
        colors,
        'chats',
        color: accent,
      ),
      _ => FlareAvatar(
        userId: item.id,
        displayName: item.title,
        avatarUrl: item.avatarUrl,
        localPath: item.avatarLocalPath,
        // The palette's rows carry a 36 avatar (prototype `.searchPalette`).
        size: widget.dense ? 36 : FlareSizes.componentListAvatarSize,
        group: item.kind == FlareSearchResultKind.group,
      ),
    };
    return _row(
      colors,
      selected: selected,
      onTap: widget.onOpen == null ? null : () => widget.onOpen!(item),
      leading: leading,
      title: Text.rich(
        TextSpan(
          children: FlareSearchResults.highlightSpans(
            item.title,
            widget.query,
            baseColor: accent ?? colors.textPrimary,
            matchColor: colors.primaryText,
          ),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: _titleSize,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      subtitle: item.subtitle,
      hint: item.meta,
    );
  }

  /// The prototype's `.row`: leading, the name over an optional line, a hint
  /// and a chevron.
  Widget _row(
    FlareColors colors, {
    Key? key,
    required Widget leading,
    required Widget title,
    String? subtitle,
    String? hint,
    bool selected = false,
    VoidCallback? onTap,
  }) {
    final dense = widget.dense;
    final row = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: dense ? 54 : FlareSizes.componentListRowMinHeight,
      ),
      child: Padding(
        padding: dense
            ? const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingMd,
                vertical: 7,
              )
            : const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: FlareSizes.spacingMd,
              ),
        child: Row(
          children: [
            leading,
            SizedBox(width: dense ? 11 : 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  title,
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        children: FlareSearchResults.highlightSpans(
                          subtitle,
                          widget.query,
                          baseColor: colors.textSecondary,
                          matchColor: colors.primaryText,
                        ),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: FlareSizes.fontSizeLg),
                    ),
                  ],
                ],
              ),
            ),
            if (hint != null && hint.isNotEmpty) ...[
              const SizedBox(width: FlareSizes.spacingSm),
              Text(
                hint,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: FlareSizes.fontSizeMd,
                ),
              ),
            ],
            const SizedBox(width: FlareSizes.spacingXs),
            FlareIcon(
              'chevron-right',
              size: FlareSizes.iconSizeSm,
              color: selected ? colors.primaryText : colors.textSecondary,
            ),
          ],
        ),
      ),
    );
    return Padding(
      key: key,
      padding: dense
          ? const EdgeInsets.symmetric(horizontal: 9)
          : EdgeInsets.zero,
      child: _SearchResultAction(
        colors: colors,
        onTap: onTap,
        selected: selected,
        radius: dense ? 9 : 0,
        child: row,
      ),
    );
  }

  Widget _viewAll(
    BuildContext context,
    FlareColors colors,
    FlareSearchResultGroup g,
  ) {
    return _SearchResultAction(
      colors: colors,
      onTap: widget.onViewAll == null ? null : () => widget.onViewAll!(g.kind),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: widget.dense ? 21 : 18,
          vertical: FlareSizes.spacingSm,
        ),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            g.counted
                ? (widget.viewAllText?.call(g.total!) ??
                      FlareStrings.of(context).viewAll(g.total!))
                : FlareStrings.of(context).searchViewMore,
            style: TextStyle(
              color: colors.primaryText,
              fontSize: FlareSizes.fontSizeMd,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchResultAction extends StatelessWidget {
  const _SearchResultAction({
    required this.colors,
    required this.onTap,
    required this.child,
    this.selected = false,
    this.radius = 0,
  });

  final FlareColors colors;
  final VoidCallback? onTap;
  final Widget child;
  final bool selected;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Material(
        color: selected ? colors.bgSelected : Colors.transparent,
        borderRadius: shape,
        child: InkWell(
          onTap: onTap,
          canRequestFocus: onTap != null,
          borderRadius: shape,
          hoverColor: colors.bgHover,
          focusColor: colors.bgSelected,
          child: child,
        ),
      ),
    );
  }
}
