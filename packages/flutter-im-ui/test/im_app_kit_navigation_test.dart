import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// The shell's navigation: the rail header (avatar, ＋, search, divider),
// root visits, reselecting a root and the wide-layout shortcuts.

const _new = FlareNavigationItem(
  id: 'new',
  label: 'New',
  icon: 'add',
  menu: [
    FlareActionItem(id: 'new:start', label: 'Start chat', icon: 'chat'),
    FlareActionItem(id: 'new:addFriend', label: 'Add friend', icon: 'user-add'),
  ],
);
const _search = FlareNavigationItem(
  id: 'search',
  label: 'Search (Ctrl K)',
  icon: 'search',
  accessibilityLabel: 'Global search',
);

FlareIMAppConfiguration _configuration({bool moments = true}) =>
    FlareIMAppConfiguration(
      features: const FlareFeatureSet({'conversations'}),
      identity: const FlareNavigationIdentity(
        userId: 'qa-bob',
        displayName: 'QA Bob',
        accessibilityLabel: 'QA Bob, my profile',
      ),
      newAction: _new,
      searchAction: _search,
      navigation: [
        FlareNavigationGroup(
          id: 'main',
          items: [
            const FlareNavigationItem(
              id: 'chats',
              label: 'Chats',
              icon: 'chats',
            ),
            const FlareNavigationItem(
              id: 'contacts',
              label: 'Contacts',
              icon: 'people',
            ),
            if (moments)
              const FlareNavigationItem(
                id: 'moments',
                label: 'Moments',
                icon: 'moments',
              ),
          ],
        ),
      ],
    );

