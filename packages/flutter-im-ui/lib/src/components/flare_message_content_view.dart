import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'flare_link_mismatch.dart';
import 'flare_media_controller.dart';
import 'flare_message_bodies.dart';
import 'flare_image_group_message.dart';
import 'flare_rich_text_message.dart';
import '../models/location.dart';
import '../platform/flare_platform.dart';
import '../models/message_content.dart';
import 'flare_media_image.dart';
import 'flare_message_card_shell.dart';
import 'flare_storage_usage.dart' show formatBytes;
import '../models/message_data.dart';
import '../models/message_preview.dart' show flareNotificationText;
import '../models/message_surface.dart';
import '../models/url_safety.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';
import 'flare_unknown_message.dart';
import 'media_issue.dart';
import 'flare_forward_message.dart';
import '../models/forward_record.dart';

part 'flare_message_content_scope.dart';

/// Registry for product content types (`vote`, `task`, …). Built-in types are
/// rendered directly by [FlareMessageContentView]; register a builder to add or
/// override a type, with [surface] for a new kind of content that is not a
/// card (see [FlareContentScope.surfaces]).
abstract final class FlareContentRegistry {
  static final Map<String, FlareContentBuilder> _builders = {};
  static final Map<String, FlareMessageSurface> _surfaces = {};

  static void register(
    String type,
    FlareContentBuilder builder, {
    FlareMessageSurface? surface,
  }) {
    _builders[type] = builder;
    if (surface != null) {
      _surfaces[type] = surface;
    } else {
      _surfaces.remove(type);
    }
  }

  static void unregister(String type) {
    _builders.remove(type);
    _surfaces.remove(type);
  }

  static FlareContentBuilder? lookup(String type) => _builders[type];

  /// The surface registered with the builder for [type].
  static FlareMessageSurface? surfaceOf(String type) => _surfaces[type];

  static bool _knows(String type) =>
      _builders.containsKey(type) || _surfaces.containsKey(type);
}

/// Content-type dispatcher — renders a message body by type. Spec:
/// Message/MessageContentView (`FlareMessageContentView`).
///
/// With [onMediaAction] the host takes every media tap. Without it, an image
/// opens in [FlareImagePreview] (full size, else the thumbnail), a video in
/// [FlareVideoPlayer], and a voice message plays in place through the nearest
/// [FlareMediaController] — the one `FlareMessageList` provides, so one voice
/// message plays at a time. A file tap then goes to [onOpenFile] and a link
/// (in a text body or on a link card) to [onOpenLink]. A location goes to
/// [onLocationOpen]; without it the kit hands the platform's default map link
/// (Apple Maps on iOS and macOS, a `geo:` URI on Android, the provider's web
/// map elsewhere — `spec/location-vectors.json`) to [onOpenLink]. A person's
/// card reports its user id to [onCardOpen]. The kit never leaves the app
/// itself.
///
/// A poll's options and a task's checkbox are controls only with [onVote] and
/// [onTaskToggle]; without them the bodies are read-only.
class FlareMessageContentView extends StatelessWidget {
  const FlareMessageContentView({
    super.key,
    required this.content,
    this.self = false,
    this.previewMode = false,
    this.senderId,
    this.senderName,
    this.messageId,
    this.rendererMessageId,
    this.conversationId,
    this.mediaState,
    this.onMediaAction,
    this.onOpenFile,
    this.onOpenLink,
    this.onLocate,
    this.onVote,
    this.onPollDetails,
    this.onTaskToggle,
    this.onCardOpen,
    this.onLocationOpen,
    this.onMediaDownload,
    this.onMediaReveal,
    this.uploading = false,
    this.surface,
    this.failed = false,
    this.selectionMode = false,
    this.canCopy = false,
  });

  final FlareMessageContent content;

  /// The surface the content is drawn on (`spec/message-surface-vectors.json`).
  /// Only a [FlareMessageSurface.bubble] takes the bubble's text colours; a
  /// built-in card body gets the kit card shell ([FlareMessageCardShell]) as
  /// its surface. Null derives it from the content alone.
  final FlareMessageSurface? surface;

