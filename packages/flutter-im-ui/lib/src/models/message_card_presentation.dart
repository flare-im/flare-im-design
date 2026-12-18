import 'message_intent.dart';

enum FlareMessageCardKind {
  chain,
  schedule,
  announcement,
  checkIn,
  draft,
  task,
  miniProgram,
  topic,
  application,
  payment,
  groupInvitation,
}

enum FlareMessageCardActionAppearance { primary, link, secondary, tonal }

/// Card copy and action state from a host projection.
class FlareMessageCardPresentation {
  const FlareMessageCardPresentation({
    required this.label,
    required this.title,
    this.kind,
    this.date,
    this.note = '',
    this.progress,
    this.done,
    this.headerAction,
    this.body = '',
    this.status = '',
    this.previewUrl,
    this.details = const [],
    this.recipientName,
    this.amountLabel,
    this.participants = const [],
    this.actions = const [],
  });

  final FlareMessageCardKind? kind;
  final ({String month, String day})? date;
  final String note;
  final ({int completed, int total, String label})? progress;
  final bool? done;
  final FlareMessageCardAction? headerAction;
  final String label;
  final String title;
  final String body;
  final String status;
  final String? previewUrl;
  final List<String> participants;
  final List<({String label, String value})> details;
  final String? recipientName;
  final String? amountLabel;
  final List<FlareMessageCardAction> actions;
}

class FlareMessageCardAction {
  const FlareMessageCardAction({
    required this.action,
    required this.label,
    this.appearance = FlareMessageCardActionAppearance.primary,
  });

  final FlareMessageIntentAction action;
  final FlareMessageCardActionAppearance appearance;
  final String label;
}