void _size(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _shell({
  required String active,
  FlareIMAppConfiguration? configuration,
  List<String>? navigated,
  List<FlareDesktopShortcutAction>? shortcuts,
  Widget Function(BuildContext, String)? destination,
}) => MaterialApp(
  home: FlareIMAppKit(
    configuration: configuration ?? _configuration(),
    activeNavigationId: active,
    onNavigate: navigated?.add,
    onShortcut: shortcuts?.add,
    destinationBuilder: destination ?? (_, id) => Text('page $id'),
    label: 'Reference IM',
  ),
);

/// The ＋'s brand circle.
final _addCircle = find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.decoration is BoxDecoration &&
      (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
      w.child is FlareIcon &&
      (w.child! as FlareIcon).name == 'add',
);

Finder _railPart(Finder finder) =>
    find.descendant(of: find.byType(FlareAdaptiveNavigation), matching: finder);

Future<void> _primary(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'the rail stacks avatar, ＋, search and a short divider above the roots',
    (tester) async {
      _size(tester, 1280);
      final navigated = <String>[];
      await tester.pumpWidget(_shell(active: 'chats', navigated: navigated));

      final avatar = _railPart(find.byType(FlareAvatar));
      expect(tester.getSize(avatar), const Size.square(FlareSizes.avatarSize));
      final add = _railPart(_addCircle);
      expect(
        tester.getSize(add),
        const Size.square(FlareSizes.navigationRailNewSize),
      );
      final searchKey = find.bySemanticsLabel('Global search');
      expect(
        tester.getSize(searchKey),
        const Size.square(FlareSizes.touchTarget),
      );
      final divider = _railPart(
        find.byWidgetPredicate(
          (w) =>
              w is SizedBox &&
              w.width == FlareSizes.navigationRailDividerWidth &&
              w.height == 1,
        ),
      );
      expect(divider, findsOneWidget);
      final chats = _railPart(find.text('Chats'));
      final tops = [
        tester.getTopLeft(avatar).dy,
        tester.getTopLeft(add).dy,
        tester.getTopLeft(searchKey).dy,
        tester.getTopLeft(divider).dy,
        tester.getTopLeft(chats).dy,
      ];
      expect(tops, [...tops]..sort(), reason: 'top to bottom in rule order');
      expect(
        [
          for (final label in ['Chats', 'Contacts', 'Moments'])
            tester.getTopLeft(_railPart(find.text(label))).dy,
        ],
        orderedEquals(
          [
            for (final label in ['Chats', 'Contacts', 'Moments'])
              tester.getTopLeft(_railPart(find.text(label))).dy,
          ]..sort(),
        ),
      );

      await tester.tap(find.bySemanticsLabel('QA Bob, my profile'));
      await tester.tap(searchKey);
      expect(navigated, ['profile', 'search']);
    },
  );

  testWidgets('the avatar takes keyboard focus and names the person', (
    tester,
  ) async {
    _size(tester, 1280);
    await tester.pumpWidget(_shell(active: 'chats'));
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(
      find.ancestor(
        of: find.byElementPredicate((e) => e == focused),
        matching: find.byType(InkWell),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: find.byElementPredicate((e) => e == focused),
        matching: find.byType(FlareAvatar),
      ),
      findsOneWidget,
      reason: 'the first stop in the rail is the avatar',
    );
    expect(find.text('QA Bob'), findsOneWidget, reason: 'tooltip on focus');
  });

  testWidgets('the search key names its shortcut in its tooltip', (
    tester,
  ) async {
    _size(tester, 1280);
    await tester.pumpWidget(_shell(active: 'chats'));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(
      tester.getCenter(find.bySemanticsLabel('Global search')),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Search (Ctrl K)'), findsOneWidget);
  });

  testWidgets('the ＋ menu opens beside the rail and sends the picked id', (
    tester,
  ) async {
    _size(tester, 1280);
    final navigated = <String>[];
    await tester.pumpWidget(_shell(active: 'chats', navigated: navigated));
    await tester.tap(find.bySemanticsLabel('New'));
    await tester.pumpAndSettle();
    final start = find.text('Start chat');
    expect(start, findsOneWidget);
    expect(
      tester.getTopLeft(start).dx,
      greaterThan(FlareSizes.navigationRailWidth),
      reason: 'the menu opens to the end of the rail, not over it',
    );
    expect(
      tester.getTopLeft(start).dy,
      lessThan(tester.getTopLeft(find.text('Add friend')).dy),
    );
    await tester.tap(find.text('Add friend'));
    await tester.pumpAndSettle();
    expect(navigated, ['new:addFriend']);
  });

  testWidgets(
    'resizing to a phone dismisses the rail menu without navigating',
    (tester) async {
      _size(tester, 1280);
      final navigated = <String>[];
      await tester.pumpWidget(_shell(active: 'chats', navigated: navigated));
      await tester.tap(find.bySemanticsLabel('New'));
      await tester.pumpAndSettle();
      expect(find.text('Start chat'), findsOneWidget);

      tester.view.physicalSize = const Size(390, 900);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('New'), findsNothing);
      expect(find.text('Start chat'), findsNothing);
      expect(navigated, isEmpty);
      await tester.tap(_railPart(find.text('Contacts')));
      await tester.pumpAndSettle();
      expect(navigated, ['contacts']);
    },
  );

  testWidgets('a resize removes only the rail menu under a newer dialog', (
    tester,
  ) async {
    _size(tester, 1280);
    final navigated = <String>[];
    await tester.pumpWidget(_shell(active: 'chats', navigated: navigated));
    await tester.tap(find.bySemanticsLabel('New'));
    await tester.pumpAndSettle();
    final menu = tester.element(find.text('Start chat'));
    final page = ModalRoute.of(tester.element(find.byType(FlareIMAppKit)))!;
    expect(ModalRoute.of(menu), same(page));
    expect(page.willHandlePopInternally, isTrue);
    final dialog = showDialog<void>(
      context: tester.element(find.byType(FlareIMAppKit)),
      builder: (context) => SimpleDialog(
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close dialog'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(390, 900);
    await tester.pumpAndSettle();
    expect(menu.mounted, isFalse);
    expect(page.isActive, isTrue);
    expect(page.willHandlePopInternally, isFalse);
    await tester.tap(find.text('Close dialog'));
    await tester.pumpAndSettle();
    await dialog;
    expect(navigated, isEmpty);
    expect(
      Navigator.canPop(tester.element(find.byType(FlareIMAppKit))),
      isFalse,
    );
  });

  testWidgets(
    'a removed active root falls back to the latest visit and tells the host',
    (tester) async {
      _size(tester, 1280);
      final navigated = <String>[];
      await tester.pumpWidget(_shell(active: 'contacts', navigated: navigated));
      await tester.pumpWidget(_shell(active: 'moments', navigated: navigated));
      await tester.pumpWidget(
        _shell(
          active: 'moments',
          navigated: navigated,
          configuration: _configuration(moments: false),
        ),
      );
      await tester.pump();
      expect(find.text('page contacts'), findsOneWidget);
      expect(find.text('page moments', skipOffstage: false), findsNothing);
      expect(navigated, ['contacts']);
    },
  );

  testWidgets(
    'tapping the active root at its root scrolls its list to the top',
    (tester) async {
      _size(tester, 390);
      final navigated = <String>[];
      await tester.pumpWidget(
        _shell(
          active: 'chats',
          navigated: navigated,
          destination: (_, id) => FlareConversationListContainer(
            child: ListView(
              children: [
                for (var i = 0; i < 60; i++)
                  SizedBox(height: 60, child: Text('$id row $i')),
              ],
            ),
          ),
        ),
      );
      await tester.drag(find.text('chats row 3'), const Offset(0, -1200));
      await tester.pumpAndSettle();
      expect(find.text('chats row 0'), findsNothing);

      await tester.tap(_railPart(find.text('Chats')));
      await tester.pumpAndSettle();
      expect(find.text('chats row 0'), findsOneWidget);
      expect(navigated, ['chats'], reason: 'the host still hears the tap');
    },
  );

  testWidgets('H006 a plain root list also scrolls on reselect', (
    tester,
  ) async {
    _size(tester, 1280);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _shell(
        active: 'chats',
        navigated: [],
        destination: (_, id) => ListView(
          controller: scroll,
          children: const [SizedBox(height: 3000)],
        ),
      ),
    );
    scroll.jumpTo(600);
    await tester.tap(_railPart(find.text('Chats')));
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
  });

  testWidgets(
    'wide shortcuts: Primary+K searches, Primary+N opens ＋, F and Comma go to the host',
    (tester) async {
      _size(tester, 1280);
      final navigated = <String>[];
      final shortcuts = <FlareDesktopShortcutAction>[];
      await tester.pumpWidget(
        _shell(active: 'chats', navigated: navigated, shortcuts: shortcuts),
      );
      await tester.pump();

      await _primary(tester, LogicalKeyboardKey.keyK);
      expect(navigated, ['search']);

      await _primary(tester, LogicalKeyboardKey.keyF);
      await _primary(tester, LogicalKeyboardKey.comma);
      expect(shortcuts, [
        FlareDesktopShortcutAction.search,
        FlareDesktopShortcutAction.openSettings,
      ]);

      await _primary(tester, LogicalKeyboardKey.keyN);
      expect(find.text('Start chat'), findsOneWidget);
      // A modal is up: the shell's shortcuts stay quiet.
      await _primary(tester, LogicalKeyboardKey.keyK);
      expect(navigated, ['search']);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Start chat'), findsNothing);
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(
        find.descendant(
          of: find.byElementPredicate((e) => e == focused),
          matching: _addCircle,
        ),
        findsOneWidget,
        reason: 'Escape hands focus back to the ＋',
      );
    },
  );

  testWidgets('the phone bottom bar leaves the rail header out', (
    tester,
  ) async {
    _size(tester, 390);
    await tester.pumpWidget(_shell(active: 'chats'));
    expect(_railPart(find.byType(FlareAvatar)), findsNothing);
    expect(find.bySemanticsLabel('Global search'), findsNothing);
    expect(find.bySemanticsLabel('New'), findsNothing);
  });
}