  /// The viewer's own message failed: on a bubble the text takes the failed
  /// colours (`message.failed.*`).
  final bool failed;

  /// The row is in multi-select: the content is inert and a tap goes to the
  /// row, which toggles its selection.
  final bool selectionMode;
  final bool canCopy;

  /// This device's own message whose media is still uploading
  /// (`FlareMessageData.uploadProgress`). Its pictures may then come from the
  /// file on this device, and nothing opens or plays until the upload is done:
  /// the addresses the players need do not exist yet.
  final bool uploading;
  final bool self;
  final bool previewMode;

  /// The sender's id, handed to a custom builder as
  /// `FlareContentContext.senderId`.
  final String? senderId;

  /// The sender's display name; a custom builder gets it trimmed, and null
  /// when empty (`FlareContentContext.senderName`).
  final String? senderName;

  /// The message [content] belongs to; keeps a voice message's playback
  /// state across list refreshes.
  final String? messageId;

  /// The id custom builders receive as `FlareContentContext.messageId`: the
  /// server id when the row has one. Defaults to [messageId].
  final String? rendererMessageId;

  /// The conversation the message is in, for custom builders.
  final String? conversationId;
  final FlareMediaDownloadState? mediaState;
  final void Function(FlareMessageContent content)? onMediaAction;

  /// A file tap when there is no [onMediaAction]: the host opens the file
  /// (after `safeExternalUrl` for a remote one) while images, videos and voice
  /// keep the kit defaults. Without either, a file does nothing.
  final ValueChanged<FlareFileContent>? onOpenFile;

  /// A link tapped in a text body or on a link card. The kit checks the
  /// address with `safeExternalUrl` first: only `http` and `https` reach the
  /// host, which opens it (the kit never leaves the app itself). A location
  /// card without [onLocationOpen] hands over the map link the kit built from
  /// its coordinate, which on Android is a `geo:` URI.
  final ValueChanged<String>? onOpenLink;
  final VoidCallback? onLocate;

  /// A tapped poll option, by its index.
  final ValueChanged<int>? onVote;
  final VoidCallback? onPollDetails;

  /// A tapped task checkbox, with the done state the user asks for.
  final ValueChanged<bool>? onTaskToggle;

  /// A tapped person's card, with its user id: the host opens the profile.
  /// A card without a user id, or without this, only displays.
  final ValueChanged<String>? onCardOpen;

  /// A tapped location card. Without it the default map link of the platform
  /// goes to [onOpenLink]; without either the card only displays.
  final ValueChanged<FlareLocationContent>? onLocationOpen;

  /// The download key of a file card, of the kit's image preview (with the
  /// picture on screen) and of its video player; without it none of them has
  /// a download key. Inside a [FlareMessageList] a picture opens the
  /// conversation's gallery, whose key saves each picture through the list's
  /// handler instead.
  final ValueChanged<FlareMessageContent>? onMediaDownload;

  /// The folder key that replaces the download key once [mediaState] says the
  /// media is saved on this device: the host shows the file in its folder, or
  /// — when the file is gone — sets the state back so the key offers the
  /// download again. Without it a saved media has no key.
  final ValueChanged<FlareMessageContent>? onMediaReveal;

