/// A conversation's image gallery: the pictures a full-screen preview opened
/// from a timeline pages through. The rule is shared with the other three kits
/// (`spec/image-gallery-vectors.json`).
library;

import '../components/flare_media_image.dart' show flarePictureSource;
import 'message_content.dart';
import 'message_data.dart';

/// Download state of a single media item. Album pages have independent keys.
String? flareMediaDownloadStateKey(
  FlareMessageData message,
  FlareMessageContent content,
) {
  if (message.isEphemeral) return null;
  if (message.content case FlareImageGroupContent(:final images)) {
    if (content is! FlareImageContent) return null;
    final index = images.indexOf(content);
    return index < 0 ? null : flareAlbumPictureKey(message.id, index);
  }
  return switch (content) {
    FlareImageContent() ||
    FlareVideoContent() ||
    FlareAudioContent() ||
    FlareFileContent() => message.id,
    _ => null,
  };
}

/// The download state key of picture [index] of album message [messageId].
String flareAlbumPictureKey(String messageId, int index) =>
    '$messageId#image:$index';

/// Only show the final component of a host-resolved local path.
String? flareLocalFileName(String? path) {
  if (path == null || path.isEmpty) return null;
  final local = path.replaceAll('\\', '/');
  if (!local.startsWith('/') && !RegExp(r'^[A-Za-z]:/').hasMatch(local)) {
    return null;
  }
  final name = local.split('/').last;
  return name.isEmpty || name == '.' || name == '..' ? null : name;
}

/// One picture of the gallery: the message it belongs to, its place in that
/// message (an album's image index; 0 for an image message), and the picture.
class FlareImageGalleryItem {
  const FlareImageGalleryItem({
    required this.messageId,
    required this.index,
    required this.image,
    this.senderName,
    this.timeLabel,
  });

  final String messageId;
  final int index;
  final FlareImageContent image;

  /// Who sent the message and when, as the timeline shows them: the preview
  /// names them at its top.
  final String? senderName;
  final String? timeLabel;

  /// The address the preview loads: the host-resolved local copy
  /// ([FlareImageContent.localPath], not on the web), else the full-size
  /// image, else its thumbnail. A picture the SDK has cached may carry only
  /// its local copy and still belongs to the gallery.
  String get source => flarePictureSource(image, preferThumbnail: false).src;
}

/// Every picture of every image and album message in [messages] (timeline
/// order, oldest first), skipping recalled messages and pictures with nothing
/// to load.
List<FlareImageGalleryItem> flareImageGalleryItems(
  Iterable<FlareMessageData> messages,
) {
  final items = <FlareImageGalleryItem>[];
  for (final message in messages) {
    if (message.isRecalled || message.isDeleted || message.isEphemeral)
      continue;
    final images = switch (message.content) {
      FlareImageContent image => [image],
      FlareImageGroupContent album => album.images,
      _ => const <FlareImageContent>[],
    };
    for (var index = 0; index < images.length; index++) {
      final item = FlareImageGalleryItem(
        messageId: message.id,
        index: index,
        image: images[index],
        senderName: message.senderName,
        timeLabel: message.timeLabel,
      );
      if (item.source.isNotEmpty) items.add(item);
    }
  }
  return items;
}

/// Where a gallery of [items] starts for a tap on the picture at [index] of
/// message [messageId]; null when that picture is not in the gallery.
int? flareImageGalleryStart(
  List<FlareImageGalleryItem> items,
  String messageId,
  int index,
) {
  final at = items.indexWhere(
    (item) => item.messageId == messageId && item.index == index,
  );
  return at < 0 ? null : at;
}
