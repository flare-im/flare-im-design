import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

part 'message_menu_validity.dart';

/// FlareMessageList.menu: the long-press sheet and the pointer menu are drawn
/// from one entry list (messageMenuEntries), the host's snapshot is read
/// synchronously, rows coming on screen are prefetched, and both menus hand
/// the chosen entry to perform.
FlareMessageData _msg(String id, String text) => FlareMessageData(
  id: id,
  senderId: 'bob',
  senderName: 'Bob',
  content: FlareTextContent(text),
  timeLabel: '14:32',
);

const _snapshot = FlareMessageActionAvailability(
  canReply: true,
  canForward: true,
  canCopy: true,
  canDelete: true,
  canReact: true,
);

const _report = FlareMessageMenuEntry(
  id: 'report',
  label: '举报',
  icon: 'report',
);

class _Host extends StatefulWidget {
  const _Host({
    super.key,
    required this.log,
    this.snapshots = const {},
    this.observers = const [],
  });

  final List<String> log;
  final Map<String, FlareMessageActionAvailability> snapshots;
  final List<NavigatorObserver> observers;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late final Map<String, FlareMessageActionAvailability> snapshots = {
    ...widget.snapshots,
  };

  String conversation = 'first';
  String window = 'latest';
  bool allowed = true;
  List<FlareMessageData> messages = [_msg('m1', 'one'), _msg('m2', 'two')];

  void arrive(String id) => setState(() => snapshots[id] = _snapshot);

  void change(String id, FlareMessageActionAvailability snapshot) =>
      setState(() => snapshots[id] = snapshot);

  /// The host drops a snapshot that no longer holds (the message moved, or the
  /// snapshot grew old) and redraws.
  void drop(String id) => setState(() => snapshots.remove(id));

  /// A redraw that changes nothing the menu reads.
  void redraw() => setState(() {});

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorObservers: widget.observers,
    home: Scaffold(
      body: FlareMessageList(
        currentUserId: 'me',
        conversationId: conversation,
        windowId: window,
        canLocateMessage: (_) => allowed,
        messages: messages,
        availableIntents: {FlareMessageIntentAction.react},
        onIntent: (intent) {
          switch (intent) {
            case FlareReactIntent():
              {
                final m = intent.message;
                final emoji = intent.emoji;
                widget.log.add('react ${m.id} $emoji');
              }
            default:
              break;
          }
          return null;
        },
        menu: FlareMessageMenuSource(
          availability: (m) => snapshots[m.id],
          prefetch: (ids) => widget.log.add('prefetch ${ids.join(',')}'),
          hiddenActions: const {'forward'},
          extraActions: (_) => const [_report],
          perform: (m, id) => widget.log.add('perform ${m.id} $id'),
        ),
      ),
    ),
  );
}

/// Counts the routes that leave: an open menu that follows its snapshot never
/// closes to do it.
class _Pops extends NavigatorObserver {
  int count = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}

Finder get _pointerMenu => find.byWidgetPredicate(
  (widget) => widget.runtimeType.toString() == '_ActionMenuPanel',
);

