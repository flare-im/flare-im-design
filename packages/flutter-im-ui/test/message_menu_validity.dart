part of 'message_menu_source_test.dart';

void _menuValidityTests() {
  const strings = FlareStrings();
  final sheet = find.byType(FlareMessageActionSheet);
  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);
  Future<_HostState> host(WidgetTester tester, {bool loaded = false}) async {
    await tester.pumpWidget(
      _Host(log: [], snapshots: loaded ? const {'m2': _snapshot} : const {}),
    );
    await tester.pumpAndSettle();
    final state = tester.state<_HostState>(find.byType(_Host));
    state.widget.log.clear();
    return state;
  }

  testWidgets('a touch immediately tints its row and clears on cancellation', (
    tester,
  ) async {
    final state = await host(tester, loaded: true);
    final line = find.text('two');
    final box = find.ancestor(
      of: line,
      matching: find.byWidgetPredicate(
        (w) => w is Container && w.color != null,
      ),
    );
    Color? background() => tester.widget<Container>(box.first).color;
    final rest = background();
    final gesture = await tester.startGesture(tester.getCenter(line));
    await tester.pump();
    expect(background(), isNot(rest));
    await gesture.cancel();
    await tester.pump();
    expect(background(), rest);
    expect(state.widget.log, isEmpty);
  });

  testWidgets(
    'holding through a conversation change cannot target the replacement row',
    (tester) async {
      final state = await host(tester, loaded: true);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('two')),
      );
      await tester.pump(kLongPressTimeout ~/ 2);
      state.conversation = 'second';
      state.redraw();
      await tester.pump();
      await tester.pump(kLongPressTimeout);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(state.widget.log, isEmpty);
    },
  );

  for (final reason in ['access', 'window', 'background', 'placeholder']) {
    for (final pending in [true, false]) {
      testWidgets(
        '$reason invalidates the press and its route, pending=$pending',
        (tester) async {
          final state = await host(tester, loaded: !pending);
          await tester.longPress(find.text('two'));
          await tester.pumpAndSettle();
          expect(sheet, pending ? findsNothing : findsOneWidget);
          switch (reason) {
            case 'access':
              state.allowed = false;
            case 'window':
              state.window = 'history';
            case 'background':
              tester.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.inactive,
              );
              tester.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.resumed,
              );
            case 'placeholder':
              state.messages = const [
                FlareMessageData(
                  id: 'm2',
                  senderId: 'bob',
                  senderName: 'Bob',
                  content: FlarePlaceholderContent('Unavailable'),
                ),
              ];
          }
          state.arrive('m2');
          await tester.pumpAndSettle();
          expect(sheet, findsNothing);
          expect(
            state.widget.log.where((e) => e.startsWith('perform')),
            isEmpty,
          );
        },
      );
    }
  }

  Future<void> pointer(WidgetTester tester) async {
    await tester.tapAt(
      tester.getCenter(find.text('two')),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    expect(_pointerMenu, findsOneWidget);
  }

  for (final reason in [
    'conversation',
    'recalled',
    'moved',
    'expired',
    'other press',
    'covered',
  ]) {
    testWidgets('late sheet rejected after $reason', (tester) async {
      final state = await host(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('two')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 1));
      expect(state.widget.log, ['prefetch m2']);
      if (reason == 'moved') await gesture.moveBy(const Offset(0, -80));
      await gesture.up();
      switch (reason) {
        case 'conversation':
          state.conversation = 'second';
        case 'recalled':
          state.messages = const [
            FlareMessageData(
              id: 'm2',
              senderId: 'bob',
              senderName: 'Bob',
              content: FlareTextContent('two'),
              lifecycle: FlareMessageLifecycle(
                mutation: FlareMessageMutationState.recalled,
              ),
            ),
          ];
        case 'expired':
          await tester.pump(const Duration(seconds: 6));
        case 'other press':
          await tester.tap(find.text('one'));
        case 'covered':
          showDialog<void>(
            context: tester.element(find.text('two')),
            builder: (_) => const AlertDialog(content: Text('Cover')),
          );
          await tester.pumpAndSettle();
      }
      state.arrive('m2');
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(state.widget.log.where((e) => e.startsWith('perform')), isEmpty);
    });
  }

  testWidgets('an album index cannot change its picture while waiting', (
    tester,
  ) async {
    final state = await host(tester);
    FlareMessageData album(String title) => FlareMessageData(
      id: 'm2',
      senderId: 'bob',
      senderName: 'Bob',
      content: FlareImageGroupContent(
        images: [
          const FlareImageContent(url: '', alt: 'a'),
          FlareImageContent(url: '', alt: title),
        ],
      ),
    );
    state.messages = [album('before')];
    state.redraw();
    await tester.pumpAndSettle();
    await tester.longPress(find.bySemanticsLabel(RegExp('第 2 张图片')));
    state.messages = [album('after')];
    state.change('m2', const FlareMessageActionAvailability(canSave: true));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

  testWidgets('a cached row scrolled offscreen cannot open its pending sheet', (
    tester,
  ) async {
    final state = await host(tester);
    state.messages = [
      ...List.generate(24, (i) => _msg('old$i', 'old$i')),
      ...state.messages,
    ];
    state.redraw();
    await tester.pumpAndSettle();
    await tester.longPress(find.text('two'));
    await tester.drag(find.text('one'), const Offset(0, 150));
    await tester.pumpAndSettle();
    state.arrive('m2');
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

  testWidgets(
    'long press release selects nothing and a revoked sheet vanishes',
    (tester) async {
      final state = await host(tester, loaded: true);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('two')),
      );
      await tester.pump(kLongPressTimeout);
      await tester.pumpAndSettle();
      await gesture.moveTo(
        tester.getCenter(find.text(strings.messageActionReply)),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(state.widget.log, isEmpty);
      state.drop('m2');
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(state.widget.log, isEmpty);
    },
  );

  for (final mode in ['sheet', 'pointer', 'picker']) {
    testWidgets(
      '$mode checks the current snapshot again on selection',
      variant: desktop,
      (tester) async {
        final state = await host(tester, loaded: true);
        if (mode == 'sheet') {
          await tester.longPress(find.text('two'));
          await tester.pumpAndSettle();
        } else {
          await pointer(tester);
        }
        final picker = mode == 'picker';
        if (picker) {
          await tester.tap(find.text(strings.messageActionReactions));
          await tester.pumpAndSettle();
        }
        // Invalidate the host's synchronous read before its next rebuild.
        state.snapshots.clear();
        await tester.tap(
          find.text(
            picker ? flareQuickReactions.first : strings.messageActionReply,
          ),
        );
        await tester.pumpAndSettle();
        expect(state.widget.log, isEmpty);
      },
    );
  }

  for (final picker in [false, true]) {
    testWidgets(
      'a removed pointer target closes even inside picker=$picker',
      variant: desktop,
      (tester) async {
        final state = await host(tester, loaded: true);
        await pointer(tester);
        if (picker) {
          await tester.tap(find.text(strings.messageActionReactions));
          await tester.pumpAndSettle();
          expect(find.byType(FlareMessageReactionPicker), findsOneWidget);
        }
        state.messages = [_msg('m1', 'one')];
        state.redraw();
        await tester.pumpAndSettle();
        expect(_pointerMenu, findsNothing);
        expect(find.byType(FlareMessageReactionPicker), findsNothing);
        expect(state.widget.log, isEmpty);
      },
    );
  }
}
