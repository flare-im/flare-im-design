part of 'flare_message_bodies.dart';

/// location — the static map (or a drawn map with a centre pin), then the
/// place and its address. The card is a control only with [onOpen]; inside
/// [FlareMessageContentView] a host without its own handler gets the default
/// map link of the platform (`spec/location-vectors.json`) through `onOpenLink`.
/// The lines under the map are [flareLocationCardLines] (`cardLines`): never a
/// blank line — without a title the address moves up, the coordinate stands in
/// for what is missing, and without any of them the card reads
/// `locationCardPlace`. Spec: Message/LocationMessage.
class FlareLocationMessage extends StatelessWidget {
  const FlareLocationMessage({
    super.key,
    required this.title,
    this.address = '',
    this.latitude,
    this.longitude,
    this.snapshotUrl,
    this.provider = FlareLocationProvider.osm,
    this.onOpen,
  });

  final String title;
  final String address;

  /// WGS-84 latitude, -90..90.
  final double? latitude;

  /// WGS-84 longitude, -180..180.
  final double? longitude;

  /// Signed static map from the host (the geo proxy); without it, or when it
  /// fails, the drawn map shows.
  final String? snapshotUrl;

  /// The app's map service: which web map the default link opens.
  final FlareLocationProvider provider;
  final VoidCallback? onOpen;

  /// The card's width and its map's height (`cardMap`); the IM SDK asks
  /// for the snapshot at twice that.
  static const Size mapSize = Size(264, 132);

