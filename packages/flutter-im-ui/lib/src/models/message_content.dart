/// Message body content model — the data behind `MessageContentView` and the
/// content-type registry (spec `contentTypes.registered`).
///
/// [FlareMessageContent] is an open base (products may subclass and register a
/// builder via `FlareContentRegistry`); [type] is the registry key. The package
/// ships built-in renderers for the common types; unknown types fall back to a
/// labelled chip unless a custom builder is registered.
library;

import 'location.dart' show FlareLocationProvider;

abstract class FlareMessageContent {
  const FlareMessageContent();

  /// Registry key (e.g. `text`, `image`, `card`).
  String get type;
}

class FlareTextContent extends FlareMessageContent {
  const FlareTextContent(this.text, {this.mentions = const []});
  final String text;

  /// Mentions to highlight in [text], as string indices; build them from the
  /// core's entities with [flareTextMentionSpans].
  final List<FlareTextMentionSpan> mentions;
  @override
  String get type => 'text';
}

/// Whether [value] is exactly one user-perceived Unicode emoji.
///
/// The Core may carry a tapped system emoji as ordinary `text` rather than as
/// the pack-specific `emoji` content type. A one-emoji text message still uses
/// the large, chromeless emoji presentation on every Flutter target. Emoji
/// sequences (skin tones, ZWJ families, flags and keycaps) count as one;
/// adjacent emoji and emoji mixed with text do not.
bool flareIsStandaloneUnicodeEmoji(String value) {
  final text = value.trim();
  if (text.isEmpty) return false;
  final runes = text.runes.toList(growable: false);
  var hasEmojiBase = false;
  var emojiBaseCount = 0;
  var regionalIndicators = 0;
  var keycapBase = false;
  var hasKeycap = false;
  var joiners = 0;

  for (final rune in runes) {
    if (rune == 0xFE0E || rune == 0xFE0F || _isEmojiSkinTone(rune)) continue;
    if (rune == 0x200D) {
      joiners += 1;
      continue;
    }
    if (rune == 0x20E3) {
      hasKeycap = true;
      continue;
    }
    if (rune >= 0xE0020 && rune <= 0xE007F) continue;
    if (rune >= 0x1F1E6 && rune <= 0x1F1FF) {
      hasEmojiBase = true;
      regionalIndicators += 1;
      continue;
    }
    if (rune == 0x23 || rune == 0x2A || (rune >= 0x30 && rune <= 0x39)) {
      keycapBase = true;
      continue;
    }
    if (_isEmojiBase(rune)) {
      hasEmojiBase = true;
      emojiBaseCount += 1;
      continue;
    }
    return false;
  }

  if (hasKeycap) {
    return keycapBase &&
        !hasEmojiBase &&
        regionalIndicators == 0 &&
        joiners == 0;
  }
  if (keycapBase) return false;
  if (regionalIndicators > 0) {
    return regionalIndicators == 2 && runes.length == 2;
  }
  if (!hasEmojiBase) return false;

  // More than one emoji base is one glyph only when the sequence explicitly
  // joins its members (family/profession/couple sequences). Without a joiner,
  // `🙂🙂` is two messages' worth of artwork and remains ordinary text.
  return emojiBaseCount == 1 || (joiners > 0 && emojiBaseCount == joiners + 1);
}

final RegExp _standaloneEmojiPackToken = RegExp(r'^\[[a-z][a-z0-9_]*\]$');

/// Whether [value] is one complete emoji message rather than inline text.
///
/// Emoji picked from the shared pack travels through some older Core records
/// as a text token such as `[alien]`. That token is protocol syntax, not the
/// literal bracket text the user typed, so it receives the same large,
/// chromeless presentation as a Unicode emoji or `FlareEmojiContent`.
bool flareIsStandaloneEmojiMessage(String value) {
  final text = value.trim();
  return flareIsStandaloneUnicodeEmoji(text) ||
      _standaloneEmojiPackToken.hasMatch(text);
}

bool _isEmojiSkinTone(int rune) => rune >= 0x1F3FB && rune <= 0x1F3FF;

