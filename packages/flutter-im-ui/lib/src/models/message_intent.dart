import 'dart:async';

import 'image_gallery.dart';
import 'message_content.dart';
import 'message_data.dart';

enum FlareMessageIntentAction {
  longPress,
  avatar,
  mediaOpen,
  openFile,
  openLink,
  mediaDownload,
  mediaReveal,
  retryImage,
  vote,
  taskToggle,
  cardOpen,
  locationOpen,
  resend,
  resumeUpload,
  cancelUpload,
  toggleSelect,
  swipeReply,
  reply,
  react,
  readReceiptOpen,
  locate,
  confirmAnnouncement,
  checkIn,
  openCheckInDetails,
  acceptSchedule,
  declineSchedule,
  joinChain,
  openMiniProgram,
  acceptGroupInvite,
  openPollDetails,
  openDiscussion,
  openDraft,
  renewDraft,
  openScheduleDetails,
  tentativeSchedule,
  openChainDetails,
  openAnnouncementDetails,
  openTaskDetails,
  completeTask,
  openTopic,
}

/// Message actions reach the host through one callback. Only a retry that
/// refreshes a failed image has a result for the list to consume.
typedef FlareMessageIntentHandler =
    FutureOr<FlareImageContent?> Function(FlareMessageIntent intent);

sealed class FlareMessageIntent {
  const FlareMessageIntent(this.action, this.message);

  final FlareMessageIntentAction action;
  final FlareMessageData message;
  String get messageId => message.id;
}

final class FlareRowIntent extends FlareMessageIntent {
  const FlareRowIntent(super.action, super.message);
}

final class FlareMessageMediaIntent extends FlareMessageIntent {
  const FlareMessageMediaIntent(
    super.action,
    super.message,
    this.content, {
    int? pictureIndex,
  }) : _pictureIndex = pictureIndex;

  final FlareMessageContent content;
  final int? _pictureIndex;

  int? get pictureIndex {
    if (_pictureIndex != null) return _pictureIndex;
    if (message.content case FlareImageGroupContent(:final images)) {
      if (content is! FlareImageContent) return null;
      final index = images.indexOf(content as FlareImageContent);
      return index < 0 ? null : index;
    }
    return content is FlareImageContent ? 0 : null;
  }
}

final class FlareRetryImageIntent extends FlareMessageIntent {
  const FlareRetryImageIntent(FlareMessageData message, this.picture)
    : super(FlareMessageIntentAction.retryImage, message);

  final FlareImageGalleryItem picture;
}

final class FlareOpenFileIntent extends FlareMessageIntent {
  const FlareOpenFileIntent(FlareMessageData message, this.file)
    : super(FlareMessageIntentAction.openFile, message);

  final FlareFileContent file;
}

final class FlareOpenMessageLinkIntent extends FlareMessageIntent {
  const FlareOpenMessageLinkIntent(FlareMessageData message, this.url)
    : super(FlareMessageIntentAction.openLink, message);

  final String url;
}

final class FlareVoteIntent extends FlareMessageIntent {
  const FlareVoteIntent(FlareMessageData message, this.optionIndex)
    : super(FlareMessageIntentAction.vote, message);

  final int optionIndex;
}

final class FlareTaskToggleIntent extends FlareMessageIntent {
  const FlareTaskToggleIntent(FlareMessageData message, this.done)
    : super(FlareMessageIntentAction.taskToggle, message);

  final bool done;
}

final class FlareOpenContactCardIntent extends FlareMessageIntent {
  const FlareOpenContactCardIntent(FlareMessageData message, this.userId)
    : super(FlareMessageIntentAction.cardOpen, message);

  final String userId;
}

final class FlareOpenLocationIntent extends FlareMessageIntent {
  const FlareOpenLocationIntent(FlareMessageData message, this.location)
    : super(FlareMessageIntentAction.locationOpen, message);

  final FlareLocationContent location;
}

final class FlareReactIntent extends FlareMessageIntent {
  const FlareReactIntent(FlareMessageData message, this.emoji)
    : super(FlareMessageIntentAction.react, message);

  final String emoji;
}

final class FlareLocateMessageIntent extends FlareMessageIntent {
  const FlareLocateMessageIntent(FlareMessageData message, this.targetMessageId)
    : super(FlareMessageIntentAction.locate, message);

  final String targetMessageId;
}
