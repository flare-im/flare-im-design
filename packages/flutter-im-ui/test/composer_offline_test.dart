import 'dart:async';

import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _strings = FlareStrings();
const _reason = '网络已断开，恢复连接后可发送';
final _hint = find.byKey(const ValueKey('composer-status-hint'));

Widget _host(FlareComposer composer, {FlareStrings strings = _strings}) =>
    MaterialApp(
      home: FlareStringsScope(
        strings: strings,
        child: Scaffold(
          body: Align(alignment: Alignment.bottomCenter, child: composer),
        ),
      ),
    );

void _expectDisabled(WidgetTester tester, Finder target, String reason) {
  expect(
    tester.getSemantics(target),
    isSemantics(
      isButton: true,
      hasEnabledState: true,
      isEnabled: false,
      hasTapAction: false,
      hint: reason,
    ),
  );
}

void main() {
  testWidgets(
    'one live status explains blocked sends and Enter keeps the draft',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final sent = <String>[];
      Widget chat(bool blocked) => _host(
        FlareComposer(
          controller: controller,
          sendBlocked: blocked,
          onSend: (text) {
            sent.add(text);
            return true;
          },
        ),
      );
      await tester.pumpWidget(chat(false));
      expect(_hint, findsNothing);
      final field = find.byType(ExtendedTextField);
      await tester.tap(field);
      await tester.pump();
      await tester.pumpWidget(chat(true));
      expect(_hint, findsOneWidget);
      expect(find.text(_reason), findsOneWidget);
      expect(
        tester.getBottomLeft(_hint).dy,
        lessThanOrEqualTo(tester.getTopLeft(field).dy),
      );
      expect(tester.getSemantics(_hint), isSemantics(isLiveRegion: true));
      tester.testTextInput.enterText('draft');
      await tester.pump();
      final send = find.byTooltip(_strings.send);
      _expectDisabled(tester, send, _reason);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(send);
      await tester.pump();
      expect(sent, isEmpty);
      expect(controller.text, 'draft');

      await tester.pumpWidget(chat(false));
      expect(_hint, findsNothing);
      expect(tester.getSemantics(send), isSemantics(isEnabled: true, hint: ''));
      await tester.tap(send);
      await tester.pump();
      expect(sent, ['draft']);
      expect(controller.text, isEmpty);
    },
  );

  testWidgets('disconnect while sending keeps the reason on the busy key', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'in flight');
    addTearDown(controller.dispose);
    final pending = Completer<bool>();
    Widget chat(bool blocked) => _host(
      FlareComposer(
        controller: controller,
        sendBlocked: blocked,
        onSend: (_) => pending.future,
      ),
    );
    await tester.pumpWidget(chat(false));
    await tester.tap(find.byTooltip(_strings.send));
    await tester.pumpWidget(chat(true));
    _expectDisabled(tester, find.byTooltip(_strings.messageSending), _reason);
    pending.complete(false);
    await tester.pump();
    await tester.pump();
    expect(controller.text, 'in flight');
    _expectDisabled(tester, find.byTooltip(_strings.send), _reason);
  });

  testWidgets('English offline copy and a more specific read-only reason', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const FlareComposer(sendBlocked: true, statusHint: '  '),
        strings: flareStringsEnglish,
      ),
    );
    const offline = 'Offline. Reconnect to send.';
    expect(find.text(offline), findsOneWidget);
    _expectDisabled(tester, find.byTooltip(flareStringsEnglish.send), offline);
    await tester.pumpWidget(
      FlareAppStringsScope(
        strings: FlareAppStrings.enUS,
        child: _host(
          const FlareComposer(sendBlocked: true),
          strings: flareStringsEnglish.copyWith(send: 'Submit'),
        ),
      ),
    );
    _expectDisabled(tester, find.byTooltip('Submit'), offline);
    await tester.pumpWidget(
      _host(
        const FlareComposer(
          sendBlocked: true,
          disabled: true,
          statusHint: 'Read only',
        ),
      ),
    );
    expect(_hint, findsOneWidget);
    expect(find.text('Read only'), findsOneWidget);
    expect(find.text(_reason), findsNothing);
    _expectDisabled(tester, find.byTooltip(_strings.send), 'Read only');
  });

  testWidgets(
    'mentions and formatting work offline while both image shortcuts wait',
    (tester) async {
      final controller = TextEditingController(text: 'draft ');
      addTearDown(controller.dispose);
      var images = 0;
      final rich = <String>[];
      Widget chat(bool blocked) => _host(
        FlareComposer(
          controller: controller,
          sendBlocked: blocked,
          onImage: () => images++,
          onSendRich: rich.add,
          mentionCandidates: const [
            FlareMentionCandidate(id: 'ann', name: 'Ann'),
          ],
        ),
      );
      await tester.pumpWidget(chat(true));
      final image = find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == _strings.actionImage,
      );
      _expectDisabled(tester, image, _reason);
      await tester.tap(image);
      await tester.tap(find.byTooltip(_strings.composerMention));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ann'));
      await tester.pumpAndSettle();
      expect(controller.text, 'draft @Ann ');
      await tester.tap(find.byTooltip(_strings.composerRichText));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(_strings.composerBold));
      await tester.pump();
      final insert = find.byKey(const ValueKey('composer-format-image'));
      _expectDisabled(tester, insert, _reason);
      await tester.tap(insert);
      await tester.tap(find.byType(FlareComposerSendButton));
      expect(rich, isEmpty);
      expect(images, 0);
      await tester.pumpWidget(chat(false));
      await tester.tap(insert);
      await tester.tap(image);
      expect(images, 2);
      await tester.tap(find.byType(FlareComposerSendButton));
      expect(rich, ['**draft @Ann**']);
    },
  );

  testWidgets('direct attachment shortcut waits for reconnect', (tester) async {
    var picked = 0;
    Widget chat(bool blocked) =>
        _host(FlareComposer(sendBlocked: blocked, onAttach: () => picked++));
    final more = find.byTooltip(_strings.composerMore);
    await tester.pumpWidget(chat(true));
    _expectDisabled(tester, more, _reason);
    await tester.tap(more);
    expect(picked, 0);
    await tester.pumpWidget(chat(false));
    await tester.tap(more);
    expect(picked, 1);
  });

  testWidgets('a host-disabled action keeps its own reason across reconnect', (
    tester,
  ) async {
    Widget chat(bool blocked) => _host(
      FlareComposer(
        sendBlocked: blocked,
        actions: const [
          FlareComposerAction(
            id: 'file',
            icon: 'file',
            enabled: false,
            disabledReason: 'Permission required',
          ),
        ],
        onAction: (_) => fail('A restricted action ran'),
      ),
    );
    await tester.pumpWidget(chat(true));
    await tester.tap(find.byTooltip(_strings.composerMore));
    await tester.pumpAndSettle();
    final tile = find.text(_strings.actionFile);
    _expectDisabled(tester, tile, 'Permission required');
    await tester.pumpWidget(chat(false));
    await tester.pumpAndSettle();
    _expectDisabled(tester, tile, 'Permission required');
    await tester.tap(tile);
  });

  testWidgets(
    'open + panel disables every send including voice and poll until reconnect',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.reset);
      final ran = <String>[];
      const actions = [
        ...FlareComposerActionPanel.defaultActions,
        FlareComposerAction(
          id: 'poll',
          icon: 'vote',
          kind: FlareComposerActionKind.plugin,
        ),
        FlareComposerAction(id: 'hidden', icon: 'file', visible: false),
      ];
      Widget chat(bool blocked) => _host(
        FlareComposer(
          sendBlocked: blocked,
          enableVoice: true,
          onVoiceSend: (_, _) async => true,
          actions: actions,
          onAction: (action) => ran.add(action.id),
        ),
      );
      await tester.pumpWidget(chat(false));
      await tester.tap(find.byTooltip(_strings.composerMore));
      await tester.pumpAndSettle();
      final panel = find.byType(FlareComposerActionPanel);
      final before = tester.widget<FlareComposerActionPanel>(panel).onAction!;
      await tester.pumpWidget(chat(true));
      await tester.pumpAndSettle();
      expect(tester.getRect(_hint).overlaps(tester.getRect(panel)), isFalse);
      expect(find.text('hidden'), findsNothing);
      for (final action in actions.where((a) => a.visible)) {
        final tile = find.text(action.resolveLabel(_strings));
        _expectDisabled(tester, tile, _reason);
        await tester.tap(tile);
        await tester.pump();
      }
      before(actions.first);
      expect(ran, isEmpty);
      expect(find.byType(FlareInlineVoice), findsNothing);
      expect(panel, findsOneWidget);
      await tester.pumpWidget(chat(false));
      await tester.pumpAndSettle();
      final poll = find.text(_strings.actionVote);
      expect(
        tester.getSemantics(poll),
        isSemantics(isEnabled: true, hasTapAction: true),
      );
      await tester.tap(poll);
      await tester.pumpAndSettle();
      expect(ran, ['poll']);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.macOS,
    }),
  );
}
