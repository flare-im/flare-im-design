import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (form, platform, viewport, pane, mobile) in [
    ('Android phone', TargetPlatform.android, 390.0, 390.0, true),
    ('Android tablet', TargetPlatform.android, 1024.0, 1024.0, true),
    ('iOS tablet', TargetPlatform.iOS, 1024.0, 1024.0, true),
    ('macOS', TargetPlatform.macOS, 1024.0, 1024.0, false),
    (
      'Windows with a narrow chat pane',
      TargetPlatform.windows,
      1024.0,
      420.0,
      false,
    ),
    ('macOS with a narrow window', TargetPlatform.macOS, 420.0, 420.0, false),
  ]) {
    testWidgets(
      'the $form composer places one active panel by the editor',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(viewport, 800);
        addTearDown(tester.view.reset);
        final focus = FocusNode();
        addTearDown(focus.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: pane,
                  child: FlareComposer(
                    focusNode: focus,
                    actions: FlareComposerActionPanel.defaultActions,
                    mentionCandidates: const [
                      FlareMentionCandidate(id: 'a', name: 'Ann'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final editor = find.byType(ExtendedTextField);
        final glyph = mobile && pane < FlareSizes.navigationRailMinWidth
            ? 24.0
            : 20.0;
        for (final key in ['emoji', 'send']) {
          expect(
            tester.getSize(find.byIcon(flareIconMap[key]!)),
            Size.square(glyph),
          );
        }
        expect(
          tester.getSize(find.byKey(const ValueKey('composer-resize-glyph'))),
          Size.square(glyph),
        );
        final panels = <String, Type>{
          'emoji': FlareEmojiStickerPicker,
          'mention': FlareMentionPicker,
          'add': FlareComposerActionPanel,
        };
        await tester.tap(editor);
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        for (final entry in panels.entries) {
          // A desktop popover hands focus back to its key: start each panel
          // from the field.
          if (!mobile && !focus.hasFocus) {
            await tester.tap(editor);
            await tester.pump();
          }
          final trigger = find.byIcon(flareIconMap[entry.key]!);
          final triggerTop = tester.getTopLeft(trigger).dy;
          await tester.tap(trigger);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          final panel = find.byType(entry.value);
          expect(panel, findsOneWidget);
          for (final other in panels.values.where(
            (type) => type != entry.value,
          )) {
            expect(find.byType(other), findsNothing);
          }
          if (!mobile && entry.key != 'mention') {
            // P6-4: a popover over the timeline, opening upwards from its key;
            // Escape closes it and focus goes back to the key.
            expect(
              tester.getBottomLeft(panel).dy,
              lessThanOrEqualTo(triggerTop),
            );
            expect(focus.hasFocus, isFalse);
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            expect(panel, findsNothing);
            expect(
              Focus.of(tester.element(find.byIcon(flareIconMap[entry.key]!))),
              isA<FocusNode>().having((n) => n.hasFocus, 'hasFocus', isTrue),
            );
          } else if (!mobile) {
            expect(
              tester.getBottomLeft(panel).dy,
              lessThanOrEqualTo(tester.getTopLeft(editor).dy),
            );
            expect(focus.hasFocus, isTrue);
          } else {
            expect(
              tester.getTopLeft(panel).dy,
              greaterThanOrEqualTo(
                tester.getBottomLeft(find.byIcon(flareIconMap['mention']!)).dy,
              ),
            );
            expect(focus.hasFocus, isFalse);
          }
        }
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets('320 phone spreads six tools and keeps both send colours', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.reset);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareComposer(
            controller: controller,
            enableMentions: false,
            enableVoice: true,
            onVoiceSend: (_, _) async => true,
            onImage: () {},
            actions: FlareComposerActionPanel.defaultActions,
            onSend: (_) => true,
          ),
        ),
      ),
    );
    double right = 0;
    for (final tool in ['emoji', 'mic', 'image', 'rich-text', 'add', 'send']) {
      final icon = find.byIcon(flareIconMap[tool]!);
      final rect = tester.getRect(
        find.ancestor(of: icon, matching: find.byType(IconButton)),
      );
      expect(rect.size, const Size.square(44));
      expect(tester.getSize(icon), const Size.square(24));
      expect(rect.left, greaterThanOrEqualTo(right));
      right = rect.right;
    }
    expect(right, lessThanOrEqualTo(320));
    final send = find.byIcon(flareIconMap['send']!);
    final primary = FlareColors.of(tester.element(send)).primaryText;
    expect(
      tester.widget<Icon>(send).color,
      primary.withValues(alpha: FlareOpacity.sendDisabled),
    );
    controller.text = 'Hello';
    await tester.pump();
    expect(tester.widget<Icon>(send).color, primary.withValues(alpha: 1));
  });

  for (final width in [320.0, 390.0, 599.0, 600.0, 1024.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'composer fits $width $brightness and preserves draft through panels',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 800);
          addTearDown(tester.view.reset);
          final controller = TextEditingController(text: 'Draft stays here');
          addTearDown(controller.dispose);
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: FlareComposer(
                    controller: controller,
                    enableVoice: true,
                    onVoiceSend: (_, _) async => true,
                    onSend: (_) => true,
                    onImage: () {},
                    actions: FlareComposerActionPanel.defaultActions,
                  ),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          final wide = width >= FlareSizes.navigationRailMinWidth;
          final initialHeight = tester
              .getSize(find.byType(FlareComposer))
              .height;
          expect(initialHeight, wide ? lessThanOrEqualTo(64) : greaterThan(80));
          final fieldCenter = tester.getCenter(find.byType(ExtendedTextField));
          final emojiCenter = tester.getCenter(
            find.byIcon(flareIconMap['emoji']!),
          );
          expect(
            (fieldCenter.dy - emojiCenter.dy).abs(),
            wide ? lessThan(8) : greaterThan(20),
          );
          for (final icon in [
            flareIconMap['emoji']!,
            flareIconMap['mention']!,
            flareIconMap['mic']!,
            flareIconMap['image']!,
            flareIconMap['rich-text']!,
            flareIconMap['add']!,
            flareIconMap['send']!,
          ]) {
            final control = find.ancestor(
              of: find.byIcon(icon),
              matching: find.byType(IconButton),
            );
            expect(
              tester.getSize(control),
              wide ? const Size(34, 36) : const Size(44, 44),
            );
            final iconButton = tester.widget<IconButton>(control);
            final glyph = wide ? 20.0 : 24.0;
            expect(iconButton.iconSize, glyph);
            expect(tester.getSize(find.byIcon(icon)), Size.square(glyph));
          }
          await tester.tap(find.byIcon(flareIconMap['add']!));
          await tester.pump();
          // Web keeps the editor mounted while the attach surface is open, so
          // selection, focus and the draft survive the round trip.
          expect(find.byType(ExtendedTextField), findsOneWidget);
          expect(find.byType(FlareComposerActionPanel), findsOneWidget);
          await tester.tap(find.byIcon(flareIconMap['close']!));
          await tester.pump();
          expect(controller.text, 'Draft stays here');
          await tester.tap(find.byIcon(flareIconMap['rich-text']!));
          await tester.pump();
          const formatIds = [
            'heading',
            'bold',
            'strike',
            'italic',
            'underline',
            'ordered',
            'bullet',
            'quote',
            'link',
            'image',
            'code',
            'code-block',
            'horizontal-rule',
          ];
          for (final id in formatIds) {
            expect(find.byKey(ValueKey('composer-format-$id')), findsOneWidget);
          }
          expect(
            tester.getSize(find.byIcon(Icons.format_list_bulleted)),
            Size.square(wide ? 16 : 24),
          );
          final centers = formatIds
              .map(
                (id) => tester
                    .getCenter(find.byKey(ValueKey('composer-format-$id')))
                    .dx,
              )
              .toList();
          expect(centers, orderedEquals([...centers]..sort()));
          if (wide) {
            final composerTop = tester
                .getTopLeft(find.byType(FlareComposer))
                .dy;
            final headingRect = tester.getRect(
              find.byKey(const ValueKey('composer-format-heading')),
            );
            final lowerDivider = tester.getTopLeft(
              find.byKey(const ValueKey('composer-format-divider-line')),
            );
            expect(
              // The top hairline is painted inside the composer's box.
              headingRect.top - composerTop - 1,
              closeTo(lowerDivider.dy - headingRect.bottom, 0.01),
            );
          }
          await tester.tap(find.byKey(const ValueKey('composer-format-bold')));
          await tester.pump();
          expect(controller.text, 'Draft stays here');
          expect(tester.takeException(), isNull);
          await tester.tap(find.byIcon(flareIconMap['mic']!));
          await tester.pump();
          expect(find.byType(FlareInlineVoice), findsNothing);
          expect(find.byType(ExtendedTextField), findsOneWidget);
          expect(find.text('按住说话，松开发送'), findsOneWidget);
          expect(controller.text, 'Draft stays here');
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets('coarse pointers expand the heading levels in place', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: FlarePlatformScope(
          adapter: const FlareUnsupportedPlatformAdapter(
            capabilities: FlarePlatformCapabilities(
              pointer: FlarePointerKind.coarse,
            ),
          ),
          child: Scaffold(body: FlareComposer(onSend: (_) => true)),
        ),
      ),
    );
    await tester.tap(find.byIcon(flareIconMap['rich-text']!));
    await tester.pump();
    final heading = tester.getRect(
      find.byKey(const ValueKey('composer-format-heading')),
    );
    await tester.tapAt(heading.topLeft + const Offset(1, 1));
    await tester.pump();
    for (final id in [
      'paragraph',
      'heading-1',
      'heading-2',
      'heading-3',
      'heading-4',
      'heading-5',
      'heading-6',
    ]) {
      expect(find.byKey(ValueKey('composer-format-$id')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('composer-format-bold')), findsNothing);
    final level = tester.getRect(
      find.byKey(const ValueKey('composer-format-heading-3')),
    );
    await tester.tapAt(level.bottomRight - const Offset(1, 1));
    await tester.pump();
    expect(find.text('H3'), findsOneWidget);
    expect(find.byKey(const ValueKey('composer-format-bold')), findsOneWidget);
  });

  for (final (viewport, slotHeight) in [
    (390.0, FlareSizes.touchTargetMin),
    (1024.0, FlareSizes.controlHeightSm),
  ]) {
    testWidgets(
      'coarse rich toolbar answers taps across each reserved slot at $viewport',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(viewport, 800);
        addTearDown(tester.view.reset);

        Widget host({bool disabled = false}) => MaterialApp(
          home: FlarePlatformScope(
            adapter: const FlareUnsupportedPlatformAdapter(
              capabilities: FlarePlatformCapabilities(
                pointer: FlarePointerKind.coarse,
              ),
            ),
            child: Scaffold(
              body: FlareComposer(rich: true, disabled: disabled),
            ),
          ),
        );

        await tester.pumpWidget(host());
        final editor = find.byType(ExtendedTextField);
        TextStyle? editorStyle() =>
            tester.widget<ExtendedTextField>(editor).style;
        final bold = find.byKey(const ValueKey('composer-format-bold'));
        final strike = find.byKey(const ValueKey('composer-format-strike'));
        final boldRect = tester.getRect(bold);
        final strikeRect = tester.getRect(strike);
        expect(boldRect.size, Size(FlareSizes.touchTargetMin, slotHeight));
        expect(strikeRect.left, boldRect.right);
        final glyph = find.descendant(of: bold, matching: find.text('B'));
        expect(
          (tester.getCenter(glyph) - boldRect.center).distance,
          lessThan(1),
        );
        expect(
          find.byTooltip(const FlareStrings().composerBold),
          findsOneWidget,
        );

        await tester.tapAt(boldRect.topCenter + const Offset(0, 1));
        await tester.pump();
        expect(editorStyle()?.fontWeight, FontWeight.bold);
        expect(editorStyle()?.decoration, isNull);

        await tester.tapAt(boldRect.bottomRight - const Offset(1, 1));
        await tester.pump();
        expect(editorStyle()?.fontWeight, FontWeight.normal);
        expect(editorStyle()?.decoration, isNull);

        await tester.tapAt(strikeRect.topLeft + const Offset(1, 1));
        await tester.pump();
        expect(editorStyle()?.fontWeight, FontWeight.normal);
        expect(editorStyle()?.decoration, TextDecoration.lineThrough);

        await tester.pumpWidget(host(disabled: true));
        await tester.tapAt(tester.getRect(bold).topCenter + const Offset(0, 1));
        await tester.pump();
        expect(editorStyle()?.fontWeight, FontWeight.normal);
      },
    );
  }

  testWidgets(
    'desktop rich toolbar starts left and exposes Web P and H labels',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: FlarePlatformScope(
            adapter: const FlareUnsupportedPlatformAdapter(
              capabilities: FlarePlatformCapabilities(
                pointer: FlarePointerKind.fine,
              ),
            ),
            child: Scaffold(body: FlareComposer(onSend: (_) => true)),
          ),
        ),
      );

      expect(flareIconMap['rich-text'], flareKitRichText);
      expect(
        find.byKey(const ValueKey('composer-resize-action')),
        findsOneWidget,
      );
      expect(find.byType(FlareComposerResizeIcon), findsOneWidget);
      await tester.tap(find.byIcon(flareKitRichText));
      await tester.pump();

      final composerLeft = tester.getTopLeft(find.byType(FlareComposer)).dx;
      final headingLeft = tester
          .getTopLeft(find.byKey(const ValueKey('composer-format-heading')))
          .dx;
      expect(headingLeft, closeTo(composerLeft + FlareSizes.spacingMd, 0.01));

      await tester.tap(find.byKey(const ValueKey('composer-format-heading')));
      await tester.pumpAndSettle();
      for (final label in ['P', 'H1', 'H2', 'H3', 'H4', 'H5', 'H6']) {
        expect(find.text(label), findsWidgets);
      }
      expect(find.text('正文'), findsNothing);
      expect(find.text('标题 1'), findsNothing);

      final menuLabelLefts = <double>[
        tester.getTopLeft(find.text('P').last).dx,
        for (var level = 1; level <= 6; level++)
          tester.getTopLeft(find.text('H$level').last).dx,
      ];
      for (final left in menuLabelLefts.skip(1)) {
        expect(left, closeTo(menuLabelLefts.first, 0.01));
      }
    },
  );

  testWidgets('desktop resize and send follow the Web composer lifecycle', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 800);
    addTearDown(tester.view.reset);
    final controller = TextEditingController(text: 'send me');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FlareComposer(controller: controller, onSend: (_) => true),
          ),
        ),
      ),
    );

    final collapsedHeight = tester.getSize(find.byType(FlareComposer)).height;
    await tester.tap(find.byKey(const ValueKey('composer-resize-action')));
    await tester.pump();
    expect(
      tester.getSize(find.byType(FlareComposer)).height,
      greaterThan(collapsedHeight),
    );
    expect(
      tester.widget<ExtendedTextField>(find.byType(ExtendedTextField)).minLines,
      6,
    );

    await tester.tap(find.byIcon(flareIconMap['send']!));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(
      tester.getSize(find.byType(FlareComposer)).height,
      closeTo(collapsedHeight, 0.01),
    );
  });

  testWidgets('emoji packs and tabs are identical on mobile and desktop', (
    tester,
  ) async {
    for (final width in [390.0, 1024.0]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: FlareComposer(key: ValueKey(width), onSend: (_) => true),
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(flareIconMap['emoji']!));
      // Animated image decoding/progress indicators deliberately keep frames
      // scheduled, so settling is the wrong completion signal for this panel.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(FlareEmojiStickerPicker), findsOneWidget);
      // 表情 / 贴纸 at the top; the packs show in the sticker mode (E2).
      expect(find.text('表情'), findsOneWidget);
      await tester.tap(find.text('贴纸'));
      await tester.pump();
      expect(find.text('Classic'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
    }
    addTearDown(tester.view.reset);
  });

  testWidgets(
    'the more-panel voice action points to the original mic, Enter records',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: FlareComposer(
                enableVoice: true,
                onVoiceSend: (_, _) async => true,
                capabilities: const FlareComposerCapabilities(
                  availableActionIds: {'image', 'video', 'file', 'voice'},
                ),
                onAction: (_) {},
                onSend: (_) => true,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(flareIconMap['add']!));
      await tester.pump();
      for (final label in ['图片', '视频', '文件', '语音']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('语音'));
      await tester.pump();
      expect(find.text('按住说话，松开发送'), findsOneWidget);
      expect(find.byType(FlareInlineVoice), findsNothing);
      Focus.of(
        tester.element(find.byIcon(flareIconMap['mic']!)),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.byType(FlareInlineVoice), findsOneWidget);
      final controls = find.descendant(
        of: find.byType(FlareInlineVoice),
        matching: find.byType(IconButton),
      );
      expect(controls, findsWidgets);
      for (final button in tester.widgetList<IconButton>(controls)) {
        expect(button.iconSize, 24);
      }
      expect(find.byType(FlareComposerActionPanel), findsNothing);
    },
  );

  testWidgets(
    'disabled input never sends and replacing a controller detaches the old draft',
    (tester) async {
      final first = TextEditingController(text: 'first');
      final second = TextEditingController(text: 'second');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      var sent = 0;
      Widget host(TextEditingController controller, bool disabled) =>
          MaterialApp(
            home: Scaffold(
              body: FlareComposer(
                controller: controller,
                disabled: disabled,
                onSend: (_) {
                  sent++;
                  return true;
                },
              ),
            ),
          );
      await tester.pumpWidget(host(first, false));
      await tester.pumpWidget(host(second, true));
      first.text = 'old draft changed';
      await tester.pump();
      expect(
        tester
            .widget<ExtendedTextField>(find.byType(ExtendedTextField))
            .controller,
        second,
      );
      await tester.tap(find.byIcon(Icons.send_outlined));
      expect(sent, 0);
      expect(second.text, 'second');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('modifier submit mode preserves Enter and sends Ctrl+Enter', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'desktop draft');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    final sent = <String>[];
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareComposer(
            controller: controller,
            focusNode: focusNode,
            desktopSubmitMode: FlareComposerSubmitMode.modifierEnter,
            onSend: (text) {
              sent.add(text);
              return true;
            },
          ),
        ),
      ),
    );
    focusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, isEmpty);
    expect(controller.text, contains('desktop draft'));
    controller.text = 'desktop draft';
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(sent, ['desktop draft']);
    expect(controller.text, isEmpty);
  });
}
