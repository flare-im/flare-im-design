import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _bubble(FlareMessageContent content, {bool uploading = false}) =>
    MaterialApp(
      home: Scaffold(
        body: FlareMessageBubble(
          currentUserId: 'me',
          message: FlareMessageData(
            id: 'media',
            senderId: uploading ? 'me' : 'ivy',
            senderName: uploading ? 'Me' : 'Ivy',
            content: content,
            uploadProgress: uploading ? 25 : null,
            timeLabel: '14:32',
          ),
        ),
      ),
    );

void main() {
  for (final video in [false, true]) {
    final kind = video ? 'video' : 'image';
    final frame = find.byType(video ? FlareVideoMessage : FlareImageMessage);
    FlareMessageContent media(String caption) => video
        ? FlareVideoContent(url: '', description: caption)
        : FlareImageContent(url: '', alt: caption);

    for (final uploading in [true, false]) {
      testWidgets(
        '$kind shows its caption below the frame (uploading $uploading)',
        (tester) async {
          await tester.pumpWidget(
            _bubble(media('  周末出游  '), uploading: uploading),
          );
          final words = tester.getRect(find.text('周末出游'));
          expect(words.top, greaterThanOrEqualTo(tester.getRect(frame).bottom));
          expect(
            words.bottom,
            lessThanOrEqualTo(tester.getRect(find.text('14:32')).top),
          );
          expect(
            find.byKey(FlareMessageBubble.bubbleSurfaceKey),
            video ? findsOneWidget : findsNothing,
          );
          if (uploading) {
            final bar = tester.getRect(find.byType(FlareUploadProgress));
            expect(bar.overlaps(words), isFalse);
          }
        },
      );
    }

    testWidgets('$kind ignores whitespace-only captions', (tester) async {
      final content = media('   ');
      await tester.pumpWidget(_bubble(content));
      expect(frame, findsOneWidget);
      expect(find.text('   '), findsNothing);
      expect(find.byKey(FlareMessageBubble.bubbleSurfaceKey), findsNothing);
      const strings = FlareStrings();
      expect(
        flareMessagePreviewText(content, strings),
        video ? strings.previewVideo : strings.previewImage,
      );
    });
  }
}
