import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

const names = [
  'back',
  'search',
  'more',
  'phone',
  'video',
  'expand',
  'collapse',
  'emoji',
  'mention',
  'mic',
  'image',
  'rich-text',
  'add',
  'send',
  'close',
];

void main() {
  for (final size in [24.0, 20.0]) {
    testWidgets('header actions and both resize states at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(size == 24 ? 390 : 900, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FlareConversationHeader(
                  identity: const FlareConversationIdentity(
                    id: '1',
                    title: 'Alex',
                  ),
                  configuration: const FlareConversationHeaderConfiguration(
                    compactMaxPrimaryActions: 3,
                  ),
                  capabilities: const FlareConversationHeaderCapabilities(
                    availableActionIds: {
                      'search',
                      'audioCall',
                      'videoCall',
                      'details',
                    },
                  ),
                  showBack: true,
                  onBack: () {},
                  onAction: (_) {},
                ),
                const Spacer(),
                FlareComposer(onSend: (_) => true),
              ],
            ),
          ),
        ),
      );
      for (final name in [
        'back',
        'search',
        'phone',
        'video',
        'more',
        'expand',
      ]) {
        expect(
          tester.getSize(strokeGlyph(name)),
          Size.square(size),
          reason: name,
        );
      }
      await tester.tap(strokeGlyph('expand'));
      await tester.pumpAndSettle();
      expect(tester.getSize(strokeGlyph('collapse')), Size.square(size));
    });

    testWidgets('chat glyphs paint scaled strokes at $size', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Row(
            children: [
              for (final name in names)
                FlareIcon(name, size: size, color: Colors.teal),
            ],
          ),
        ),
      );
      for (final name in names) {
        final icon = find.byWidgetPredicate(
          (w) => w is FlareIcon && w.name == name,
        );
        expect(
          find.descendant(of: icon, matching: find.byType(Icon)),
          findsNothing,
          reason: name,
        );
        final paint = strokeGlyph(name);
        expect(tester.getSize(paint), Size.square(size), reason: name);
        expect(
          paint,
          paints..something((method, args) {
            if (method != #drawPath) return false;
            final ink = args.last as Paint;
            expect(ink.color.toARGB32(), Colors.teal.toARGB32());
            expect(ink.style, PaintingStyle.stroke);
            expect(ink.strokeCap, StrokeCap.round);
            expect(ink.strokeJoin, StrokeJoin.round);
            expect(ink.strokeWidth, closeTo(1.75 * size / 24, 1e-6));
            return (args.first as Path).computeMetrics().isNotEmpty;
          }),
          reason: name,
        );
      }
    });
  }
}
