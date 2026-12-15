import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

FlareMessageData entryRow(
  String id, {
  String sender = 'me',
  FlareMessageContent? content,
}) => FlareMessageData(
  id: id,
  senderId: sender,
  senderName: sender,
  content: content ?? FlareTextContent(id),
  timeLabel: '09:08',
  status: FlareMessageDeliveryStatus.sending,
  sentAtMs: 1736946000000,
);

Future<void> showEntry(
  WidgetTester tester,
  List<FlareMessageData> rows, {
  Object? token,
  String window = 'latest',
  bool reduced = false,
  bool newer = false,
  bool allowed = true,
  bool enabled = true,
  double height = 560,
  FlareMessageListController? controller,
}) => tester.pumpWidget(
  MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Scaffold(
        body: TickerMode(
          enabled: enabled,
          child: SizedBox(
            height: height,
            child: FlareMessageList(
              controller: controller,
              entry: token == null
                  ? null
                  : (rowId: rows.last.id, occurrence: token),
              currentUserId: 'me',
              conversationId: 'chat',
              windowId: window,
              hasNewer: newer,
              canLocateMessage: (_) => allowed,
              messages: rows,
            ),
          ),
        ),
      ),
    ),
  ),
);

Iterable<OpacityLayer> entryLayers(WidgetTester tester) => tester.layers
    .whereType<OpacityLayer>()
    .where((layer) => layer.alpha == (255 * .32).round());