  /// The surface when none is given: the content alone, as if unquoted.
  FlareMessageSurface _surface(BuildContext context) {
    final given = surface;
    if (given != null) return given;
    final key = flareMessageContentKey(content);
    final loneEmoji = flareIsLoneEmojiContent(content);
    return flareMessageSurface(
      FlareMessageSurfaceInput(
        contentType: loneEmoji ? 'text' : key.contentType,
        subtype: key.subtype,
        loneEmoji: loneEmoji,
        hasCaption:
            content is FlareVideoContent &&
            flareMediaCaption(content).isNotEmpty,
        registered: FlareContentScope.surfaceFor(context, content.type),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surface = _surface(context);
    final name = senderName?.trim() ?? '';
    final ctx = FlareContentContext(
      self: self,
      previewMode: previewMode,
      senderId: senderId,
      senderName: name.isEmpty ? null : name,
      messageId: rendererMessageId ?? messageId,
      conversationId: conversationId,
      mediaState: mediaState,
      onMediaAction: onMediaAction,
      onOpenLink: onOpenLink,
      onLocate: onLocate,
      selectionMode: selectionMode,
      surface: surface,
    );

    final custom = FlareContentScope.builderFor(context, content.type);
    if (custom != null) {
      final child = custom(context, content, ctx);
      return IgnorePointer(
        ignoring: selectionMode || previewMode,
        child: previewMode ? ExcludeFocus(child: child) : child,
      );
    }

    final colors = FlareColors.of(context);
    Widget body = _withMediaCaption(_body(context, surface));
    if (surface == FlareMessageSurface.bubble) {
      // The same content bodies serve standalone previews and runtime
      // bubbles. Only a bubble scopes its foreground here; on a card or bare
      // media the body keeps the neutral palette of its own surface. Text and
      // rich text read their side's foreground, so inside the bubble both
      // sides are the bubble's: a failed message's failure surface reaches
      // them too.
      final foreground = failed
          ? colors.messageFailedForeground
          : self
          ? colors.messageOutgoingForeground
          : colors.messageIncomingForeground;
      body = FlareTheme(
        colors: colors.copyWith(
          textPrimary: foreground,
          textSecondary: foreground,
          textTertiary: foreground.withValues(alpha: 0.8),
          messageOutgoingForeground: foreground,
          messageIncomingForeground: foreground,
          primary: self && !failed ? foreground : colors.primaryText,
        ),
        child: IconTheme(
          data: IconThemeData(color: foreground, size: FlareSizes.iconSizeMd),
          child: body,
        ),
      );
    } else if (surface == FlareMessageSurface.card && _needsCardShell) {
      body = FlareMessageCardShell(
        maxWidth: switch (content) {
          FlareCardContent(
            kind: FlareCardKind.personal || FlareCardKind.group,
          ) =>
            FlareSizes.componentPersonalCardWidth,
          _ => FlareSizes.componentRichCardWidth,
        },
        // The prototype's file card sits snug around its badge and save key.
        padding: switch (content) {
          FlareFileContent() => const EdgeInsetsDirectional.fromSTEB(
            5,
            6,
            8,
            6,
          ),
          FlarePollContent() => EdgeInsets.zero,
          _ => const EdgeInsets.all(FlareSizes.spacingMd),
        },
        child: body,
      );
      if (content
          case FlareGenericContent(
            :final contentType,
            :final label,
            :final summary,
          )
          when contentType.startsWith('custom:') &&
              label.trim().isNotEmpty &&
              summary?.trim().isNotEmpty == true) {
        body = FlareTheme(
          colors: colors.copyWith(
            bgPrimary: colors.bgTertiary,
            borderPrimary: Colors.transparent,
          ),
          child: body,
        );
      }
    }
    return IgnorePointer(ignoring: selectionMode, child: body);
  }

  String? _pollRules(FlarePollContent content, FlareStrings strings) {
    final rules = content.rules;
    if (rules == null || rules.participantCount < 0) return content.subtitle;
    return [
      rules.multiple ? strings.pollRuleMultiple : strings.pollRuleSingle,
      rules.anonymous ? strings.pollRuleAnonymous : strings.pollRuleIdentified,
      strings.pollRuleParticipants.replaceFirst(
        '{count}',
        '${rules.participantCount}',
      ),
    ].join(' · ');
  }

  Widget _referenceCard(
    BuildContext context,
    String title,
    String body,
    String icon,
    String label,
    VoidCallback? open,
  ) => FlareLinkCardMessage(
    title: title,
    description: body,
    descriptionMaxLines: null,
    source: label,
    sourceIcon: icon,
    sourceTrailingLabel: open == null
        ? FlareStrings.of(context).pollMessageReadOnly
        : null,
    onOpen: open,
  );

  Widget _withMediaCaption(Widget media) {
    final caption = flareMediaCaption(content);
    if (caption.isEmpty) return media;
    final words = Builder(
      builder: (context) => Text(
        caption,
        style: TextStyle(
          color: FlareColors.of(context).textPrimary,
          fontSize: FlareSizes.fontSizeSm,
          height: 1.45,
        ),
      ),
    );
    return Builder(
      builder: (context) {
        final colors = FlareColors.of(context);
        final radius = BorderRadius.circular(FlareSizes.radiusCard);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: colors.bgPrimary,
            borderRadius: radius,
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border.all(color: colors.borderSecondary),
              borderRadius: radius,
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  media,
                  ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.all(FlareSizes.spacingSm),
                      child: words,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Built-in card bodies that have no shell of their own: the kit card shell
  /// is their surface. A location card and a red packet bring their own.
  Widget _placeholder(BuildContext context, FlarePlaceholderContent content) {
    final colors = FlareColors.of(context);
    final unsupported = content.kind == FlarePlaceholderKind.unsupported;
    final foreground = unsupported
        ? colors.textSecondary
        : self
        ? colors.messageOutgoingForeground
        : colors.textPrimary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: FlareSizes.spacingSm,
      children: [
        FlareIcon(
          switch (content.kind) {
            FlarePlaceholderKind.hidden => 'eye-off',
            FlarePlaceholderKind.unknown => 'error',
            FlarePlaceholderKind.unsupported => 'info',
            FlarePlaceholderKind.expired => 'clock',
          },
          size: FlareSizes.iconSizeMd,
          color: foreground,
        ),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                content.label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: unsupported ? FontWeight.w400 : FontWeight.w600,
                ),
              ),
              if (content.description case final detail? when detail.isNotEmpty)
                Text(
                  detail,
                  style: TextStyle(
                    color: foreground.withValues(alpha: .8),
                    fontSize: FlareSizes.fontSizeSm,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  bool get _needsCardShell => switch (content) {
    FlareLocationContent() => false,
    // A forward record draws its own: the card, or the one item inline.
    FlareForwardContent() => false,
    FlareImageContent() ||
    FlareVideoContent() ||
    FlareStickerContent() ||
    FlareEmojiContent() => false,
    _ => true,
  };

  /// Reports a tapped link to the host, but only an address the chat may open
  /// (`safeExternalUrl`): `javascript:` and friends never leave the kit.
  void _openLink(String raw) {
    final url = safeExternalUrl(raw);
    if (url != null) onOpenLink?.call(url);
  }

  Widget _linkCard(BuildContext context, FlareLinkCardContent card) {
    final url = safeExternalUrl(card.url);
    final title = card.title.trim();
    final titleClaimsAddress =
        RegExp(r'^https?://', caseSensitive: false).hasMatch(title) ||
        !RegExp(r'\s').hasMatch(title);
    final mismatch = url == null
        ? null
        : FlareLinkMismatch.check(url, [
            card.siteName,
            if (titleClaimsAddress) title,
          ]);
    final strings = FlareStrings.of(context);
    final uri = url == null ? null : Uri.parse(url);
    final site = card.siteName?.trim() ?? '';
    final path = uri?.path == '/' ? '' : uri?.path ?? '';
    final host =
        uri?.host.replaceFirst(RegExp(r'^www\.', caseSensitive: false), '') ??
        '';
    final address =
        '$host$path${uri?.hasQuery == true ? '?' + uri!.query : ''}';
    final footer = mismatch != null
        ? strings.linkCardViewAddress
        : site.isNotEmpty && uri != null
        ? [
            site,
            if (card.readingTimeLabel case final time? when time.isNotEmpty)
              time,
          ].join(' · ')
        : address.length > 54
        ? '${address.substring(0, 52)}…'
        : address;
    final open =
        onLocate ??
        (mismatch != null
            ? () => mismatch.show(context)
            : url == null
            ? null
            : onMediaAction != null
            ? () => onMediaAction!(card)
            : onOpenLink != null
            ? () => onOpenLink!(url)
            : null);
    return FlareLinkCardMessage(
      title: title.isNotEmpty
          ? title
          : mismatch == null
          ? (url ?? (site.isEmpty ? strings.previewLink : site))
          : mismatch.source,
      description: card.description,
      thumb: mismatch == null ? card.imageUrl : null,
      source: mismatch == null
          ? (card.imageUrl?.isNotEmpty == true ? '' : site)
          : FlareAppStrings.of(context).chatLinkSourceWarning,
      warning: mismatch != null,
      domain: footer,
      onOpen: open,
    );
  }

  /// A media body while its upload runs: drawn like the finished one (a
  /// picture from the local file, the video or voice card) but inert.
  Widget? _uploadingBody(BuildContext context) => switch (content) {
    FlareImageContent c => _imageBubble(
      context,
      c,
      src: c.thumbnailUrl ?? c.url,
      allowLocalFile: true,
    ),
    FlareImageGroupContent c => FlareImageGroupMessage(
      images: c.images,
      description: c.description,
      self: self,
      allowLocalFile: true,
    ),
    FlareVideoContent c => FlareVideoMessage(
      poster: c.poster,
      alt: c.description,
      localVideoPath: c.localPath,
      duration: _duration(c.durationSec),
    ),
    FlareFileContent c => FlareFileMessage(
      name: c.name,
      size: formatBytes(c.sizeBytes) ?? '',
      ext: _ext(c.name),
    ),
    _ => null,
  };

  /// A picture message's frame: proportional within timeline metrics
  /// ([flareImageFrameSize]), top-aligned when a tall picture clamps to minWidth.
  static Widget _imageBubble(
    BuildContext context,
    FlareImageContent c, {
    required String src,
    required bool allowLocalFile,
    VoidCallback? onTap,
  }) {
    final metrics = FlareTimelineMetricsScope.maybeOf(context);
    final frame = flareImageFrameSize(
      metrics?.maxWidth ?? flareImageFrameMaxWidth,
      c.width,
      c.height,
      maxHeight: metrics?.maxHeight ?? flareImageFrameMaxHeight,
    );
    return FlareImageMessage(
      src: src,
      allowLocalFile: allowLocalFile,
      alt: c.alt,
      animated: c.animated,
      mimeType: c.mimeType,
      placeholderDataUrl: c.placeholderDataUrl,
      width: frame.width,
      height: frame.height,
      alignment: frame.tallCropped ? Alignment.topCenter : Alignment.center,
      tallCropped: frame.tallCropped,
      onTap: onTap,
    );
  }

  /// The live download state of this message for a viewer opened from it:
  /// the timeline's ([FlareMediaScope.downloadStateOf]) when there is one, so
  /// the viewer's key keeps up with a download started inside it; else a
  /// snapshot of [mediaState].
  ValueListenable<FlareMediaDownloadState?>? _liveState(BuildContext context) {
    final id = messageId;
    final live = id == null
        ? null
        : FlareMediaScope.downloadStateOf(context, id);
    if (live != null) return live;
    final state = mediaState;
    return state == null ? null : _FixedDownloadState(state);
  }

  Widget _body(BuildContext context, FlareMessageSurface surface) {
    // A lone emoji is bare media; quoted it is a line of text in a bubble.
    final bare = surface != FlareMessageSurface.bubble;
    VoidCallback? action(FlareMessageContent value) =>
        onMediaAction == null ? null : () => onMediaAction!(value);
    if (uploading) {
      final pending = _uploadingBody(context);
      if (pending != null) return pending;
    }
    final media = FlareMediaScope.maybeOf(context);
    final body = switch (content) {
      FlareTextContent c
          when bare &&
              c.mentions.isEmpty &&
              flareIsStandaloneEmojiMessage(c.text) =>
        FlareEmojiMessage(emoji: c.text.trim()),
      FlareTextContent c => FlareTextMessage(
        text: c.text,
        self: self,
        mentions: c.mentions,
        onLinkTap: _openLink,
      ),
      FlareRichTextContent c
          when bare &&
              c.title.trim().isEmpty &&
              flareIsStandaloneEmojiMessage(c.plainText) =>
        FlareEmojiMessage(emoji: c.plainText.trim()),
      FlareRichTextContent c => FlareRichTextMessage(
        key: ValueKey(messageId),
        canCopy: canCopy && !selectionMode && !previewMode,
        docJson: c.docJson,
        plainText: c.plainText,
        title: c.title,
        self: self,
        onLinkTap: _openLink,
      ),
      FlareEmojiContent c => FlareEmojiMessage(emoji: c.emoji),
      FlareStickerContent c => FlareStickerMessage(
        src: c.url,
        packageId: c.packageId,
        stickerId: c.stickerId,
        width: c.width,
        height: c.height,
        onTap: action(c),
      ),
      FlareImageContent c => _imageBubble(
        context,
        c,
        src: flarePictureSource(c).src,
        allowLocalFile: flarePictureSource(c).local,
        onTap:
            action(c) ??
            (flarePictureSource(c).src.isEmpty
                ? null
                : () => flareOpenImage(
                    context,
                    c,
                    messageId: messageId,
                    onDownload: onMediaDownload == null
                        ? null
                        : () => onMediaDownload!(c),
                    onReveal: onMediaReveal == null
                        ? null
                        : () => onMediaReveal!(c),
                    downloadState: _liveState(context),
                  )),
      ),
      FlareImageGroupContent c => _albumPress(
        context,
        FlareImageGroupMessage(
          images: c.images,
          description: c.description,
          self: self,
          onOpen: onMediaAction != null
              ? (index) => _openHostAlbum(context, c, index)
              : (index) => flareOpenImage(
                  context,
                  c.images[index],
                  messageId: messageId,
                  index: index,
                  onDownload: onMediaDownload == null
                      ? null
                      : () => onMediaDownload!(c.images[index]),
                ),
        ),
      ),
      FlareVideoContent c => FlareVideoMessage(
        poster: c.poster,
        alt: c.description,
        localVideoPath: c.localPath,
        duration: _duration(c.durationSec),
        // No address yet (the media is still being resolved): nothing plays.
        onPlay: c.url.trim().isEmpty && (c.localPath?.trim().isEmpty ?? true)
            ? action(c)
            : action(c) ??
                  () {
                    // A video and a voice message never talk over each other.
                    if (media != null) unawaited(media.stopVoice());
                    flarePresentVideo(
                      context,
                      c,
                      messageId: messageId,
                      onDownload: onMediaDownload == null
                          ? null
                          : () => onMediaDownload!(c),
                      onReveal: onMediaReveal == null
                          ? null
                          : () => onMediaReveal!(c),
                      downloadState: _liveState(context),
                    );
                  },
      ),
      FlareAudioContent c => FlareVoicePlaybackMessage(
        content: c,
        messageId: messageId,
        onPlay: action(c),
        outbound: self,
      ),
      FlareFileContent c => FlareFileMessage(
        name: c.name,
        size: formatBytes(c.sizeBytes) ?? '',
        ext: _ext(c.name),
        downloadState: mediaState,
        onOpen: action(c) ?? (onOpenFile == null ? null : () => onOpenFile!(c)),
        onDownload: onMediaDownload == null ? null : () => onMediaDownload!(c),
        onReveal: onMediaReveal == null ? null : () => onMediaReveal!(c),
      ),
      FlareLocationContent c => FlareLocationMessage(
        title: c.name,
        address: c.address == c.name ? '' : c.address,
        latitude: _coordinate(c).$1,
        longitude: _coordinate(c).$2,
        snapshotUrl: c.snapshotUrl,
        provider: c.provider,
        onOpen: _locationOpener(c, action(c)),
      ),
      FlareCardContent c => FlareContactMessage(
        name: c.title,
        // A person's or a group's card says only what the host may disclose.
        subtitle: c.kind == FlareCardKind.generic ? c.subtitle : c.sourceLabel,
        avatarUrl: c.imageUrl,
        userId: c.userId ?? '',
        kind: c.kind,
        onOpen: switch (c.kind) {
          FlareCardKind.personal =>
            (c.userId?.isNotEmpty ?? false) && onCardOpen != null
                ? (id) => onCardOpen!(id)
                : null,
          FlareCardKind.group => null,
          FlareCardKind.generic =>
            action(c) == null ? null : (_) => onMediaAction!(c),
        },
      ),
      FlareLinkCardContent c => _linkCard(context, c),
      FlarePollContent c => FlareVoteMessage(
        title: c.title,
        options: c.options.map((text) => FlareVoteOption(text)).toList(),
        total: _pollRules(c, FlareStrings.of(context)),
        onOpenDetails: onPollDetails,
        onSelect: onVote == null ? null : (_, index) => onVote!(index),
      ),
      FlareTaskContent c => FlareTaskMessage(
        title: c.title,
        meta: c.detail,
        done: c.done,
        onToggle: onTaskToggle == null ? null : () => onTaskToggle!(!c.done),
      ),
      FlareCalendarContent c => _referenceCard(
        context,
        c.title,
        c.timeRange,
        'calendar',
        FlareStrings.of(context).actionSchedule,
        action(c),
      ),
      FlareMiniAppContent c => FlareLinkCardMessage.miniProgram(c),
      FlareAnnouncementContent c => _referenceCard(
        context,
        c.title,
        c.body,
        'announcement',
        FlareStrings.of(context).actionAnnouncement,
        action(c),
      ),
      FlareNotificationContent c => FlareSystemMessage(
        text: flareNotificationText(c, FlareStrings.of(context)),
      ),
      FlarePlaceholderContent c => _placeholder(context, c),
      FlareForwardContent c => FlareForwardMessage(
        record: c,
        self: self,
        selectionMode: selectionMode,
      ),
      // Missing media is unavailable, never an unsupported message.
      FlareGenericContent c
          when _mediaUnavailableLine(c.contentType, FlareStrings.of(context)) !=
              null =>
        _MediaUnavailable(
          line: _mediaUnavailableLine(c.contentType, FlareStrings.of(context))!,
        ),
      FlareGenericContent c => FlareUnknownMessage(
        label: c.summary?.trim().isNotEmpty == true ? c.label : null,
        summary: c.summary,
        isSelf: self,
      ),
      _ => FlareUnknownMessage(isSelf: self),
    };
    // A save gone wrong says so under the media, with the save again; a file
    // card says it in its own line.
    final id = messageId;
    final issue = switch (content) {
      FlareImageContent() || FlareVideoContent()
          when flareMediaIssue(mediaState, FlareStrings.of(context)) != null =>
        FlareMediaIssueLine(
          state: mediaState,
          onRetry: onMediaDownload == null
              ? null
              : () => onMediaDownload!(content),
        ),
      FlareImageGroupContent c when id != null => FlareAlbumIssueLines(
        messageId: id,
        count: c.images.length,
        onRetry: onMediaDownload == null
            ? null
            : (i) => onMediaDownload!(c.images[i]),
      ),
      _ => null,
    };
    // A file card shows its own progress in its key.
    final downloading =
        mediaState?.isDownloading == true && content is! FlareFileContent;
    if (!downloading && issue == null) return body;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: issue == null
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        body,
        if (downloading)
          LinearProgressIndicator(
            value: mediaState!.progressPct.clamp(0, 100) / 100,
          ),
        ?issue,
      ],
    );
  }

  /// An album in a timeline tells it which picture a press is on, so the menu
  /// that press opens saves or locates that picture only.
  void _openHostAlbum(
    BuildContext context,
    FlareImageGroupContent album,
    int index,
  ) {
    final id = messageId;
    final press = FlareMediaScope.pressPictureOf(context);
    if (id != null) press?.call(id, index);
    try {
      onMediaAction?.call(album);
    } finally {
      if (id != null) press?.call(id, null);
    }
  }

  Widget _albumPress(BuildContext context, Widget album) {
    final id = messageId;
    final press = FlareMediaScope.pressPictureOf(context);
    if (id == null || press == null) return album;
    final open = context
        .getInheritedWidgetOfExactType<FlareMediaScope>()
        ?.openPictureMenu;
    return FlareAlbumPressScope(
      onPress: (index) => press(id, index),
      openMenu: open == null ? null : (index) => open(id, index),
      child: album,
    );
  }

  /// The coordinate a location card draws. The wire writes an absent
  /// coordinate as 0, 0: that pair is "no coordinate", not a place to open.
  static (double?, double?) _coordinate(FlareLocationContent c) =>
      c.latitude == 0 && c.longitude == 0
      ? (null, null)
      : (c.latitude, c.longitude);

  /// What a location tap does: the host's [onLocationOpen], then the media
  /// handler, then the platform's default map link through [onOpenLink].
  VoidCallback? _locationOpener(FlareLocationContent c, VoidCallback? media) {
    if (onLocationOpen != null) return () => onLocationOpen!(c);
    if (media != null) return media;
    final (lat, lng) = _coordinate(c);
    final links = flareLocationMapLinks(
      latitude: lat ?? double.nan,
      longitude: lng ?? double.nan,
      title: c.name,
      provider: c.provider,
    );
    final open = onOpenLink;
    if (links == null || open == null) return null;
    return () => open(links.forPlatform(flareTargetPlatform));
  }

  /// A video's length as its badge shows it; null when it is unknown, so the
  /// badge is left out rather than saying `00:00`.
  static String? _duration(int seconds) => seconds <= 0
      ? null
      : '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  /// The type label of a file card: the name's extension (1–5 letters or
  /// digits) in capitals, the rule the other kits use; null without one.
  static String? _ext(String name) {
    final match = RegExp(
      r'\.([a-z0-9]{1,5})$',
      caseSensitive: false,
    ).firstMatch(name);
    return match?.group(1)!.toUpperCase();
  }
}

/// A download state that does not change: a standalone body's snapshot for
/// the viewer it opens.
/// The words for a picture, a video or a voice message the host has no
/// address for, and the icon it is drawn with: still that kind of message,
/// never "unsupported". Null for any other wire type.
({String icon, String text})? _mediaUnavailableLine(
  String wireType,
  FlareStrings strings,
) => switch (wireType) {
  'image' => (icon: 'image', text: strings.mediaUnavailableImage),
  'video' => (icon: 'video', text: strings.mediaUnavailableVideo),
  'audio' || 'voice' => (icon: 'mic', text: strings.mediaUnavailableAudio),
  _ => null,
};

/// A picture, a video or a voice message with no address to load (the host
/// passes it as [FlareGenericContent] under its wire type): its icon and the
/// kit's words for why it is not there, on the media's tertiary ground.
/// Nothing to tap — there is nothing to retry from here — and a screen reader
/// hears the same line.
class _MediaUnavailable extends StatelessWidget {
  const _MediaUnavailable({required this.line});

  final ({String icon, String text}) line;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Semantics(
      container: true,
      label: line.text,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.bgTertiary,
          borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FlareSizes.spacingMd,
            vertical: FlareSizes.spacingSm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FlareIcon(
                line.icon,
                size: FlareSizes.iconSizeSm,
                color: colors.textTertiary,
              ),
              const SizedBox(width: FlareSizes.spacingXs),
              Flexible(
                child: Text(
                  line.text,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: FlareSizes.fontSizeSm,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FixedDownloadState implements ValueListenable<FlareMediaDownloadState?> {
  const _FixedDownloadState(this.value);

  @override
  final FlareMediaDownloadState? value;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