bool _isEmojiBase(int rune) =>
    (rune >= 0x1F000 && rune <= 0x1FAFF) ||
    (rune >= 0x2600 && rune <= 0x27BF) ||
    rune == 0x00A9 ||
    rune == 0x00AE ||
    rune == 0x203C ||
    rune == 0x2049 ||
    rune == 0x2122 ||
    rune == 0x2139 ||
    rune == 0x3030 ||
    rune == 0x303D ||
    rune == 0x3297 ||
    rune == 0x3299;

/// A rich-text message: the RichDoc v2 document the core stores ([docJson]),
/// the core's flat [plainText] of it, and the message's own [title]. Drawn by
/// `FlareRichTextMessage`; the sender's Markdown source is not part of it.
class FlareRichTextContent extends FlareMessageContent {
  const FlareRichTextContent({
    required this.docJson,
    this.plainText = '',
    this.title = '',
    this.hasEditableSource = false,
  });

  /// The document's JSON text, as the core sends it.
  final String docJson;
  final String plainText;
  final String title;

  /// The host can restore the author's source without flattening this document.
  /// Permission to edit still comes from the message action snapshot.
  final bool hasEditableSource;
  @override
  String get type => 'richText';
}

/// A mention entity as the core sends it on text content (`content.mentions`).
/// [start] and [length] count Unicode code points, not string indices.
class FlareMentionEntity {
  const FlareMentionEntity({
    required this.start,
    required this.length,
    this.type = 0,
    this.userId = '',
    this.userIds = const [],
    this.roleId = '',
  });

  /// flare-im-core-protocol `MentionType`: [typeUser], [typeAll], [typeRole], [typeMulti].
  final int type;
  final String userId;
  final List<String> userIds;
  final String roleId;
  final int start;
  final int length;

  static const int typeUser = 1;
  static const int typeAll = 2;
  static const int typeRole = 3;
  static const int typeMulti = 4;
}

/// A mention inside a text body: [start] and [length] are UTF-16 indices into
/// the rendered text. [self] marks a mention of the current user, [all] one of
/// everyone; both are drawn with a stronger treatment.
class FlareTextMentionSpan {
  const FlareTextMentionSpan({
    required this.start,
    required this.length,
    this.self = false,
    this.all = false,
  });

  final int start;
  final int length;
  final bool self;
  final bool all;

  int get end => start + length;

  @override
  bool operator ==(Object other) =>
      other is FlareTextMentionSpan &&
      other.start == start &&
      other.length == length &&
      other.self == self &&
      other.all == all;

  @override
  int get hashCode => Object.hash(start, length, self, all);

  @override
  String toString() =>
      'FlareTextMentionSpan($start, $length${self ? ', self' : ''}${all ? ', all' : ''})';
}

/// The spans of the core mention [entities] in [text], for
/// [FlareTextContent.mentions].
///
/// Offsets arrive in code points and leave as string (UTF-16) indices, so an
/// emoji before a mention does not shift it. An entity is kept only when it
/// lies inside [text], is at least two code points long and starts at an "@";
/// anything else would highlight the wrong words. Spans come back sorted, and
/// one that overlaps the span before it is dropped. [currentUserId] marks the
/// mentions of the reader (`userId` or one of `userIds`).
List<FlareTextMentionSpan> flareTextMentionSpans(
  String text,
  Iterable<FlareMentionEntity> entities, {
  String currentUserId = '',
}) {
  if (text.isEmpty || entities.isEmpty) return const [];
  // String index of every code point boundary: offsets[i] is where code point
  // i starts, offsets.last is text.length.
  final offsets = <int>[0];
  for (final rune in text.runes) {
    offsets.add(offsets.last + (rune > 0xFFFF ? 2 : 1));
  }
  final codePoints = offsets.length - 1;
  final spans = <FlareTextMentionSpan>[];
  for (final entity in entities) {
    final start = entity.start;
    final length = entity.length;
    if (start < 0 || length < 2 || start + length > codePoints) continue;
    final from = offsets[start];
    if (text.codeUnitAt(from) != 0x40) continue; // "@"
    spans.add(
      FlareTextMentionSpan(
        start: from,
        length: offsets[start + length] - from,
        all: entity.type == FlareMentionEntity.typeAll,
        self:
            currentUserId.isNotEmpty &&
            (entity.userId == currentUserId ||
                entity.userIds.contains(currentUserId)),
      ),
    );
  }
  spans.sort((a, b) => a.start.compareTo(b.start));
  final kept = <FlareTextMentionSpan>[];
  for (final span in spans) {
    if (kept.isNotEmpty && span.start < kept.last.end) continue;
    kept.add(span);
  }
  return kept;
}