  /// The default links of this card, or null without a valid coordinate.
  FlareLocationMapLinks? get links => flareLocationMapLinks(
    latitude: latitude ?? double.nan,
    longitude: longitude ?? double.nan,
    title: title,
    provider: provider,
  );

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final lines = flareLocationCardLines(
      title: title,
      address: address,
      latitude: latitude,
      longitude: longitude,
      place: strings.locationCardPlace,
    );
    final card = ClipRRect(
      borderRadius: _bubbleRadius(),
      child: Container(
        width: mapSize.width,
        decoration: BoxDecoration(
          color: c.bgPrimary,
          border: Border.all(color: c.borderPrimary),
          borderRadius: _bubbleRadius(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: mapSize.height,
              child: FlareLocationMapSurface(
                src: snapshotUrl,
                // OpenStreetMap's licence (ODbL) asks for its credit wherever
                // its map shows; AMap's static map carries its own.
                attribution: provider == FlareLocationProvider.osm
                    ? strings.locationOsmAttribution
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingMd,
                vertical: FlareSizes.spacingSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    lines.primary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FlareSizes.fontSizeLg,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                  if (lines.secondary case final secondary?)
                    Text(
                      secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FlareSizes.fontSizeSm,
                        color: c.textTertiary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final label = lines.lines.join(', ');
    return Semantics(
      container: true,
      button: onOpen != null,
      label: label,
      hint: onOpen == null ? null : strings.locationOpenInMaps,
      excludeSemantics: true,
      child: onOpen == null
          ? card
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onOpen,
                borderRadius: _bubbleRadius(),
                child: card,
              ),
            ),
    );
  }
}

/// contact / business card — a person's or a group's card, or any other card
/// ([kind]). A person's and a group's card are [FlareSizes.componentPersonalCardWidth]
/// wide with a [FlareSizes.componentPersonalCardAvatarSize] avatar and a footer
/// naming the card: 「个人名片 ›」, or 「群名片 · 仅供查看」 for a group's,
/// which never opens anything. With [onOpen] a personal card is a control that
/// reports [userId], so the host opens the person's profile; without it the
/// card only displays and draws no chevron. A generic card has no footer; with
/// [onOpen] the host may still handle it. A narrow window shrinks the card;
/// large text wraps. Spec: Message/ContactMessage.
class FlareContactMessage extends StatelessWidget {
  const FlareContactMessage({
    super.key,
    required this.name,
    this.subtitle,
    this.avatarUrl,
    this.userId = '',
    this.onOpen,
    this.kind = FlareCardKind.personal,
  });

  final String name;
  final String? subtitle;
  final String? avatarUrl;

  /// The person the card names; [onOpen] receives it.
  final String userId;
  final ValueChanged<String>? onOpen;
  final FlareCardKind kind;

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final generic = kind == FlareCardKind.generic;
    final open = kind == FlareCardKind.group ? null : onOpen;
    final footer = switch (kind) {
      FlareCardKind.personal => strings.cardPersonal,
      FlareCardKind.group => strings.cardGroupReadOnly,
      FlareCardKind.generic => null,
    };
    final card = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: generic
            ? FlareSizes.componentRichCardWidth
            : FlareSizes.componentPersonalCardWidth,
      ),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // The name beside it says who this is.
                ExcludeSemantics(
                  child: FlareAvatar(
                    userId: '',
                    displayName: name,
                    avatarUrl: avatarUrl,
                    size: generic
                        ? FlareSizes.avatarSize
                        : FlareSizes.componentPersonalCardAvatarSize,
                    group: kind == FlareCardKind.group,
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: FlareSizes.fontSizeXl,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      if (subtitle case final line? when line.isNotEmpty) ...[
                        const SizedBox(height: FlareSizes.spacingXs),
                        Text(
                          line,
                          style: TextStyle(
                            fontSize: FlareSizes.fontSizeSm,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (footer != null) ...[
              const SizedBox(height: FlareSizes.spacingSm),
              Divider(height: 1, thickness: 1, color: c.borderPrimary),
              const SizedBox(height: FlareSizes.spacingSm),
              Row(
                spacing: FlareSizes.spacingXs,
                children: [
                  if (kind == FlareCardKind.personal)
                    FlareIcon(
                      'card',
                      size: FlareSizes.iconSizeSm,
                      color: c.textSecondary,
                    ),
                  Expanded(
                    child: Text(
                      footer,
                      style: TextStyle(
                        fontSize: FlareSizes.fontSizeSm,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                  if (open != null)
                    FlareIcon(
                      'chevron-right',
                      size: FlareSizes.iconSizeSm,
                      color: c.textSecondary,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: open != null,
        child: _tap(open == null ? null : () => open(userId), card),
      ),
    );
  }
}

/// link card — thumbnail + title + optional description + domain; emits `onOpen`.
class FlareLinkCardMessage extends StatelessWidget {
  /// The host supplies a preview only for app/page pairs it recognizes.
  /// A mini program never delegates its path to the external link handler.
  factory FlareLinkCardMessage.miniProgram(
    FlareMiniAppContent card, {
    VoidCallback? onPreview,
  }) => FlareLinkCardMessage(
    title: card.title,
    description: card.description,
    thumb: card.thumbnailUrl,
    onOpen: onPreview,
    icon: card.thumbnailUrl?.isNotEmpty == true
        ? null
        : const FlareIcon.themed('mini-app'),
  );

  const FlareLinkCardMessage({
    super.key,
    required this.title,
    this.domain = '',
    this.source = '',
    this.sourceIcon,
    this.sourceTrailingLabel,
    this.warning = false,
    this.thumb,
    this.description,
    this.onOpen,
    this.icon,
    this.descriptionMaxLines = 2,
  });

  final String title;
  final String domain;
  final String source;
  final String? sourceIcon;
  final String? sourceTrailingLabel;
  final bool warning;
  final String? thumb;
  final String? description;
  final VoidCallback? onOpen;
  final Widget? icon;
  final int? descriptionMaxLines;

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    return _tap(
      onOpen,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: FlareSizes.spacing2xs),
        child: SizedBox(
          width: 300,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: FlareSizes.spacingXs,
            children: [
              if (source.isNotEmpty)
                Row(
                  spacing: FlareSizes.spacingXs,
                  children: [
                    FlareIcon(
                      sourceIcon ?? (warning ? 'warning' : 'file'),
                      size: FlareSizes.iconSizeSm,
                      color: c.primaryText,
                    ),
                    Expanded(
                      child: Text(
                        source,
                        style: TextStyle(
                          color: c.primaryText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (sourceTrailingLabel case final label?)
                      Expanded(
                        child: Text(
                          label,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: FlareSizes.fontSizeXs,
                          ),
                        ),
                      ),
                  ],
                ),
              if (icon != null) icon!,
              if (thumb?.isNotEmpty == true)
                ClipRRect(
                  borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
                  child: SizedBox(
                    width: double.infinity,
                    height: 144,
                    child: _netImage(
                      thumb,
                      placeholder: ColoredBox(color: c.bgTertiary),
                    ),
                  ),
                ),
              Text(
                title,
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeLg,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              if (description case final words? when words.isNotEmpty)
                Text(
                  words,
                  maxLines: descriptionMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeSm,
                    color: c.textSecondary,
                  ),
                ),
              if (domain.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: FlareSizes.spacingXs,
                  children: [
                    Flexible(
                      child: Text(
                        domain,
                        style: TextStyle(
                          fontSize: FlareSizes.fontSizeSm,
                          color: c.primaryText,
                        ),
                      ),
                    ),
                    FlareIcon(
                      'chevron-right',
                      size: FlareSizes.iconSizeSm,
                      color: c.primaryText,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A vote option for [FlareVoteMessage].
class FlareVoteOption {
  const FlareVoteOption(this.text, [this.pct]);
  final String text;
  final int? pct;
}

/// vote — title over option rows with proportional bars; emits `onSelect`.
class FlareVoteMessage extends StatelessWidget {
  const FlareVoteMessage({
    super.key,
    required this.title,
    this.options = const [],
    this.total,
    this.onOpenDetails,
    this.onSelect,
  });

  final String title;
  final List<FlareVoteOption> options;
  final String? total;
  final VoidCallback? onOpenDetails;
  final void Function(FlareVoteOption option, int index)? onSelect;

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    return Container(
      width: FlareSizes.componentRichCardWidth,
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingMd,
        vertical: FlareSizes.spacingSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            spacing: FlareSizes.spacingXs,
            children: [
              Icon(Icons.bar_chart, size: 16, color: c.primaryText),
              Expanded(
                child: Text(
                  strings.pollMessageTitle,
                  style: TextStyle(color: c.primaryText),
                ),
              ),
              if (onOpenDetails != null)
                FlareButton(
                  size: FlareControlSize.sm,
                  appearance: FlareButtonAppearance.text,
                  child: Text(
                    "${strings.pollMessageDetails} ›",
                    style: TextStyle(
                      fontWeight: FontWeight.w400,
                      color: c.textSecondary,
                    ),
                  ),
                  onPressed: onOpenDetails,
                )
              else if (onSelect == null)
                Text(
                  strings.pollMessageReadOnly,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: FlareSizes.fontSizeXs,
                  ),
                ),
            ],
          ),
          const SizedBox(height: FlareSizes.spacingXs),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: FlareSizes.fontSizeLg,
              color: c.textPrimary,
            ),
          ),
          if (total case final details? when details.isNotEmpty) ...[
            const SizedBox(height: FlareSizes.spacingXs),
            Text(
              details,
              style: TextStyle(
                fontSize: FlareSizes.fontSizeXs,
                color: c.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          for (var i = 0; i < options.length; i++) ...[
            _tap(
              onSelect == null ? null : () => onSelect!(options[i], i),
              _VoteRow(option: options[i], colors: c),
            ),
            if (i < options.length - 1) const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _VoteRow extends StatelessWidget {
  const _VoteRow({required this.option, required this.colors});
  final FlareVoteOption option;
  final FlareColors colors;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: colors.textPrimary.withValues(alpha: 0.08),
            ),
          ),
          if (option.pct != null)
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: option.pct!.clamp(0, 100) / 100,
                child: ColoredBox(
                  color: colors.primary.withValues(alpha: 0.16),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacing2sm,
              vertical: 7,
            ),
            child: Row(
              spacing: FlareSizes.spacingSm,
              children: [
                if (option.pct == null)
                  Icon(
                    Icons.radio_button_unchecked,
                    size: 13,
                    color: colors.textTertiary,
                  ),
                Expanded(
                  child: Text(
                    option.text,
                    style: TextStyle(fontSize: 13, color: colors.textPrimary),
                  ),
                ),
                if (option.pct != null)
                  Text(
                    '${option.pct}%',
                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// task — checkbox + title (struck through when done) + meta; emits `onToggle`.
class FlareTaskMessage extends StatelessWidget {
  const FlareTaskMessage({
    super.key,
    required this.title,
    this.meta,
    this.done = false,
    this.onToggle,
  });

  final String title;
  final String? meta;
  final bool done;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 220),
      padding: EdgeInsets.zero,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // A checkbox named by the task it completes; the title beside it is
          // what a screen reader reads with the checked state.
          FlareIconControl(
            label: title,
            checked: done,
            onTap: onToggle,
            tooltip: false,
            child: Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: done ? c.primary : null,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: done ? c.primary : c.borderPrimary,
                  width: 1.5,
                ),
              ),
              child: done
                  ? const FlareIcon('check', size: 13, color: Colors.white)
                  : null,
            ),
          ),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: FlareSizes.fontSizeLg,
                      fontWeight: FontWeight.w500,
                      color: done ? c.textTertiary : c.textPrimary,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                if (meta != null && meta!.isNotEmpty)
                  Text(
                    meta!,
                    style: TextStyle(fontSize: 11, color: c.textTertiary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// sticker — a bare, larger glyph/image (no bubble); emits `onTap`.
class FlareStickerMessage extends StatelessWidget {
  const FlareStickerMessage({
    super.key,
    this.emoji = '🐱',
    this.src,
    this.image,
    this.packageId,
    this.stickerId,
    this.width,
    this.height,
    this.onTap,
  });

  final String emoji;
  final String? src;
  final Widget? image;
  final String? packageId;
  final String? stickerId;
  final double? width;
  final double? height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _tap(
      onTap,
      image ??
          (src == null && stickerId == null
              ? FlareEmojiMessage(emoji: emoji)
              : FlareStickerPackMessage(
                  stickerId: stickerId ?? '',
                  packageId: packageId,
                  url: src,
                  width: width,
                  height: height,
                )),
    );
  }
}

/// emoji — a bare, large emoji (no bubble); emits `onTap`.
class FlareEmojiMessage extends StatelessWidget {
  const FlareEmojiMessage({super.key, this.emoji = '🎉', this.onTap});

  final String emoji;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _tap(onTap, FlareEmojiPackMessage(emoji: emoji));
  }
}

/// notification / system — a centered pill.
class FlareSystemMessage extends StatelessWidget {
  const FlareSystemMessage({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = FlareColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: c.bgTertiary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, color: c.textTertiary)),
    );
  }
}
