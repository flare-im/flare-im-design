import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'content_control.dart';
import 'flare_avatar.dart';
import 'flare_comment_thread.dart';
import 'flare_icon.dart';
import 'flare_image_grid.dart';
import 'flare_moment_action_popover.dart';
import 'icon_control.dart';

/// Elevated for an isolated card; flat for a continuous Moments timeline;
/// [detail] for a moment opened on its own (an inbox row): the whole text, a
/// comments heading with the count, and room for a located comment.
enum FlareMomentPresentation { card, feed, detail }

/// A moment's text is folded behind Expand past this many characters or lines
/// (outside [FlareMomentPresentation.detail]); the same rule as the Vue kit.
const int flareMomentFoldChars = 280;
const int flareMomentFoldLines = 6;

/// A single moment (moments post): the author row (avatar, name over the
/// time, a ··· key for the moment's options), the text and images at the full
/// width, location, the Like and Comment keys, and an engagement panel of
/// likes + comments. Spec: Moments/Card (`FlareMomentCard`).
///
/// People and comments are controls only when the host does something with
/// them: the author's name (with the avatar as a pointer shortcut that stays
/// out of the accessibility tree) needs [onSelectAuthor], each liker
/// [onSelectLiker], and each comment row [onSelectComment]; otherwise they are
/// plain text. Names use the accessible primary text colour.
///
/// Like and Comment are always-visible keys under the post, each only when the
/// host takes it ([onLike], [onComment]). The ··· key holds the moment's
/// options, Delete / Report by [canDelete] / [canReport], and is not drawn
/// without one. Opened, the options line up under the key; Escape or any
/// option folds them and focus returns to the key.
/// Long text folds behind Expand ([flareMomentFoldChars] /
/// [flareMomentFoldLines]); comments fold past 3 lines (5 in [detail]).
class FlareMomentCard extends StatefulWidget {
  const FlareMomentCard({
    super.key,
    required this.moment,
    this.presentation = FlareMomentPresentation.card,
    this.canDelete = false,
    this.canReport = false,
    this.onLike,
    this.onComment,
    this.onDelete,
    this.onReport,
    this.onOpenImage,
    this.onSelectAuthor,
    this.onSelectLiker,
    this.onSelectComment,
    this.focusCommentId,
  });

  final FlareMoment moment;

  /// [FlareMomentPresentation.detail]: the comment the view was opened to,
  /// unfolded, tagged and scrolled into view.
  final String? focusCommentId;

  /// Feed rows share the page surface, without a shadow, rounded frame or
  /// nested engagement card. A hairline separates posts instead of a card gap.
  final FlareMomentPresentation presentation;

  /// When true the ··· popover shows a destructive Delete action → [onDelete].
  final bool canDelete;

  /// When true the ··· popover shows a Report action → [onReport]; mutually
  /// exclusive with [canDelete] (you do not report your own moment).
  final bool canReport;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final void Function(int index)? onOpenImage;
  final void Function(String id)? onSelectAuthor;
  final void Function(String id)? onSelectLiker;
  final void Function(FlareMomentComment comment)? onSelectComment;

  @override
  State<FlareMomentCard> createState() => _FlareMomentCardState();
}

class _FlareMomentCardState extends State<FlareMomentCard> {
  bool _menuOpen = false;
  bool _expanded = false;
  final FocusNode _more = FocusNode(debugLabel: 'moment ···');

  @override
  void dispose() {
    _more.dispose();
    super.dispose();
  }

  bool get _hasOptions =>
      (widget.canDelete && widget.onDelete != null) ||
      (widget.canReport && widget.onReport != null);

  bool get _longText {
    final text = widget.moment.text ?? '';
    return text.length > flareMomentFoldChars ||
        '\n'.allMatches(text).length + 1 > flareMomentFoldLines;
  }

  void _closeMenu() {
    if (!_menuOpen) return;
    setState(() => _menuOpen = false);
    _more.requestFocus();
  }

