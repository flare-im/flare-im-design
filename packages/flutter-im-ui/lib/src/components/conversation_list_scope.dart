import 'package:flutter/widgets.dart';

/// Space above the footer. Subtracting the actual scroll viewport gives just
/// the header + notices, independent of the keyboard and window height.
class ConversationListArea extends InheritedWidget {
  const ConversationListArea({required this.height, required super.child});

  final double height;

  static double? heightOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ConversationListArea>()
      ?.height;

  @override
  bool updateShouldNotify(ConversationListArea oldWidget) =>
      height != oldWidget.height;
}

/// A single list clock drives just the incoming row or its new badge.
class ConversationRowMotion extends InheritedWidget {
  const ConversationRowMotion({
    required this.row,
    required this.badge,
    required this.opacity,
    required super.child,
  });

  final String? row;
  final String? badge;
  final Animation<double> opacity;

  static ConversationRowMotion? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ConversationRowMotion>();

  @override
  bool updateShouldNotify(ConversationRowMotion oldWidget) =>
      row != oldWidget.row || badge != oldWidget.badge;
}