class FlareImageContent extends FlareMessageContent {
  const FlareImageContent({
    required this.url,
    this.thumbnailUrl,
    this.width,
    this.height,
    this.alt,
    this.animated = false,
    this.mimeType,
    this.localPath,
    this.thumbnailLocalPath,
    this.placeholderDataUrl,
  });
  final String url;
  final String? thumbnailUrl;
  final String? mimeType;

  /// The picture's pixel size: the timeline reserves its frame at this aspect
  /// before it loads ([flareImageFrameHeight]); without it the frame is 4:3.
  final double? width;
  final double? height;

  /// A copy of the full-size picture on this device that the host resolved
  /// through the SDK media cache — never an address taken from message
  /// content. Drawn in place of [url] when present (not on the web).
  final String? localPath;

  /// The same for the thumbnail: what the bubble and album tiles draw first
  /// ([flarePictureSource]), and what a full-screen view shows until the
  /// full size has loaded.
  final String? thumbnailLocalPath;

  /// The small picture the core made to stand in for this one (a `data:`
  /// URL, long side 16 px, in the picture's aspect): drawn stretched over the
  /// frame until a picture has loaded.
  final String? placeholderDataUrl;

  /// A timeline refresh may resolve a local copy or rebuild the same image.
  bool sameSourceAs(FlareImageContent other) =>
      url == other.url &&
      (url.isNotEmpty ||
          (localPath?.isNotEmpty == true && localPath == other.localPath) ||
          (thumbnailLocalPath?.isNotEmpty == true &&
              thumbnailLocalPath == other.thumbnailLocalPath));

  /// What the image shows, in words — the caption the sender wrote or the
  /// core's description. A one-line summary prefers it over "[图片]".
  final String? alt;

  /// A motion image (GIF / animated WebP): summarised as "[动图]", not "[图片]".
  final bool animated;
  @override
  String get type => 'image';
}

/// An image-group (album) message: its [images] in order, each drawn and
/// opened like an image message, and the album's [description].
class FlareImageGroupContent extends FlareMessageContent {
  const FlareImageGroupContent({required this.images, this.description = ''});
  final List<FlareImageContent> images;
  final String description;
  @override
  String get type => 'imageGroup';
}

class FlareVideoContent extends FlareMessageContent {
  const FlareVideoContent({
    required this.url,
    this.localPath,
    this.poster,
    this.durationSec = 0,
    this.description,
  });
  final String url;

  /// Trusted host/SDK cache result, never a path decoded from message content.
  final String? localPath;
  final String? poster;
  final int durationSec;

  /// The sender's caption, shown below the video and in one-line previews.
  final String? description;
  @override
  String get type => 'video';
}

/// Single-media captions. Albums draw their own description after the grid.
String flareMediaCaption(FlareMessageContent content) => switch (content) {
  FlareImageContent c => c.alt?.trim() ?? '',
  FlareVideoContent c => c.description?.trim() ?? '',
  _ => '',
};

class FlareAudioContent extends FlareMessageContent {
  const FlareAudioContent({
    required this.url,
    this.localPath,
    this.fileName,
    this.durationSec = 0,
    this.unplayed = false,
  });
  final String url;
  final String? fileName;

  /// Trusted host/SDK cache result, never a path decoded from message content.
  final String? localPath;
  final int durationSec;
  final bool unplayed;
  @override
  String get type => 'audio';
}

class FlareFileContent extends FlareMessageContent {
  const FlareFileContent({
    required this.name,
    required this.url,
    this.sizeBytes = 0,
  });
  final String name;
  final String url;
  final int sizeBytes;
  @override
  String get type => 'file';
}