  void _run(VoidCallback? action) {
    _closeMenu();
    action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final moment = widget.moment;
    final likes = moment.likes;
    final comments = moment.comments;
    final hasEngagement = likes.isNotEmpty || comments.isNotEmpty;
    final detail = widget.presentation == FlareMomentPresentation.detail;
    // The detail view is as flat as the feed: it sits on its modal's surface.
    final inFeed =
        widget.presentation == FlareMomentPresentation.feed || detail;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final phone =
        MediaQuery.sizeOf(context).width < FlareSizes.navigationRailMinWidth;
    final selectAuthor = widget.onSelectAuthor;
    final avatar = FlareAvatar(
      userId: moment.author.id,
      displayName: moment.author.name,
      avatarUrl: moment.author.avatarUrl,
      size: FlareSizes.componentListAvatarSize,
    );
    final name = Text(
      moment.author.name,
      style: TextStyle(
        fontSize: phone ? FlareSizes.fontSize2xl : FlareSizes.fontSizeXl,
        fontWeight: FontWeight.w600,
        color: colors.primaryText,
      ),
    );

    final strings = FlareStrings.of(context);
    final fold = !detail && _longText;
    final authorAvatar = ExcludeSemantics(
      child: selectAuthor == null
          ? avatar
          : MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => selectAuthor(moment.author.id),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                child: avatar,
              ),
            ),
    );
    final authorName = selectAuthor == null
        ? name
        : FlareContentControl(
            onTap: () => selectAuthor(moment.author.id),
            child: name,
          );
    final time = moment.time ?? '';
    // The avatar repeats the name, so it is never announced; with a handled
    // author it is a pointer shortcut to the name's action.
    final header = Row(
      children: [
        authorAvatar,
        const SizedBox(width: FlareSizes.spacing2sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              authorName,
              if (time.isNotEmpty)
                Text(
                  time,
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeMd,
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        if (_hasOptions) _moreKey(colors),
      ],
    );
    final hasText = moment.text != null && moment.text!.isNotEmpty;
    // Prototype `.post p`: 14 under the author row, 13 over what follows (R6).
    final body = <Widget>[
      if (hasText)
        Padding(
          padding: const EdgeInsets.only(
            top: FlareSizes.spacing2md,
            bottom: 13,
          ),
          child: Text(
            moment.text!,
            maxLines: fold && !_expanded ? flareMomentFoldLines : null,
            overflow: fold && !_expanded ? TextOverflow.ellipsis : null,
            style: TextStyle(
              fontSize: FlareSizes.fontSize2xl,
              height: 1.7,
              color: colors.textPrimary,
            ),
          ),
        ),
      if (fold)
        Semantics(
          expanded: _expanded,
          child: FlareContentControl(
            onTap: () => setState(() => _expanded = !_expanded),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: FlareSizes.touchTarget,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 1,
                child: Text(
                  _expanded ? strings.collapse : strings.expand,
                  style: TextStyle(color: colors.primaryText),
                ),
              ),
            ),
          ),
        ),
    ];
    final actions = _actionRow(colors, moment);
    return Container(
      decoration: detail
          ? null
          : inFeed
          ? BoxDecoration(
              color: colors.bgPrimary,
              border: Border(bottom: BorderSide(color: colors.borderPrimary)),
            )
          : BoxDecoration(
              // The card uses a restrained theme-tinted lift in dark mode.
              color: colors.bgElevated,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? const Color(0x80000000)
                      : const Color(0x14151320),
                  blurRadius: isDark ? 24 : 22,
                  offset: const Offset(0, 8),
                ),
                if (isDark)
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.14),
                    blurRadius: 12,
                    offset: Offset(0, 2),
                  ),
              ],
            ),
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingLg + FlareSizes.spacing3xs,
        vertical: FlareSizes.spacingXl,
      ),
      child: CallbackShortcuts(
        bindings: {
          if (_menuOpen)
            const SingleActivator(LogicalKeyboardKey.escape): _closeMenu,
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            header,
            // The options open under the ··· key.
            if (_menuOpen)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FocusTraversalGroup(child: _options()),
              ),
            ...body,
            if (moment.images.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: hasText ? 0 : 13),
                child: FlareImageGrid(
                  images: moment.images,
                  onOpen: (i) => widget.onOpenImage?.call(i),
                ),
              ),
            if (moment.location != null && moment.location!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: FlareSizes.spacingSm),
                child: Opacity(
                  opacity: 0.8,
                  child: Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 13,
                        color: colors.primaryText,
                      ),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          moment.location!,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ?actions,
            if (hasEngagement || detail)
              Padding(
                padding: EdgeInsets.only(
                  top: inFeed ? FlareSizes.spacingXs : FlareSizes.spacing2sm,
                ),
                child: _engagement(colors, likes, comments),
              ),
          ],
        ),
      ),
    );
  }

  /// The ··· key: Ellipsis 20 in ink, at the end of the author row.
  Widget _moreKey(FlareColors colors) => FlareIconControl(
    focusNode: _more,
    label: FlareStrings.of(context).momentActions,
    expanded: _menuOpen,
    onTap: () => setState(() => _menuOpen = !_menuOpen),
    alignment: AlignmentDirectional.centerEnd,
    child: FlareIcon(
      'more',
      size: FlareSizes.iconSizeMd,
      color: _menuOpen ? colors.primary : colors.textPrimary,
    ),
  );

  /// The moment's options behind the ··· key: Delete for the viewer's own
  /// moment, Report for someone else's.
  Widget _options() {
    final onDelete = widget.onDelete, onReport = widget.onReport;
    return FlareMomentActionPopover(
      canDelete: widget.canDelete && onDelete != null,
      canReport: widget.canReport && onReport != null,
      onDelete: onDelete == null ? null : () => _run(onDelete),
      onReport: onReport == null ? null : () => _run(onReport),
    );
  }

  /// 赞 and 评论 under the post: an 18 glyph and 16/500 secondary text in a
  /// 44-high key padded 0 10, each only when the host takes it.
  Widget? _actionRow(FlareColors colors, FlareMoment moment) {
    final onLike = widget.onLike, onComment = widget.onComment;
    if (onLike == null && onComment == null) return null;
    final s = FlareStrings.of(context);
    Widget key(
      IconData icon,
      String label,
      VoidCallback onTap, {
      Color? tint,
    }) => Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: FlareSizes.touchTargetMin,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacing2sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: tint ?? colors.textSecondary),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: FlareSizes.fontSize2xl,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Prototype `.muted` keys: 44 high, 0 10 padding, 6 apart, 8 under the
    // post (R6); the first glyph sits 10 in from the text edge.
    return Padding(
      padding: const EdgeInsets.only(top: FlareSizes.spacingSm),
      child: Wrap(
        spacing: FlareSizes.spacing2xs,
        children: [
          if (onLike != null)
            key(
              moment.likedBySelf ? Icons.favorite : Icons.favorite_border,
              moment.likedBySelf ? s.unlike : s.like,
              onLike,
              tint: moment.likedBySelf ? colors.errorText : null,
            ),
          if (onComment != null)
            key(Icons.chat_bubble_outline, s.comment, onComment),
        ],
      ),
    );
  }

  Widget _engagement(
    FlareColors colors,
    List<FlareMomentLike> likes,
    List<FlareMomentComment> comments,
  ) {
    final inFeed = widget.presentation != FlareMomentPresentation.card;
    return Container(
      width: double.infinity,
      padding: inFeed
          ? const EdgeInsets.only(top: FlareSizes.spacingSm)
          : const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingMd,
              vertical: FlareSizes.spacingSm,
            ),
      decoration: BoxDecoration(
        color: inFeed ? colors.bgPrimary : colors.bgSecondary,
        borderRadius: inFeed
            ? null
            : BorderRadius.circular(FlareSizes.radiusLg),
        border: inFeed
            ? Border(top: BorderSide(color: colors.borderPrimary))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (likes.isNotEmpty) _likes(colors, likes),
          if (widget.presentation == FlareMomentPresentation.detail) ...[
            Padding(
              padding: const EdgeInsets.only(top: FlareSizes.spacingSm),
              child: Text.rich(
                TextSpan(
                  text: FlareStrings.of(context).momentCommentsTitle,
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeMd,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: ' ${comments.length}',
                      style: TextStyle(
                        fontSize: FlareSizes.fontSizeSm,
                        fontWeight: FontWeight.w400,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (comments.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: FlareSizes.spacingSm,
                ),
                child: Text(
                  FlareStrings.of(context).momentNoComments,
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeSm,
                    color: colors.textTertiary,
                  ),
                ),
              ),
          ] else if (likes.isNotEmpty && comments.isNotEmpty)
            if (inFeed)
              const SizedBox(height: FlareSizes.spacingXs)
            else
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(vertical: 7),
                color: colors.textTertiary.withValues(alpha: 0.22),
              ),
          if (comments.isNotEmpty)
            FlareCommentThread(
              comments: comments,
              onSelect: widget.onSelectComment,
              onSelectAuthor: widget.onSelectAuthor,
              detail: widget.presentation == FlareMomentPresentation.detail,
              focusCommentId: widget.focusCommentId,
            ),
        ],
      ),
    );
  }

  Widget _likes(FlareColors colors, List<FlareMomentLike> likes) {
    final style = TextStyle(
      fontSize: FlareSizes.fontSizeMd,
      height: 1.5,
      color: colors.primaryText,
    );
    final selectLiker = widget.onSelectLiker;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(Icons.favorite_border, size: 14, color: colors.errorText),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: selectLiker == null
              ? Text(likes.map((like) => like.name).join(', '), style: style)
              // Each liker is its own control; the comma stays with the name
              // before it so a line never starts with one.
              : Wrap(
                  children: [
                    for (var i = 0; i < likes.length; i++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: FlareContentControl(
                              onTap: () => selectLiker(likes[i].id),
                              child: Text(likes[i].name, style: style),
                            ),
                          ),
                          if (i < likes.length - 1)
                            ExcludeSemantics(child: Text(', ', style: style)),
                        ],
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
