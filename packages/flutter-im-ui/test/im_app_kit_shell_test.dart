import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The shell contract (FR-095): the shell measures its own box, keeps every
// destination it has shown, and steps its phone navigation aside while the
// active destination shows a page beyond its root.

const _configuration = FlareIMAppConfiguration(
  features: FlareFeatureSet({'conversations', 'contacts'}),
  navigation: [
    FlareNavigationGroup(
      id: 'main',
      items: [
        FlareNavigationItem(id: 'chats', label: 'Chats', icon: 'chats'),
        FlareNavigationItem(id: 'contacts', label: 'Contacts', icon: 'people'),
      ],
    ),
  ],
);

/// A destination whose only state is its own: a counter the person bumps.
class _Counter extends StatefulWidget {
  const _Counter(this.name, this.mounts);
  final String name;
  final List<String> mounts;
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;
  @override
  void initState() {
    super.initState();
    widget.mounts.add(widget.name);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: () => setState(() => _count += 1),
      child: Text('${widget.name} $_count'),
    ),
  );
}

void _size(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _shell({
  required String active,
  required Widget Function(BuildContext, String) destination,
  bool Function(String)? isDestinationNested,
  FlareIMAppConfiguration configuration = _configuration,
  ValueChanged<String>? onNavigate,
  void Function(String, FlareApplicationResponsiveMode)? onNavigateWithMode,
}) => MaterialApp(
  home: FlareIMAppKit(
    configuration: configuration,
    activeNavigationId: active,
    onNavigate: onNavigate,
    onNavigateWithMode: onNavigateWithMode,
    destinationBuilder: destination,
    isDestinationNested: isDestinationNested,
    label: 'Reference IM',
  ),
);

FlareAdaptiveNavigation _navigation(WidgetTester tester) => tester
    .widget<FlareAdaptiveNavigation>(find.byType(FlareAdaptiveNavigation));

void main() {
  testWidgets('resolves the mode from its own box', (tester) async {
    _size(tester, 1600);
    await tester.pumpWidget(
      _shell(active: 'chats', destination: (_, id) => Text(id)),
    );
    expect(
      _navigation(tester).responsiveMode,
      FlareApplicationResponsiveMode.wideDesktop,
    );

    _size(tester, 390);
    await tester.pumpWidget(
      _shell(active: 'chats', destination: (_, id) => Text(id)),
    );
    await tester.pump();
    expect(
      _navigation(tester).responsiveMode,
      FlareApplicationResponsiveMode.mobile,
    );
  });

  testWidgets('phone search keeps its term when the keyboard dismisses', (
    tester,
  ) async {
    _size(tester, 390);
    addTearDown(tester.view.resetViewInsets);
    var tapped = false;
    await tester.pumpWidget(
      _shell(
        active: 'contacts',
        destination: (_, _) => Column(
          children: [
            const FlareSearchBar(dismissesKeyboardOnOutsideTap: true),
            TextButton(
              onPressed: () => tapped = true,
              child: const Text('Outside'),
            ),
          ],
        ),
      ),
    );
    final search = find.byType(TextField);
    await tester.enterText(search, '1357');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.byType(FlareAdaptiveNavigation), findsNothing);

    await tester.tap(find.text('Outside'));
    await tester.pump();
    expect(tapped, isTrue);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isFalse,
    );
    expect(find.text('1357'), findsOneWidget);

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.byType(FlareAdaptiveNavigation), findsOneWidget);
  });

  testWidgets('reports its resolved mode with navigation', (tester) async {
    _size(tester, 900);
    String? navigation;
    FlareApplicationResponsiveMode? mode;
    await tester.pumpWidget(
      _shell(
        active: 'chats',
        destination: (_, id) => Text(id),
        onNavigateWithMode: (id, resolvedMode) {
          navigation = id;
          mode = resolvedMode;
        },
      ),
    );

    await tester.tap(find.text('Contacts'));
    expect(navigation, 'contacts');
    expect(mode, FlareApplicationResponsiveMode.desktop);
  });

  testWidgets(
    'non-mobile app kit keeps the compact Web rail with identity and actions',
    (tester) async {
      _size(tester, 1600);
      final navigated = <String>[];
      const configuration = FlareIMAppConfiguration(
        features: FlareFeatureSet({'conversations', 'contacts'}),
        identity: FlareNavigationIdentity(
          userId: 'qa-bob',
          displayName: 'QA Bob',
          accessibilityLabel: 'QA Bob, my profile',
        ),
        searchAction: FlareNavigationItem(
          id: 'search',
          label: 'Search',
          icon: 'search',
        ),
        navigation: [
          FlareNavigationGroup(
            id: 'main',
            items: [
              FlareNavigationItem(id: 'chats', label: 'Chats', icon: 'chats'),
              FlareNavigationItem(
                id: 'contacts',
                label: 'Contacts',
                icon: 'people',
              ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        _shell(
          active: 'chats',
          configuration: configuration,
          onNavigate: navigated.add,
          destination: (_, id) => Text(id),
        ),
      );

      expect(
        _navigation(tester).presentation,
        FlareNavigationPresentation.rail,
      );
      expect(
        tester.getSize(find.byType(FlareAdaptiveNavigation)).width,
        FlareSizes.navigationRailWidth,
      );
      expect(
        tester.getSize(find.byType(FlareAdaptiveNavigation)).height,
        900,
        reason:
            'the rail surface fills the desktop shell instead of being vertically centred',
      );
      expect(find.bySemanticsLabel('QA Bob, my profile'), findsOneWidget);
      expect(find.bySemanticsLabel('Search'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('QA Bob, my profile'));
      await tester.tap(find.bySemanticsLabel('Search'));
      expect(navigated, ['profile', 'search']);
    },
  );

  testWidgets(
    'keeps a destination it has shown, with its state, across a switch and a change of mode',
    (tester) async {
      _size(tester, 1200);
      final mounts = <String>[];
      Widget shell(String active) =>
          _shell(active: active, destination: (_, id) => _Counter(id, mounts));
      await tester.pumpWidget(shell('chats'));
      await tester.tap(find.text('chats 0'));
      await tester.pump();
      await tester.tap(find.text('chats 1'));
      await tester.pump();
      expect(find.text('chats 2'), findsOneWidget);

      await tester.pumpWidget(shell('contacts'));
      await tester.pump();
      expect(find.text('contacts 0'), findsOneWidget);
      expect(find.text('chats 2'), findsNothing, reason: 'off stage');
      expect(
        find.text('chats 2', skipOffstage: false),
        findsOneWidget,
        reason: 'but still built',
      );

      // A phone-width window moves the destinations under the bottom bar.
      _size(tester, 390);
      await tester.pumpWidget(shell('chats'));
      await tester.pump();
      expect(find.text('chats 2'), findsOneWidget);
      expect(mounts, ['chats', 'contacts']);
    },
  );

  testWidgets('drops a destination whose navigation item is gone', (
    tester,
  ) async {
    _size(tester, 1200);
    final mounts = <String>[];
    await tester.pumpWidget(
      _shell(active: 'chats', destination: (_, id) => _Counter(id, mounts)),
    );
    await tester.pumpWidget(
      _shell(active: 'contacts', destination: (_, id) => _Counter(id, mounts)),
    );
    await tester.pumpWidget(
      _shell(
        active: 'contacts',
        configuration: const FlareIMAppConfiguration(
          features: FlareFeatureSet({'contacts'}),
          navigation: [
            FlareNavigationGroup(
              id: 'main',
              items: [
                FlareNavigationItem(
                  id: 'contacts',
                  label: 'Contacts',
                  icon: 'people',
                ),
              ],
            ),
          ],
        ),
        destination: (_, id) => _Counter(id, mounts),
      ),
    );
    expect(find.text('chats 0', skipOffstage: false), findsNothing);
    expect(find.text('contacts 0'), findsOneWidget);
  });

  testWidgets(
    'hides the phone navigation while the active destination shows a page with a way back',
    (tester) async {
      _size(tester, 390);
      Widget shell(bool page) => _shell(
        active: 'contacts',
        destination: (_, id) => id == 'contacts' && page
            ? FlareScreen(
                title: 'Ivy Chen',
                onBack: () {},
                child: const SizedBox(),
              )
            : FlareScreen(title: id, child: const SizedBox()),
      );
      await tester.pumpWidget(shell(false));
      await tester.pump();
      expect(find.byType(FlareAdaptiveNavigation), findsOneWidget);

      await tester.pumpWidget(shell(true));
      await tester.pump();
      await tester.pump();
      expect(find.byType(FlareAdaptiveNavigation), findsNothing);

      await tester.pumpWidget(shell(false));
      await tester.pump();
      await tester.pump();
      expect(find.byType(FlareAdaptiveNavigation), findsOneWidget);
    },
  );

  testWidgets('drilling into a detail preserves the list in its pane', (
    tester,
  ) async {
    final mounts = <String>[];
    Widget shell(bool detail) => _shell(
      active: 'contacts',
      destination: (_, id) => FlareAppLayout.drillDown(
        list: _Counter(id, mounts),
        detail: detail ? const Text('Profile') : null,
      ),
    );

    await tester.pumpWidget(shell(false));
    await tester.tap(find.text('contacts 0'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(shell(true));
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('contacts 1'), findsNothing);
    await tester.pumpWidget(shell(false));
    expect(find.text('contacts 1'), findsOneWidget);
    expect(mounts, ['contacts']);
  });

  testWidgets('host nesting hides phone navigation only for its destination', (
    tester,
  ) async {
    _size(tester, 390);
    Future<void> show(String active, {required bool nested}) async {
      await tester.pumpWidget(
        _shell(
          active: active,
          destination: (_, id) => Text(id),
          isDestinationNested: (id) => id == 'contacts' && nested,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(active), findsOneWidget);
    }

    await show('contacts', nested: true);
    expect(find.byType(FlareAdaptiveNavigation), findsNothing);
    await show('chats', nested: true);
    expect(_navigation(tester).activeId, 'chats');
    await show('contacts', nested: true);
    expect(find.byType(FlareAdaptiveNavigation), findsNothing);
    await show('contacts', nested: false);
    expect(_navigation(tester).activeId, 'contacts');
  });

  for (final sidebar in [false, true]) {
    testWidgets(
      'default workspace content is a phone root (sidebar=$sidebar)',
      (tester) async {
        _size(tester, 390);
        String? target;
        await tester.pumpWidget(
          _shell(
            active: 'contacts',
            onNavigate: (id) => target = id,
            destination: (_, _) => FlareWorkspaceFrame(
              primary: sidebar ? const Text('Wide menu') : null,
              content: const FlareScreen(title: 'Feed', child: SizedBox()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Wide menu'), findsNothing);
        expect(find.text('Feed'), findsOneWidget);
        expect(Navigator.canPop(tester.element(find.text('Feed'))), isFalse);
        expect(find.byType(FlareAdaptiveNavigation), findsOneWidget);
        await tester.tap(find.text('Chats').hitTestable());
        await tester.pumpAndSettle();
        expect(target, 'chats');
      },
    );
  }

  testWidgets('only a real list or detail makes a pane selection a page', (
    tester,
  ) async {
    _size(tester, 390);
    Future<void> show(
      FlareWorkspacePane? selection, {
      Widget? list,
      Widget? detail,
    }) async {
      await tester.pumpWidget(
        _shell(
          active: 'contacts',
          destination: (_, _) => FlareWorkspaceFrame(
            state: FlareWorkspaceState(activePane: selection),
            primary: list,
            content: const Text('Content'),
            detail: detail,
            hasDetail: detail != null,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final bar = find.byType(FlareAdaptiveNavigation);
    const list = Text('List');
    await show(FlareWorkspacePane.primary, list: list);
    expect(find.text('List'), findsOneWidget);
    expect(bar, findsOneWidget);
    await show(FlareWorkspacePane.content, list: list);
    expect(find.text('Content'), findsOneWidget);
    expect(bar, findsNothing);
    await show(null, list: list);
    expect(find.text('Content'), findsOneWidget);
    expect(bar, findsOneWidget);
    await show(FlareWorkspacePane.content);
    expect(bar, findsOneWidget);
    await show(FlareWorkspacePane.detail, detail: const Text('Detail'));
    expect(find.text('Detail'), findsOneWidget);
    expect(bar, findsNothing);
    await show(FlareWorkspacePane.detail);
    expect(find.text('Content'), findsOneWidget);
    expect(bar, findsOneWidget);
  });

  testWidgets('workspace back actions only hide the bar in the active tab', (
    tester,
  ) async {
    _size(tester, 390);
    Widget shell(String active, {required bool detail}) => _shell(
      active: active,
      destination: (_, id) => id == 'contacts'
          ? FlareWorkspaceFrame(
              primary: const Text('Wide menu'),
              content: FlareScreen(
                title: detail ? 'Profile' : 'Feed',
                onBack: detail ? () {} : null,
                child: const SizedBox(),
              ),
            )
          : const Text('Inbox'),
    );

    await tester.pumpWidget(shell('contacts', detail: true));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);
    expect(find.byType(FlareAdaptiveNavigation), findsNothing);
    await tester.pumpWidget(shell('chats', detail: true));
    await tester.pumpAndSettle();
    expect(find.text('Inbox'), findsOneWidget);
    expect(_navigation(tester).activeId, 'chats');
    await tester.pumpWidget(shell('contacts', detail: true));
    await tester.pumpAndSettle();
    expect(find.byType(FlareAdaptiveNavigation), findsNothing);
    await tester.pumpWidget(shell('contacts', detail: false));
    await tester.pumpAndSettle();
    expect(find.text('Feed'), findsOneWidget);
    expect(find.byType(FlareAdaptiveNavigation), findsOneWidget);
  });

  testWidgets('keeps the rail beside a page with a way back on wide layouts', (
    tester,
  ) async {
    _size(tester, 1200);
    await tester.pumpWidget(
      _shell(
        active: 'contacts',
        destination: (_, id) =>
            FlareScreen(title: id, onBack: () {}, child: const SizedBox()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(FlareAdaptiveNavigation), findsOneWidget);
  });

  testWidgets(
    'hands its mode down: a frame inside a phone shell shows one pane, and a chat in the list place is a page',
    (tester) async {
      _size(tester, 390);
      Widget shell(FlareWorkspacePane pane) => _shell(
        active: 'chats',
        destination: (_, id) => FlareAppLayout(
          activePane: pane,
          primary: const Text('Conversation list'),
          content: const Text('Message timeline'),
        ),
      );
      await tester.pumpWidget(shell(FlareWorkspacePane.primary));
      await tester.pump();
      expect(find.text('Conversation list'), findsOneWidget);
      expect(find.text('Message timeline'), findsNothing);
      expect(find.byType(FlareAdaptiveNavigation), findsOneWidget);

      await tester.pumpWidget(shell(FlareWorkspacePane.content));
      await tester.pump();
      await tester.pump();
      expect(find.text('Message timeline'), findsOneWidget);
      expect(find.byType(FlareAdaptiveNavigation), findsNothing);
    },
  );

  testWidgets(
    'a frame takes the mode of the shell it is in, not the mode of its own box',
    (tester) async {
      _size(tester, 1200);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              // 500 wide on its own would be a phone, which draws no navigation.
              child: SizedBox(
                width: 500,
                child: FlareDesktopAppShell(
                  navigation: _configuration.navigation,
                  activeNavigationId: 'chats',
                  content: const Text('Message timeline'),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(FlareAdaptiveNavigation), findsOneWidget);
      expect(find.text('Message timeline'), findsOneWidget);
    },
  );
}
