part of 'flare_message_content_view.dart';

/// Context passed to every content renderer.
class FlareContentContext {
  const FlareContentContext({
    required this.self,
    this.previewMode = false,
    this.senderId,
    this.senderName,
    this.messageId,
    this.conversationId,
    this.mediaState,
    this.onMediaAction,
    this.onOpenLink,
    this.onLocate,
    this.selectionMode = false,
    this.surface,
  });

  final bool self;
  final bool previewMode;

  /// The row is in multi-select: every control in the content is inert and a
  /// tap goes to the row (spec MessageContentView `selectionMode`). The kit
  /// already ignores pointers then; a builder uses it to draw its controls
  /// disabled.
  final bool selectionMode;

  /// The surface the row draws the content on; a card builder's shell is the
  /// card surface itself (nothing is drawn around it).
  final FlareMessageSurface? surface;

  /// The message's sender id. Null outside a message row.
  final String? senderId;

  /// The display name the host gave the message's sender, trimmed; null when
  /// empty. Never the id or a placeholder word: a builder chooses its own
  /// wording when there is no name.
  final String? senderName;

  /// The message being drawn: its server id when it has one (what the SDK and
  /// plugins key by), else its client id. Null outside a message row.
  final String? messageId;

  /// The conversation the message is in, when the host or list knows it.
  final String? conversationId;
  final FlareMediaDownloadState? mediaState;

  /// Host handles every media tap (image, video, voice, file…). Without it the
  /// kit opens images and videos in its own viewer and plays voice messages in
  /// place; files go to `FlareMessageContentView.onOpenFile`, links to
  /// `onOpenLink`, and locations to `onLocationOpen` (else their map link to
  /// `onOpenLink`).
  final void Function(FlareMessageContent content)? onMediaAction;

  /// Host opens a link tapped in a text body or on a link card. The kit never
  /// leaves the app itself, and only hands over an address that passed
  /// `safeExternalUrl`, so a `javascript:` link never reaches the host.
  final ValueChanged<String>? onOpenLink;

  /// Host focuses/locates this message (e.g. from a link card).
  final VoidCallback? onLocate;
}

/// A builder products register for a custom content [type].
typedef FlareContentBuilder =
    Widget Function(
      BuildContext context,
      FlareMessageContent content,
      FlareContentContext ctx,
    );

/// Extension callback ownership follows the widget tree and its session.
///
/// [surfaces] registers the surface of a content key the kit does not know
/// (`spec/message-surface-vectors.json` rules.registration): `card` or
/// `bareMedia`. Every custom and plugin content (`custom`, `custom:<subtype>`)
/// is already a card by default — red packets and all plugin cards — so a host
/// registers only a new kind of content, such as a bare animated picture. A
/// key is the content type with its subtype (`custom:acme.gif`) or the type
/// alone (`custom`); the longer key wins.
class FlareContentScope extends InheritedWidget {
  const FlareContentScope({
    super.key,
    required this.builders,
    this.onOpenEphemeral,
    this.surfaces = const <String, FlareMessageSurface>{},
    required super.child,
  });
  final Map<String, FlareContentBuilder> builders;

  /// Only an incoming, active card offers this explicit action. Null offline.
  final ValueChanged<FlareMessageData>? onOpenEphemeral;
  final Map<String, FlareMessageSurface> surfaces;
  static FlareContentBuilder? lookup(BuildContext context, String type) =>
      context
          .dependOnInheritedWidgetOfExactType<FlareContentScope>()
          ?.builders[type];

  /// The builder that draws [type]: its full key first (`custom:acme.poll`),
  /// then the content type before `:` (`custom`); for each key the nearest
  /// scope, then the global [FlareContentRegistry].
  static FlareContentBuilder? builderFor(BuildContext context, String type) {
    final colon = type.indexOf(':');
    for (final key in [type, if (colon > 0) type.substring(0, colon)]) {
      final builder = lookup(context, key) ?? FlareContentRegistry.lookup(key);
      if (builder != null) return builder;
    }
    return null;
  }

  /// The surface registered for [type]: its full key first, then the content
  /// type before `:`; for each key the nearest scope that knows it decides,
  /// then the global [FlareContentRegistry].
  static FlareMessageSurface? surfaceFor(BuildContext context, String type) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<FlareContentScope>();
    final colon = type.indexOf(':');
    for (final key in [type, if (colon > 0) type.substring(0, colon)]) {
      if (scope != null &&
          (scope.surfaces.containsKey(key) ||
              scope.builders.containsKey(key))) {
        return scope.surfaces[key];
      }
      if (FlareContentRegistry._knows(key)) {
        return FlareContentRegistry.surfaceOf(key);
      }
    }
    return null;
  }

  /// The surface [message] is drawn on (`flareMessageSurface` with the
  /// registration for its content).
  static FlareMessageSurface surfaceOf(
    BuildContext context,
    FlareMessageData message,
  ) => flareMessageSurface(
    flareMessageSurfaceInputOf(
      message,
      registered:
          surfaceFor(context, message.content.type) ??
          (message.cardPresentation != null && !message.isEphemeral
              ? FlareMessageSurface.card
              : null),
    ),
  );

  @override
  bool updateShouldNotify(FlareContentScope oldWidget) =>
      builders != oldWidget.builders ||
      onOpenEphemeral != oldWidget.onOpenEphemeral ||
      !mapEquals(surfaces, oldWidget.surfaces);
}
