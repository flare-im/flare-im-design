import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

void main() {
  testWidgets('solid variants keep the foreground stroke and fill', (
    tester,
  ) async {
    const variants = [
      'heart',
      'star',
      'success',
      'error',
      'info',
      'play',
      'pause',
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            for (final name in variants)
              FlareIcon.themed(name, filled: true, color: Colors.teal),
          ],
        ),
      ),
    );
    for (final name in variants) {
      expect(
        strokeGlyph(name),
        paints
          ..path(color: Colors.teal, style: PaintingStyle.fill)
          ..path(color: Colors.teal, style: PaintingStyle.stroke),
        reason: name,
      );
    }
  });

  testWidgets(
    'the red packet centres its outline and solid seal in a larger target',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox.square(
              dimension: 44,
              child: FlareIcon('red-packet', size: 24, color: Colors.red),
            ),
          ),
        ),
      );
      final packet = strokeGlyph('red-packet');
      expect(
        tester.getCenter(packet),
        tester.getCenter(find.byType(FlareIcon)),
      );
      expect(tester.getSize(packet), const Size.square(24));
      expect(
        packet,
        paints
          ..circle(
            x: 12,
            y: 10.44,
            radius: 2.6,
            color: Colors.red,
            style: PaintingStyle.fill,
          )
          ..path(color: Colors.red, style: PaintingStyle.stroke),
      );
    },
  );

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

    testWidgets('every semantic glyph paints scaled strokes at $size', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Wrap(
            children: [
              for (final name in flareIconNames)
                FlareIcon(name, size: size, color: Colors.teal),
            ],
          ),
        ),
      );
      for (final name in flareIconNames) {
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
