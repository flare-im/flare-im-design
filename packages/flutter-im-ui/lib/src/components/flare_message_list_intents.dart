part of 'flare_message_list.dart';

extension _FlareMessageListIntents on _FlareMessageListState {
  bool _allows(FlareMessageIntentAction action) =>
      widget.availableIntents.contains(action);

  void _sendIntent(FlareMessageIntent intent) {
    if (_allows(intent.action)) widget.onIntent?.call(intent);
  }

  ValueChanged<FlareMessageData>? _rowAction(FlareMessageIntentAction action) {
    if (!_allows(action)) return null;
    return (message) => _sendIntent(FlareRowIntent(action, message));
  }

  void Function(FlareMessageData, FlareMessageContent)? _mediaAction(
    FlareMessageIntentAction action,
  ) {
    if (!_allows(action)) return null;
    return (message, content) => _sendIntent(
      FlareMessageMediaIntent(
        action,
        message,
        content,
        pictureIndex: action == FlareMessageIntentAction.mediaOpen
            ? _pressedPictureOf(message)
            : null,
      ),
    );
  }

  void _emitReaction(FlareMessageData message, String emoji) =>
      _sendIntent(FlareReactIntent(message, emoji));

  Future<FlareImageContent?> _retryGalleryPicture(
    FlareImageGalleryItem picture,
  ) async {
    final target = _galleryTarget(picture);
    if (target == null) return null;
    return await widget.onIntent?.call(
      FlareRetryImageIntent(target.message, picture),
    );
  }
}