class FlareLocationContent extends FlareMessageContent {
  const FlareLocationContent({
    required this.name,
    this.address = '',
    this.latitude,
    this.longitude,
    this.snapshotUrl,
    this.provider = FlareLocationProvider.osm,
  });
  final String name;
  final String address;

  /// WGS-84. Without both coordinates the card opens nothing.
  final double? latitude;
  final double? longitude;

  /// The signed static map (`LocationContent.snapshot_url`); without it the
  /// card draws the map texture with a centre pin.
  final String? snapshotUrl;

  /// The app's map service: which web map the card opens by default.
  final FlareLocationProvider provider;
  @override
  String get type => 'location';
}

class FlareStickerContent extends FlareMessageContent {
  const FlareStickerContent({
    required this.url,
    this.label,
    this.packageId,
    this.stickerId,
    this.width,
    this.height,
  });
  final String url;
  final String? label;

  /// Protocol pack identity — when set, the sticker resolves to a bundled pack
  /// asset (via [FlareEmojiStickerCatalog]) before falling back to [url].
  final String? packageId;
  final String? stickerId;
  final double? width;
  final double? height;
  @override
  String get type => 'sticker';
}

class FlareEmojiContent extends FlareMessageContent {
  const FlareEmojiContent(this.emoji, {this.label});
  final String emoji;
  final String? label;
  @override
  String get type => 'emoji';
}

/// What a card message shows itself as: a person's card (opens their
/// profile), a group's card (read only, never a way in) or any other card.
enum FlareCardKind { personal, group, generic }

class FlareCardContent extends FlareMessageContent {
  const FlareCardContent({
    required this.title,
    this.titleIsFallback = false,
    this.subtitle,
    this.imageUrl,
    this.sourceLabel,
    this.userId,
    FlareCardKind? kind,
  }) : _kind = kind;

  /// The person a contact card names (`CardContent.id` of a `cardType`
  /// "user" card). A personal card with one reports it to the host on a tap.
  final String? userId;
  final String title;

  /// A localized placeholder is displayed instead of a real, copyable title.
  final bool titleIsFallback;

  /// A generic card's second line. Personal and group cards never show it:
  /// what they may say beside the name is [sourceLabel].
  final String? subtitle;
  final String? imageUrl;

  /// An already localized line a personal or group card may show under the
  /// name (who shared it); null shows none.
  final String? sourceLabel;
  final FlareCardKind? _kind;

  /// Personal when the card names [userId] and the host says nothing else.
  FlareCardKind get kind =>
      _kind ??
      (userId == null ? FlareCardKind.generic : FlareCardKind.personal);
  @override
  String get type => 'card';
}

class FlareLinkCardContent extends FlareMessageContent {
  const FlareLinkCardContent({
    required this.url,
    required this.title,
    this.siteName,
    this.description,
    this.imageUrl,
    this.readingTimeLabel,
  });
  final String url;
  final String title;

  /// Sender-supplied site label. Never use it as the destination.
  final String? siteName;
  final String? description;
  final String? imageUrl;
  final String? readingTimeLabel;
  @override
  String get type => 'linkCard';
}

/// System / notification line (recall, member joined, pin changed…). Rendered
/// centred without a bubble.
class FlareNotificationContent extends FlareMessageContent {
  const FlareNotificationContent(this.text, {this.eventKind});

  /// The stored line, in the language the server wrote it in.
  final String text;

  /// The system content's `eventKind` (`SystemContent.event_kind`, e.g.
  /// `relation.friendship_established`). A kind the kit names reads in the
  /// reader's language instead of [text] ([flareNotificationText]).
  final String? eventKind;
  @override
  String get type => 'notification';
}

enum FlarePlaceholderKind { hidden, unknown, unsupported, expired }

class FlarePlaceholderContent extends FlareMessageContent {
  const FlarePlaceholderContent(
    this.label, {
    this.description,
    this.kind = FlarePlaceholderKind.unknown,
  });
  final String label;
  final String? description;
  final FlarePlaceholderKind kind;
  @override
  String get type => 'placeholder';
}

