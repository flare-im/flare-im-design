import 'message_intent.dart';

/// Card copy and action state from a host projection.
class FlareMessageCardPresentation {
  const FlareMessageCardPresentation({
    required this.label,
    required this.title,
    this.body = '',
    this.status = '',
    this.previewUrl,
    this.details = const [],
    this.participants = const [],
    this.actions = const [],
  });

  final String label;
  final String title;
  final String body;
  final String status;
  final String? previewUrl;
  final List<String> participants;
  final List<({String label, String value})> details;
  final List<FlareMessageCardAction> actions;
}

class FlareMessageCardAction {
  const FlareMessageCardAction({required this.action, required this.label});

  final FlareMessageIntentAction action;
  final String label;
}
