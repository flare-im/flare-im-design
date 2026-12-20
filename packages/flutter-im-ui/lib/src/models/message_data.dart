import '../components/flare_message_status.dart';
import 'directory_data.dart' show FlareReactionGroup;
import 'display_name.dart' show FlareDisplayName;
import 'group_management.dart';
import 'image_copy.dart';
import 'message_content.dart';
import 'message_card_presentation.dart';
import 'message_lifecycle.dart';
import 'message_surface.dart' show FlareMessageReadSummary;

/// What a message replies to: the composer's reply strip before sending, the
/// quote at the top of a sent bubble after. [messageId] is the quoted
/// message's id in the core; the row drawn from that message answers to it
/// ([FlareMessageData.serverId]), so a quote locates the original without the
/// host translating anything.
class FlareReplyTarget {
  const FlareReplyTarget({
    required this.senderName,
    required this.summary,
    this.messageId,
    this.senderId,
    this.sender,
    this.quotedImage,
  });
  final String senderName;
  final String summary;
  final String? messageId;
  final FlareQuotedImagePreview? quotedImage;

  /// The quoted message's sender id: with no name, the quote reads 「用户 9876」
  /// by its tail ([flareQuoteSenderText]).
  final String? senderId;

  /// The core's projected name for the quoted message's sender; written before
  /// [senderName] when given.
  final FlareDisplayName? sender;
}

/// Neutral, presentational data for one message in a thread — the spec's
/// `Message` type as consumed by `FlareMessageBubble` / `FlareMessageList`.
/// The host maps authoritative message data into this presentation model.
class FlareMessageData {
  const FlareMessageData({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.content,
    this.serverId,
    this.senderAvatarUrl,
    this.senderAvatarLocalPath,
    this.senderRole,
    this.timeLabel = '',
    this.sentAtMs = 0,
    this.status = FlareMessageDeliveryStatus.sent,
    this.lifecycle,
    this.edited = false,
    this.reactions = const [],
    this.replyTo,
    this.uploadProgress,
    this.uploadPaused = false,
    this.readSummary,
    this.cardPresentation,
  });

  final String id;

  /// This row's id in the core, when the host draws the row under a different
  /// [id]: a message this device sent keeps its client id as the row id across
  /// the send acknowledgement, while a quote of it carries the server id. The
  /// list matches a quote against both, so a host fills this in for every row
  /// and translates nothing; null when the row has no other id.
  final String? serverId;
  final String senderId;
  final String senderName;
  final String? senderAvatarUrl;
  final String? senderAvatarLocalPath;
  final FlareGroupMemberRole? senderRole;
  final FlareMessageContent content;
  final FlareMessageCardPresentation? cardPresentation;

  /// Pre-formatted send time (e.g. "14:32").
  final String timeLabel;
  final int sentAtMs;

  /// Receipt status (the core SDK's MessageReceiptView.status); only surfaced
  /// on the current user's own messages. Five states: there is no delivered
  /// one (`spec/message-receipt-vectors.json`).
  final FlareMessageDeliveryStatus status;
  final FlareMessageLifecycle? lifecycle;
  final bool edited;

  /// Aggregated reactions shown under the bubble; empty shows none.
  final List<FlareReactionGroup> reactions;

  /// The message this one quotes, drawn at the top of the bubble.
  final FlareReplyTarget? replyTo;

  /// How much of this message's media has been uploaded (0–100) while it is
  /// uploading; null when nothing is. The bubble draws it as a bar with the
  /// percent (`FlareUploadProgress`), the same as the Vue kit's
  /// `localState.uploadProgress`.
  final int? uploadProgress;
  final bool uploadPaused;

  /// The core SDK's group read summary of the viewer's own message
  /// (MessageReceiptView.readSummary): with status sent or read it replaces
  /// the check with "N 人未读" / "全部已读". Null in single chats, in groups
  /// above the large-group threshold and before the data exists.
  final FlareMessageReadSummary? readSummary;

  /// System/notification lines render centred, without a bubble.
  bool get isSystem => content is FlareNotificationContent;

  /// Only the protected viewer may access these messages, even before expiry.
  bool get isEphemeral =>
      (lifecycle?.ephemeral ?? FlareMessageEphemeralState.none) !=
      FlareMessageEphemeralState.none;

  /// A recalled message renders as a notice in place of its content (lifecycle
  /// mutation outranks everything).
  bool get isRecalled =>
      lifecycle?.mutation == FlareMessageMutationState.recalled;

  /// A deleted message renders as the centred "消息已删除" notice.
  bool get isDeleted =>
      lifecycle?.mutation == FlareMessageMutationState.deleted;
}