/// Read-only poll data; absent results are not rendered as zero-percent votes.
class FlarePollContent extends FlareMessageContent {
  const FlarePollContent({
    required this.id,
    required this.title,
    this.options = const [],
    this.subtitle,
    this.rules,
  });
  final String id;
  final String title;
  final List<String> options;
  final String? subtitle;

  /// The projected number of people is distinct from the number of votes.
  final ({bool multiple, bool anonymous, int participantCount})? rules;
  @override
  String get type => 'vote';
}

class FlareTaskContent extends FlareMessageContent {
  const FlareTaskContent({
    required this.id,
    required this.title,
    this.detail = '',
    this.done = false,
  });
  final String id;
  final String title;
  final String detail;
  final bool done;
  @override
  String get type => 'task';
}

class FlareCalendarContent extends FlareMessageContent {
  const FlareCalendarContent({
    required this.id,
    required this.title,
    this.timeRange = '',
  });
  final String id;
  final String title;
  final String timeRange;
  @override
  String get type => 'schedule';
}

class FlareMiniAppContent extends FlareMessageContent {
  const FlareMiniAppContent({
    required this.appId,
    required this.title,
    this.pagePath = '',
    this.thumbnailUrl = null,
    this.description = null,
  });
  final String appId;
  final String title;
  final String pagePath;
  final String? thumbnailUrl;
  final String? description;
  @override
  String get type => 'miniProgram';
}

class FlareAnnouncementContent extends FlareMessageContent {
  const FlareAnnouncementContent({
    required this.id,
    required this.title,
    this.body = '',
  });
  final String id;
  final String title;
  final String body;
  @override
  String get type => 'announcement';
}

/// Unknown product content only. Stable built-ins use their typed models.
class FlareGenericContent extends FlareMessageContent {
  const FlareGenericContent({
    required this.contentType,
    required this.label,
    this.summary,
    this.itemCount = 0,
    this.payloadJson,
  });
  final String contentType;
  final String label;

  /// The localized stored preview. The card renderer keeps [label] as its title.
  final String? summary;

  /// Opaque data for a scoped renderer. The kit never evaluates it.
  final String? payloadJson;

  /// How many things this content carries, for the types whose one-line
  /// summary is a count rather than a name — forwarded messages, an album.
  /// 0 means "not a counted type, or the count is unknown".
  final int itemCount;
  @override
  String get type => contentType;
}

/// Status of a media (image/video/file) download: what the media's key shows.
/// [idle], [failed] and [moved] offer the download, [downloading] shows
/// progress, and [done] means the file is saved on this device, so the key
/// shows it in its folder instead. A [failed] download and a saved file found
/// [moved] (gone from where it was saved) also say so where the media is
/// drawn, with the save again beside it — no toast. [unavailable] hides
/// save, retry and reveal until the host allows media actions again.
enum FlareMediaDownloadStatus {
  idle,
  downloading,
  done,
  failed,
  moved,
  unavailable,
}

class FlareMediaDownloadState {
  const FlareMediaDownloadState({
    this.status = FlareMediaDownloadStatus.idle,
    this.progressPct = 0,
    this.fileName,
    this.onCancel,
  });
  final FlareMediaDownloadStatus status;

  /// Name of a verified local copy, never a remote address.
  final String? fileName;

  /// Only while a transfer can be cancelled, null awaiting acknowledgement.
  final void Function()? onCancel;

  /// 0–100.
  final int progressPct;

  bool get isDownloading => status == FlareMediaDownloadStatus.downloading;

  bool get isUnavailable => status == FlareMediaDownloadStatus.unavailable;

  /// The file is saved on this device: its key shows it in its folder.
  bool get isSaved => status == FlareMediaDownloadStatus.done;

  @override
  bool operator ==(Object other) =>
      other is FlareMediaDownloadState &&
      other.status == status &&
      other.fileName == fileName &&
      other.onCancel == onCancel &&
      other.progressPct == progressPct;

  @override
  int get hashCode => Object.hash(status, progressPct, fileName, onCancel);
}