void main() {
  _menuValidityTests();
  const strings = FlareStrings();
  final message = _msg('m1', 'one');
  final source = FlareMessageMenuSource(
    availability: (m) => m.id == 'm1' ? _snapshot : null,
    hiddenActions: const {'forward'},
    extraActions: (m) => m.senderId == 'me' ? const [] : const [_report],
    perform: (_, _) {},
  );

  test('the host entries follow the message', () {
    final mine = FlareMessageData(
      id: 'm1',
      senderId: 'me',
      senderName: 'Me',
      content: const FlareTextContent('one'),
    );
    expect(
      source.entriesFor(mine, strings)!.map((e) => e.id),
      isNot(contains('report')),
    );
    expect(
      source.entriesFor(message, strings)!.map((e) => e.id),
      contains('report'),
    );
    expect(source.extraActionsFor(mine), isEmpty);
    expect(
      FlareMessageMenuSource(
        availability: (_) => null,
        perform: (_, _) {},
      ).extraActionsFor(message),
      isEmpty,
    );
  });

  test('one entry list behind both menus', () {
    final entries = source.entriesFor(message, strings)!;
    expect(
      entries.map((e) => e.id),
      messageMenuEntries(
        _snapshot,
        strings,
        hidden: const {'forward'},
        extra: const [_report],
        content: message.content,
      ).map((e) => e.id),
    );
    expect(entries.map((e) => e.id), [
      'reply',
      'mark',
      'copy',
      'deleteSelf',
      'report',
    ]);
    final items = flareMessagePointerMenuItems(entries, strings);
    // The sheet's three sections (P5-1): reply and copy quick, mark and the
    // host's report in the list, delete alone in the red section.
    expect(items.map((i) => i.id), [
      'reply',
      'copy',
      'mark',
      'report',
      'deleteSelf',
    ]);
    expect(items.where((i) => i.danger).map((i) => i.id), ['deleteSelf']);
    expect(items.map((i) => i.group), [
      'quick',
      'quick',
      'list',
      'list',
      'danger',
    ]);
  });

  test('with reactions the first section ends with the reactions row', () {
    final items = flareMessagePointerMenuItems(
      source.entriesFor(message, strings),
      strings,
      reactions: true,
    );
    expect(items.map((i) => i.id), [
      'reply',
      'copy',
      FlareMessageMenuSource.reactionsEntryId,
      'mark',
      'report',
      'deleteSelf',
    ]);
    final row = items[2];
    expect(row.label, strings.messageActionReactions);
    expect(row.group, 'quick');
    expect(row.submenu, isTrue);
  });

  test(
    'the pointer menu has the sheet\'s sections and ends with recall and delete as one danger group',
    () {
      final entries = messageMenuEntries(
        const FlareMessageActionAvailability(
          canReply: true,
          canForward: true,
          canRecall: true,
          canDelete: true,
          canCopy: true,
          canPin: true,
        ),
        strings,
        content: const FlareTextContent('hi'),
      );
      final items = flareMessagePointerMenuItems(entries, strings);
      expect(items.map((i) => i.id), [
        'reply',
        'forward',
        'copy',
        'pin',
        'mark',
        'pinSelf',
        'recall',
        'deleteSelf',
      ]);
      expect(items.where((i) => i.danger).map((i) => i.id), [
        'recall',
        'deleteSelf',
      ]);
    },
  );

  test('without a snapshot the pointer menu is one disabled loading entry', () {
    expect(source.entriesFor(_msg('m2', 'two'), strings), isNull);
    final items = flareMessagePointerMenuItems(null, strings);
    expect(items, hasLength(1));
    expect(items.single.label, strings.messageMenuLoading);
    expect(items.single.enabled, isFalse);
  });

  testWidgets('rows on screen are prefetched once, in one call', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(_Host(log: log));
    await tester.pump();
    expect(log, hasLength(1));
    expect(log.single.startsWith('prefetch '), isTrue);
    expect(log.single.substring(9).split(',').toSet(), {'m1', 'm2'});
    // A rebuild of rows already on screen asks again for nothing.
    tester.state<_HostState>(find.byType(_Host)).arrive('m1');
    await tester.pump();
    await tester.pump();
    expect(log, hasLength(1));
  });

  testWidgets('a long press opens the sheet from the same entries', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(
      _Host(log: log, snapshots: const {'m1': _snapshot}),
    );
    await tester.pump();
    log.clear();
    await tester.longPress(find.text('one'));
    await tester.pumpAndSettle();
    expect(find.byType(FlareMessageActionSheet), findsOneWidget);
    for (final entry in source.entriesFor(message, strings)!) {
      expect(find.text(entry.label), findsOneWidget, reason: entry.id);
    }
    expect(find.text(strings.messageActionForward), findsNothing);
    // The sheet's list rows are taller now (Vue's 44pt icon discs): bring the
    // last one into view first.
    await tester.ensureVisible(find.text('举报'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('举报'));
    await tester.pumpAndSettle();
    expect(log, ['perform m1 report']);
  });

  testWidgets('a reaction from the sheet goes to onReact', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _Host(log: log, snapshots: const {'m1': _snapshot}),
    );
    await tester.pump();
    log.clear();
    await tester.longPress(find.text('one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(flareQuickReactions.first));
    await tester.pumpAndSettle();
    expect(log, ['react m1 ${flareQuickReactions.first}']);
  });

  testWidgets('a long press without a snapshot prefetches, then opens once '
      'the host has read', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(_Host(log: log));
    await tester.pump();
    log.clear();
    await tester.longPress(find.text('two'));
    await tester.pumpAndSettle();
    expect(log, ['prefetch m2']);
    expect(find.byType(FlareMessageActionSheet), findsNothing);
    tester.state<_HostState>(find.byType(_Host)).arrive('m2');
    await tester.pumpAndSettle();
    expect(find.byType(FlareMessageActionSheet), findsOneWidget);
    expect(find.text(strings.messageActionReply), findsOneWidget);
  });

  group('pointer', () {
    final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

    testWidgets(
      'a secondary click opens the same entries where it landed',
      variant: desktop,
      (tester) async {
        final log = <String>[];
        await tester.pumpWidget(
          _Host(log: log, snapshots: const {'m1': _snapshot}),
        );
        await tester.pump();
        log.clear();
        await tester.tapAt(
          tester.getCenter(find.text('one')),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(find.byType(FlareMessageActionSheet), findsNothing);
        for (final entry in source.entriesFor(message, strings)!) {
          expect(find.text(entry.label), findsOneWidget, reason: entry.id);
        }
        await tester.tap(find.text(strings.messageActionReply));
        await tester.pumpAndSettle();
        expect(log, ['perform m1 reply']);
      },
    );

    testWidgets(
      "the hover toolbar hides while that message's menu is open (D14)",
      variant: desktop,
      (tester) async {
        await tester.pumpWidget(
          _Host(log: <String>[], snapshots: const {'m1': _snapshot}),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(1, 1));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.text('one')));
        await tester.pump();
        final toolbar = find.byKey(FlareMessageBubble.hoverToolbarKey);
        expect(toolbar, findsOneWidget);

        // Opened from the toolbar's more key, the mouse still on the message.
        await tester.tap(
          find.descendant(
            of: toolbar,
            matching: find.bySemanticsLabel(strings.more),
          ),
        );
        await tester.pumpAndSettle();
        expect(_pointerMenu, findsOneWidget);
        expect(toolbar, findsNothing);
        await mouse.moveTo(tester.getCenter(find.text('one')));
        await tester.pumpAndSettle();
        expect(toolbar, findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(_pointerMenu, findsNothing);
        await mouse.moveTo(tester.getCenter(find.text('two')));
        await mouse.moveTo(tester.getCenter(find.text('one')));
        await tester.pump();
        expect(toolbar, findsOneWidget, reason: 'back once the menu closes');
      },
    );

    testWidgets(
      'without a snapshot: one disabled loading entry, and a prefetch',
      variant: desktop,
      (tester) async {
        final log = <String>[];
        await tester.pumpWidget(_Host(log: log));
        await tester.pump();
        log.clear();
        await tester.tapAt(
          tester.getCenter(find.text('two')),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(log, ['prefetch m2']);
        expect(find.text(strings.messageMenuLoading), findsOneWidget);
        expect(find.text(strings.messageActionReply), findsNothing);
        await tester.tap(
          find.text(strings.messageMenuLoading),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(log, ['prefetch m2']);
      },
    );

    testWidgets(
      'an open menu turns into the entries when the snapshot arrives, in place',
      variant: desktop,
      (tester) async {
        final log = <String>[];
        final host = GlobalKey<_HostState>();
        final pops = _Pops();
        await tester.pumpWidget(_Host(key: host, log: log, observers: [pops]));
        await tester.pump();
        log.clear();
        await tester.tapAt(
          tester.getCenter(find.text('two')),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(find.text(strings.messageMenuLoading), findsOneWidget);
        final route = ModalRoute.of(tester.element(_pointerMenu));
        final edge = tester.getTopRight(_pointerMenu).dx;

        host.currentState!.arrive('m2');
        // The list rebuilds with the snapshot, then the open menu.
        await tester.pump();
        await tester.pump();
        expect(find.text(strings.messageMenuLoading), findsNothing);
        expect(find.text(strings.messageActionReply), findsOneWidget);
        expect(find.text(strings.messageActionDeleteSelf), findsOneWidget);
        expect(find.text('举报'), findsOneWidget, reason: 'the host entry');
        expect(
          find.text(strings.messageActionForward),
          findsNothing,
          reason: 'hidden by the host',
        );
        expect(pops.count, 0, reason: 'the menu did not close to refresh');
        expect(ModalRoute.of(tester.element(_pointerMenu)), same(route));
        // Still where the click landed: its end edge stays at the anchor (it may
        // open upwards now that it is taller).
        expect(tester.getTopRight(_pointerMenu).dx, edge);

        await tester.tap(find.text(strings.messageActionReply));
        await tester.pumpAndSettle();
        expect(log, ['prefetch m2', 'perform m2 reply']);
      },
    );

    testWidgets(
      'a snapshot that changes while the menu is open narrows it in place',
      variant: desktop,
      (tester) async {
        final log = <String>[];
        final host = GlobalKey<_HostState>();
        final pops = _Pops();
        await tester.pumpWidget(
          _Host(
            key: host,
            log: log,
            snapshots: const {'m1': _snapshot},
            observers: [pops],
          ),
        );
        await tester.pump();
        await tester.tapAt(
          tester.getCenter(find.text('one')),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(find.text(strings.messageActionDeleteSelf), findsOneWidget);
        expect(find.text(strings.messageActionCopy), findsOneWidget);

        host.currentState!.change(
          'm1',
          const FlareMessageActionAvailability(
            canReply: true,
            canForward: true,
            canCopy: true,
            canReact: true,
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(
          find.text(strings.messageActionDeleteSelf),
          findsNothing,
          reason: 'an action the core no longer allows leaves the menu',
        );
        expect(find.text(strings.messageActionCopy), findsOneWidget);
        expect(find.text(strings.messageActionReply), findsOneWidget);
        expect(pops.count, 0);
        expect(_pointerMenu, findsOneWidget);
      },
    );

    testWidgets(
      'a snapshot the host drops while the menu is open is asked for again by '
      'the list, once, and the answer changes the menu in place',
      variant: desktop,
      (tester) async {
        final log = <String>[];
        final host = GlobalKey<_HostState>();
        final pops = _Pops();
        await tester.pumpWidget(
          _Host(
            key: host,
            log: log,
            snapshots: const {'m1': _snapshot},
            observers: [pops],
          ),
        );
        await tester.pump();
        log.clear();
        await tester.tapAt(
          tester.getCenter(find.text('one')),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(find.text(strings.messageActionDeleteSelf), findsOneWidget);
        expect(log, isEmpty, reason: 'a snapshot was there: nothing to ask');
        final route = ModalRoute.of(tester.element(_pointerMenu));

        // Pinned elsewhere: the host's snapshot no longer holds, so it drops
        // it and redraws — and does nothing more.
        host.currentState!.drop('m1');
        await tester.pump();
        await tester.pump();
        expect(find.text(strings.messageMenuLoading), findsOneWidget);
        expect(find.text(strings.messageActionDeleteSelf), findsNothing);
        expect(log, ['prefetch m1'], reason: 'the list asks for it itself');

        // Redraws while the answer is on its way do not ask again.
        host.currentState!.redraw();
        await tester.pump();
        host.currentState!.redraw();
        await tester.pump();
        await tester.pump();
        expect(log, ['prefetch m1']);

        // The core's new answer: 取消置顶 in place of 置顶, in the same menu.
        host.currentState!.change(
          'm1',
          const FlareMessageActionAvailability(
            canReply: true,
            canCopy: true,
            canUnpin: true,
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text(strings.messageMenuLoading), findsNothing);
        expect(find.text(strings.messageActionUnpin), findsOneWidget);
        expect(find.text(strings.messageActionDeleteSelf), findsNothing);
        expect(pops.count, 0, reason: 'the menu did not close to refresh');
        expect(ModalRoute.of(tester.element(_pointerMenu)), same(route));

        // Dropped again later: asked for again, once more.
        host.currentState!.drop('m1');
        await tester.pump();
        await tester.pump();
        expect(log, ['prefetch m1', 'prefetch m1']);

        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(_pointerMenu, findsNothing);
        host.currentState!.redraw();
        await tester.pump();
        await tester.pump();
        expect(log, hasLength(2), reason: 'a closed menu asks for nothing');
      },
    );

    testWidgets(
      'the menu is 184 wide; its reactions row opens the 224 picker in its '
      'place, and a pick reacts',
      variant: desktop,
      (tester) async {
        final log = <String>[];
        await tester.pumpWidget(
          _Host(log: log, snapshots: const {'m1': _snapshot}),
        );
        await tester.pump();
        log.clear();
        await tester.tapAt(
          tester.getCenter(find.text('one')),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(_pointerMenu).width,
          FlareSizes.componentMessageContextMenuWidth,
        );
        // A separator between each of the three sections.
        expect(
          find.descendant(
            of: _pointerMenu,
            matching: find.byWidgetPredicate(
              (w) => w.runtimeType.toString() == '_ActionMenuSeparator',
            ),
          ),
          findsNWidgets(2),
        );
        await tester.tap(find.text(strings.messageActionReactions));
        await tester.pumpAndSettle();
        expect(_pointerMenu, findsNothing);
        expect(find.byType(FlareMessageReactionPicker), findsOneWidget);
        expect(
          tester.getSize(find.byType(FlareMessageReactionPicker)).width,
          FlareSizes.componentMessageReactionPickerWidth,
        );
        await tester.tap(find.text(flareQuickReactions.first));
        await tester.pumpAndSettle();
        expect(find.byType(FlareMessageReactionPicker), findsNothing);
        expect(log, ['react m1 ${flareQuickReactions.first}']);
      },
    );

    testWidgets(
      'Escape in the picker goes back to the menu',
      variant: desktop,
      (tester) async {
        final log = <String>[];
        await tester.pumpWidget(
          _Host(log: log, snapshots: const {'m1': _snapshot}),
        );
        await tester.pump();
        log.clear();
        await tester.tapAt(
          tester.getCenter(find.text('one')),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.messageActionReactions));
        await tester.pumpAndSettle();
        expect(find.byType(FlareMessageReactionPicker), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(FlareMessageReactionPicker), findsNothing);
        expect(_pointerMenu, findsOneWidget);
        expect(find.text(strings.messageActionReply), findsOneWidget);
        expect(log, isEmpty);
      },
    );

    testWidgets(
      'no reactions row when the message cannot take one',
      variant: desktop,
      (tester) async {
        await tester.pumpWidget(
          _Host(
            log: <String>[],
            snapshots: const {
              'm1': FlareMessageActionAvailability(canReply: true),
            },
          ),
        );
        await tester.pump();
        await tester.tapAt(
          tester.getCenter(find.text('one')),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(find.text(strings.messageActionReply), findsOneWidget);
        expect(find.text(strings.messageActionReactions), findsNothing);
      },
    );

    testWidgets('pointerIdiom follows the fine pointer', variant: desktop, (
      tester,
    ) async {
      late bool idiom;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              idiom = FlareMessageMenuSource.pointerIdiom(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(idiom, isTrue);
    });
  });

  testWidgets('pointerIdiom is off on a phone', (tester) async {
    late bool idiom;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            idiom = FlareMessageMenuSource.pointerIdiom(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(idiom, isFalse);
  });
}
