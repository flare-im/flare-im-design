import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// P6-10 personal and group cards, P6-11 the profile's context lines.

const _strings = FlareStrings();

Widget _host(Widget child, {double textScale = 1}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: Scaffold(
      body: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

Finder get _shell => find.byKey(FlareMessageCardShell.surfaceKey);
Finder get _chevron => find.byWidgetPredicate(
  (widget) => widget is FlareIcon && widget.name == 'chevron-right',
);

void main() {
  test('a card names a person by default only with a user id', () {
    expect(
      const FlareCardContent(title: 'Ivy', userId: 'u9').kind,
      FlareCardKind.personal,
    );
    expect(const FlareCardContent(title: 'Ivy').kind, FlareCardKind.generic);
    expect(
      const FlareCardContent(title: 'Team', kind: FlareCardKind.group).kind,
      FlareCardKind.group,
    );
  });

  testWidgets('a personal card is 300 wide with a 48 avatar and opens the '
      'person from its footer', (tester) async {
    String? opened;
    await tester.pumpWidget(
      _host(
        FlareMessageContentView(
          content: const FlareCardContent(
            title: 'Ivy',
            userId: 'u9',
            subtitle: 'view profile',
            sourceLabel: 'Shared by Bo',
          ),
          onCardOpen: (id) => opened = id,
        ),
      ),
    );
    expect(tester.getSize(_shell).width, FlareSizes.componentPersonalCardWidth);
    expect(
      tester.getSize(find.byType(FlareAvatar)).width,
      FlareSizes.componentPersonalCardAvatarSize,
    );
    expect(find.text(_strings.cardPersonal), findsOneWidget);
    expect(_chevron, findsOneWidget);
    // The host's disclosable line, never the sender's subtitle.
    expect(find.text('Shared by Bo'), findsOneWidget);
    expect(find.text('view profile'), findsNothing);

    await tester.tap(find.text(_strings.cardPersonal));
    expect(opened, 'u9');
  });

  testWidgets('a personal card without a handler only displays', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const FlareMessageContentView(
          content: FlareCardContent(title: 'Ivy', userId: 'u9'),
        ),
      ),
    );
    expect(find.text(_strings.cardPersonal), findsOneWidget);
    expect(_chevron, findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('a group card is read only and never shows a raw type', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _host(
        FlareMessageContentView(
          content: const FlareCardContent(
            title: 'Team',
            subtitle: 'group',
            kind: FlareCardKind.group,
          ),
          onCardOpen: (_) => opened++,
          onMediaAction: (_) => opened++,
        ),
      ),
    );
    expect(tester.getSize(_shell).width, FlareSizes.componentPersonalCardWidth);
    expect(find.text(_strings.cardGroupReadOnly), findsOneWidget);
    expect(find.text('group'), findsNothing);
    expect(_chevron, findsNothing);
    expect(find.byType(InkWell), findsNothing);
    await tester.tap(find.text('Team'));
    expect(opened, 0);
  });

  testWidgets('a generic card keeps the rich card width and no footer', (
    tester,
  ) async {
    FlareMessageContent? acted;
    await tester.pumpWidget(
      _host(
        FlareMessageContentView(
          content: const FlareCardContent(title: 'App', subtitle: 'Open app'),
          onMediaAction: (content) => acted = content,
        ),
      ),
    );
    expect(
      tester.getSize(_shell).width,
      lessThanOrEqualTo(FlareSizes.componentRichCardWidth),
    );
    expect(
      tester.getSize(find.byType(FlareAvatar)).width,
      FlareSizes.avatarSize,
    );
    expect(find.text('Open app'), findsOneWidget);
    expect(find.text(_strings.cardPersonal), findsNothing);
    expect(find.text(_strings.cardGroupReadOnly), findsNothing);
    await tester.tap(find.text('App'));
    expect(acted, isA<FlareCardContent>());
  });

  testWidgets('a card reads as one control with its footer', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(FlareContactMessage(name: 'Ivy', userId: 'u9', onOpen: (_) {})),
    );
    expect(
      tester.getSemantics(find.text('Ivy')),
      matchesSemantics(
        label: 'Ivy\n${_strings.cardPersonal}',
        isButton: true,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('a narrow window shrinks the card and large text wraps', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(260, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        const FlareMessageContentView(
          content: FlareCardContent(
            title: 'A very long display name that has to wrap',
            userId: 'u9',
          ),
        ),
        textScale: 2,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(_shell).width, lessThanOrEqualTo(260));
  });

  testWidgets('the profile draws the host context lines under the signature, '
      'blank ones left out', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareContactDetail(
            contact: const FlareContact(
              id: 'u9',
              name: 'Ivy',
              signature: 'Hello',
            ),
            contextLines: const ['This is you', ' ', 'Shared by Bo'],
          ),
        ),
      ),
    );
    expect(find.text('This is you'), findsOneWidget);
    expect(find.text('Shared by Bo'), findsOneWidget);
    final signature = tester.getTopLeft(find.text('Hello')).dy;
    expect(
      tester.getTopLeft(find.text('This is you')).dy,
      greaterThan(signature),
    );
    expect(
      tester.getTopLeft(find.text('Shared by Bo')).dy,
      greaterThan(tester.getTopLeft(find.text('This is you')).dy),
    );
    // The 账号 line's 14 secondary text (F3).
    expect(
      tester.widget<Text>(find.text('Shared by Bo')).style!.fontSize,
      FlareSizes.fontSizeLg,
    );
  });
}
