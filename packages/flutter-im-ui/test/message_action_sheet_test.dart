import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

part 'message_picker_motion.dart';
part 'message_action_keys.dart';

void main() {
  _pickerMotionTests();
  _messageKeyTests();
  testWidgets('message action sheet emits action and reaction intents', (
    tester,
  ) async {
    String? action;
    String? reaction;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareMessageActionSheet(
            availability: const FlareMessageActionAvailability(canReact: true),
            actions: const [
              FlareMessageMenuEntry(id: 'reply', label: 'Reply', icon: 'reply'),
            ],
            reactions: const ['OK'],
            onAction: (value) => action = value,
            onReact: (value) => reaction = value,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Reply'));
    expect(action, 'reply');
    await tester.tap(find.text('OK'));
    expect(reaction, 'OK');
    expect(
      find.bySemanticsLabel(const FlareStrings().messageActionSheetLabel),
      findsOneWidget,
    );
  });

  testWidgets('a host reaction list still needs canReact', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: FlareMessageActionSheet(reactions: ['OK'])),
      ),
    );
    expect(find.text('OK'), findsNothing);
  });

  const everything = FlareMessageActionAvailability(
    canReply: true,
    canForward: true,
    canCopy: true,
    canEdit: true,
    canDelete: true,
    canRecall: true,
    canPin: true,
    canUnpin: true,
    canReact: true,
    canMultiSelect: true,
    canSave: true,
    canResend: true,
  );

  List<String> ids(
    FlareMessageActionAvailability availability, {
    Set<String> hidden = const {},
    FlareMessageContent? content = const FlareTextContent('hello'),
  }) => messageMenuActions(
    availability,
    const FlareStrings(),
    hidden: hidden,
    content: content,
  ).map((entry) => entry.id).toList();

  test('standard actions follow the core flags in contract order', () {
    expect(ids(everything), [
      'reply', 'forward', 'recall', 'resend', 'multiSelect', 'mark', 'pin', //
      'pinSelf', 'unpin', 'copy', 'preview', 'save', 'edit', 'deleteSelf',
    ]);
    expect(ids(const FlareMessageActionAvailability()), isEmpty);
    expect(ids(const FlareMessageActionAvailability(canDelete: true)), [
      'mark',
      'deleteSelf',
    ]);
    expect(ids(const FlareMessageActionAvailability(canPin: true)), [
      'pin',
      'pinSelf',
    ]);
    expect(ids(const FlareMessageActionAvailability(canMultiSelect: true)), [
      'multiSelect',
      'preview',
    ]);
    expect(ids(const FlareMessageActionAvailability(canUnpin: true)), [
      'unpin',
    ]);
    expect(ids(const FlareMessageActionAvailability(canResend: true)), [
      'resend',
    ]);
    expect(ids(const FlareMessageActionAvailability(canReact: true)), isEmpty);
    expect(ids(everything, hidden: {'multiSelect', 'preview'}), hasLength(12));
  });

  test('copy needs text to copy, whatever the core allows', () {
    // The core's canCopy comes from `text_for_storage()`, which hands back a
    // preview token ("[图片]") for media: it would offer a Copy that copies
    // nothing. The kit asks the content instead.
    for (final content in const <FlareMessageContent>[
      FlareImageContent(url: 'https://media.example/a.jpg'),
      FlareVideoContent(url: 'https://media.example/a.mp4'),
      FlareAudioContent(url: 'https://media.example/a.m4a', durationSec: 3),
      FlareFileContent(name: 'a.pdf', url: 'https://media.example/a.pdf'),
      FlareStickerContent(url: 'https://media.example/s.png'),
      FlareTextContent('   '),
    ]) {
      expect(
        ids(everything, content: content),
        isNot(contains('copy')),
        reason: content.type,
      );
    }
    // Unknown content claims nothing either.
    expect(ids(everything, content: null), isNot(contains('copy')));
    // Text, and the cards that carry a title, do copy.
    expect(
      ids(everything, content: const FlareTextContent('hi')),
      contains('copy'),
    );
    expect(
      ids(
        everything,
        content: const FlareLinkCardContent(url: 'https://e.co', title: 'Docs'),
      ),
      contains('copy'),
    );
    expect(flareCopyableText(const FlareTextContent('hi')), 'hi');
    expect(
      flareCopyableText(const FlareImageContent(url: 'https://e.co/a.jpg')),
      isNull,
    );
  });

  test('C040 copy names a visible title only when permitted', () {
    String? copyLabel(FlareMessageContent content, {bool allowed = true}) =>
        messageMenuActions(
          FlareMessageActionAvailability(canCopy: allowed),
          const FlareStrings(),
          content: content,
        ).where((entry) => entry.id == 'copy').firstOrNull?.label;

    for (final content in const [
      FlareCardContent(title: 'Title', userId: 'private'),
      FlareLinkCardContent(url: 'https://example.org', title: 'Title'),
      FlareAnnouncementContent(id: 'a', title: 'Title', body: 'Body'),
    ]) {
      expect(copyLabel(content), '复制标题');
      expect(flareCopyableText(content), 'Title');
      expect(copyLabel(content, allowed: false), isNull);
    }
    expect(copyLabel(const FlareCardContent(title: ' ')), isNull);
    expect(
      copyLabel(const FlareCardContent(title: '名片', titleIsFallback: true)),
      isNull,
    );
    expect(copyLabel(const FlareTextContent('正文')), '复制');
  });

  testWidgets(
    'C040 an untitled link shows its URL without offering to copy it',
    (tester) async {
      const link = FlareLinkCardContent(
        url: 'https://example.org/doc',
        title: ' ',
      );
      expect(flareCopyableText(link), isNull);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: FlareMessageContentView(content: link)),
        ),
      );
      expect(find.text(link.url), findsOneWidget);
    },
  );

  testWidgets('an image message has no Copy in the sheet', (tester) async {
    const strings = FlareStrings();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FlareMessageActionSheet(
            availability: FlareMessageActionAvailability(canCopy: true),
            content: FlareImageContent(url: 'https://media.example/a.jpg'),
          ),
        ),
      ),
    );
    expect(find.text(strings.messageActionCopy), findsNothing);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FlareMessageActionSheet(
            availability: FlareMessageActionAvailability(canCopy: true),
            content: FlareTextContent('ship it'),
          ),
        ),
      ),
    );
    expect(find.text(strings.messageActionCopy), findsOneWidget);
  });

  test('sections and labels belong to the kit', () {
    final entries = messageMenuActions(
      everything,
      const FlareStrings(),
      content: const FlareTextContent('hello'),
    );
    final sections = flareMessageMenuSections(entries);
    // P5-1: the first four of the quick priority; recall never in it.
    expect(sections.quick.map((e) => e.id), [
      'resend',
      'reply',
      'forward',
      'save',
    ]);
    expect(sections.list.map((e) => e.id), [
      'edit',
      'copy',
      'multiSelect',
      'preview',
      'mark',
      'pin',
      'pinSelf',
      'unpin',
    ]);
    expect(sections.danger.map((e) => e.id), ['recall', 'deleteSelf']);
    expect(entries.firstWhere((e) => e.id == 'recall').label, '撤回');
    final english = const FlareStrings().copyWith(
      messageActionRecall: 'Recall',
    );
    expect(
      messageMenuActions(
        everything,
        english,
      ).firstWhere((e) => e.id == 'recall').label,
      'Recall',
    );
  });

  test('a saved copy turns save into locate, named for a wide window or a '
      'phone', () {
    expect(ids(const FlareMessageActionAvailability(canSave: true)), ['save']);
    List<FlareMessageMenuEntry> saved({bool compact = false}) =>
        messageMenuActions(
          const FlareMessageActionAvailability(canSave: true),
          const FlareStrings(),
          saved: true,
          compact: compact,
        );
    expect(saved().map((e) => e.id), ['locate']);
    expect(saved().single.label, const FlareStrings().showInFolder);
    expect(
      saved(compact: true).single.label,
      const FlareStrings().messageActionLocate,
    );
  });

  test('a host entry lands by its id; unknown ids follow in order', () {
    final sections = flareMessageMenuSections([
      ...messageMenuActions(
        const FlareMessageActionAvailability(canReply: true, canDelete: true),
        const FlareStrings(),
      ),
      const FlareMessageMenuEntry(id: 'scan', label: 'Scan', icon: 'scan'),
      const FlareMessageMenuEntry(id: 'plugin.x', label: 'X', icon: 'more'),
      const FlareMessageMenuEntry(id: 'report', label: 'R', icon: 'report'),
      const FlareMessageMenuEntry(
        id: 'deleteForMembers',
        label: 'D',
        icon: 'delete',
      ),
      // A repeated id is listed once.
      const FlareMessageMenuEntry(id: 'scan', label: 'Scan 2', icon: 'scan'),
    ]);
    expect(sections.quick.map((e) => e.id), ['reply']);
    expect(sections.list.map((e) => e.id), [
      'mark',
      'scan',
      'report',
      'plugin.x',
    ]);
    expect(sections.danger.map((e) => e.id), [
      'deleteSelf',
      'deleteForMembers',
    ]);
    expect(sections.list.firstWhere((e) => e.id == 'scan').label, 'Scan');
  });

  test('availability reads the core json', () {
    final parsed = FlareMessageActionAvailability.fromJson({
      'canReply': true,
      'canPin': false,
      'canCopy': 'true',
      'canDelete': 1,
      'unknown': true,
    });
    expect(parsed.canReply, isTrue);
    expect(parsed.canPin || parsed.canCopy || parsed.canDelete, isFalse);
  });

  testWidgets(
    'availability drives the sheet: standard actions, hidden ones out, default reactions',
    (tester) async {
      String? action;
      String? reaction;
      const strings = FlareStrings();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageActionSheet(
              availability: const FlareMessageActionAvailability(
                canReply: true,
                canMultiSelect: true,
                canReact: true,
              ),
              hiddenActions: const {'preview'},
              onAction: (value) => action = value,
              onReact: (value) => reaction = value,
            ),
          ),
        ),
      );

      expect(find.text(strings.messageActionReply), findsOneWidget);
      expect(find.text(strings.messageActionMultiSelect), findsOneWidget);
      expect(find.text(strings.messageActionPreview), findsNothing);
      await tester.tap(find.text(strings.messageActionReply));
      expect(action, 'reply');
      await tester.tap(find.text(flareQuickReactions.first));
      expect(reaction, flareQuickReactions.first);
    },
  );

  group('FlareMessageActionSheet.show', () {
    Future<BuildContext> host(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              captured = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      );
      return captured;
    }

    const availability = FlareMessageActionAvailability(
      canReply: true,
      canReact: true,
    );

    testWidgets('a phone shows it on the kit sheet, named but untitled, and '
        'resolves with the chosen action', (tester) async {
      final semantics = tester.ensureSemantics();
      final context = await host(tester, const Size(402, 874));
      final result = FlareMessageActionSheet.show(
        context,
        availability: availability,
        reactions: const ['OK'],
      );
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(FlareMessageActionSheet),
          matching: find.byType(FlareBottomSheet),
        ),
        findsOneWidget,
      );
      final label = const FlareStrings().messageActionSheetLabel;
      expect(find.text(label), findsNothing);
      expect(find.bySemanticsLabel(label), findsOneWidget);
      await tester.tap(find.text(const FlareStrings().messageActionReply));
      await tester.pumpAndSettle();
      expect((await result)?.actionId, 'reply');
      semantics.dispose();
    });

    testWidgets('a wide window keeps it at the bottom, centred and at most '
        '520 wide; a reaction resolves', (tester) async {
      final context = await host(tester, const Size(1280, 800));
      final result = FlareMessageActionSheet.show(
        context,
        availability: availability,
        reactions: const ['OK'],
      );
      await tester.pumpAndSettle();
      expect(find.byType(FlareModal), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      final sheet = tester.getRect(find.byType(FlareBottomSheet));
      expect(sheet.width, FlareSizes.componentMessageSheetMaxWidth);
      expect(sheet.center.dx, 640);
      expect(sheet.bottom, 800);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect((await result)?.reaction, 'OK');
    });

    testWidgets('the message sheet: handle 34 x 4, corners 18, at most 72% '
        'tall with the content scrolling', (tester) async {
      final context = await host(tester, const Size(402, 600));
      unawaited(
        FlareMessageActionSheet.show(
          context,
          availability: const FlareMessageActionAvailability(
            canReply: true,
            canForward: true,
            canCopy: true,
            canEdit: true,
            canDelete: true,
            canRecall: true,
            canPin: true,
            canReact: true,
            canMultiSelect: true,
            canSave: true,
          ),
          content: const FlareTextContent('hello'),
        ),
      );
      await tester.pumpAndSettle();
      final handle = find.descendant(
        of: find.byType(FlareBottomSheet),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.constraints?.maxWidth ==
                  FlareSizes.componentMessageSheetHandleWidth,
        ),
      );
      expect(handle, findsOneWidget);
      expect(
        tester.getSize(
          find.descendant(of: handle, matching: find.byType(DecoratedBox)),
        ),
        const Size(
          FlareSizes.componentMessageSheetHandleWidth,
          FlareSizes.componentMessageSheetHandleHeight,
        ),
      );
      final frame = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(FlareBottomSheet),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        (frame.decoration as BoxDecoration).borderRadius,
        const BorderRadius.vertical(
          top: Radius.circular(FlareSizes.componentMessageSheetRadius),
        ),
      );
      expect(
        tester.getSize(find.byType(FlareBottomSheet)).height,
        lessThanOrEqualTo(600 * FlareSizes.componentMessageSheetMaxHeightRatio),
      );
      expect(find.byType(Scrollable), findsWidgets);
    });
  });

  group('P5-2 layout', () {
    Future<void> sheet(
      WidgetTester tester, {
      required FlareMessageActionAvailability availability,
      double width = 402,
      double textScale = 1,
      Set<String> selected = const {},
    }) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 1600),
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: FlareMessageActionSheet(
                  availability: availability,
                  content: const FlareTextContent('hello'),
                  selectedReactions: selected,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Finder block(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate(
        (w) => w is SizedBox && w.width != null && w.height == null,
      ),
    );

    testWidgets('reactions are 27 on 58 x 44 keys with no fill, the viewer\'s '
        'own outlined (S3)', (tester) async {
      await sheet(
        tester,
        availability: const FlareMessageActionAvailability(canReact: true),
        selected: {flareQuickReactions.first},
      );
      final emoji = tester.widget<Text>(find.text(flareQuickReactions[1]));
      expect(emoji.style?.fontSize, FlareSizes.componentMessageReactionSize);
      final key = tester.getSize(
        find.byKey(FlareMessageReactionStrip.keyOf(flareQuickReactions[1])),
      );
      expect(key, const Size(58, FlareSizes.touchTargetMin));
      BoxDecoration? decorationOf(String emoji) =>
          tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.text(emoji),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration?;
      expect(decorationOf(flareQuickReactions[1])?.color, isNull);
      expect(decorationOf(flareQuickReactions[1])?.border, isNull);
      expect(decorationOf(flareQuickReactions.first)?.border, isNotNull);
    });

    testWidgets('one quick action is centred; four share the row', (
      tester,
    ) async {
      const strings = FlareStrings();
      await sheet(
        tester,
        availability: const FlareMessageActionAvailability(canReply: true),
      );
      final one = tester.getCenter(find.text(strings.messageActionReply));
      expect(one.dx, closeTo(201, 1));
      await sheet(
        tester,
        availability: const FlareMessageActionAvailability(
          canReply: true,
          canForward: true,
          canCopy: true,
          canMultiSelect: true,
          canPin: true,
        ),
      );
      final widths = [
        for (final label in [
          strings.messageActionReply,
          strings.messageActionForward,
          strings.messageActionCopy,
          strings.messageActionMultiSelect,
        ])
          tester.getSize(block(label).first).width,
      ];
      expect(widths.toSet(), hasLength(1));
      final rows = {
        for (final label in [
          strings.messageActionReply,
          strings.messageActionMultiSelect,
        ])
          tester.getCenter(find.text(label)).dy,
      };
      expect(rows, hasLength(1));
      // Pin is the fifth: a list row.
      expect(
        tester
            .getSize(
              find
                  .ancestor(
                    of: find.text(strings.messageActionPin),
                    matching: find.byType(ConstrainedBox),
                  )
                  .first,
            )
            .height,
        greaterThanOrEqualTo(FlareSizes.componentMessageListRowMinHeight),
      );
    });

    testWidgets('quick blocks are 46 with a 23 icon and a 13 label', (
      tester,
    ) async {
      const strings = FlareStrings();
      await sheet(
        tester,
        availability: const FlareMessageActionAvailability(canReply: true),
      );
      final label = tester.widget<Text>(find.text(strings.messageActionReply));
      expect(label.style?.fontSize, FlareSizes.fontSizeMd);
      final icon = find.descendant(
        of: find.bySemanticsLabel(strings.messageActionReply),
        matching: strokeGlyph('reply'),
      );
      expect(
        tester.getSize(icon),
        const Size.square(FlareSizes.componentMessageQuickIconSize),
      );
      final tile = find.ancestor(of: icon, matching: find.byType(Container));
      expect(
        tester.getSize(tile.first),
        const Size.square(FlareSizes.componentMessageQuickBlockSize),
      );
    });

    testWidgets('large text puts the quick actions in two columns', (
      tester,
    ) async {
      const strings = FlareStrings();
      await sheet(
        tester,
        textScale: 1.4,
        availability: const FlareMessageActionAvailability(
          canReply: true,
          canForward: true,
          canCopy: true,
          canMultiSelect: true,
        ),
      );
      final reply = tester.getCenter(find.text(strings.messageActionReply));
      final forward = tester.getCenter(find.text(strings.messageActionForward));
      final copy = tester.getCenter(find.text(strings.messageActionCopy));
      expect(forward.dy, closeTo(reply.dy, 1));
      expect(copy.dy, greaterThan(reply.dy));
    });

    testWidgets('list rows are 16/500 and 52 tall; recall and delete red '
        'in their own section', (tester) async {
      const strings = FlareStrings();
      await sheet(
        tester,
        availability: const FlareMessageActionAvailability(
          canReply: true,
          canEdit: true,
          canRecall: true,
          canDelete: true,
        ),
      );
      final edit = tester.widget<Text>(find.text(strings.messageActionEdit));
      expect(edit.style?.fontSize, FlareSizes.fontSize2xl);
      // The prototype's flat rows: 16/500 (S5).
      expect(edit.style?.fontWeight, FontWeight.w500);
      final colors = FlareColors.light;
      final recall = tester.widget<Text>(
        find.text(strings.messageActionRecall),
      );
      final delete = tester.widget<Text>(
        find.text(strings.messageActionDeleteSelf),
      );
      expect(recall.style?.color, colors.errorText);
      expect(delete.style?.color, colors.errorText);
      expect(edit.style?.color, colors.textPrimary);
      // Recall is never a quick action and sits below the list.
      expect(
        tester.getCenter(find.text(strings.messageActionRecall)).dy,
        greaterThan(tester.getCenter(find.text(strings.messageActionEdit)).dy),
      );
      expect(find.byType(Divider), findsNWidgets(2));
      // A 24 icon box puts the name 50 in; a row after another opens with a
      // hairline inset 50 and 8 (S5).
      Finder rowOf(String label) => find
          .ancestor(of: find.text(label), matching: find.byType(InkWell))
          .first;
      final deleteRow = rowOf(strings.messageActionDeleteSelf);
      expect(
        tester.getTopLeft(find.text(strings.messageActionDeleteSelf)).dx -
            tester.getTopLeft(deleteRow).dx,
        50,
      );
      final line = tester.getRect(
        find.descendant(of: deleteRow, matching: find.byType(ColoredBox)),
      );
      final rowRect = tester.getRect(deleteRow);
      expect(line.left - rowRect.left, 50);
      expect(rowRect.right - line.right, 8);
      expect(line.height, 1);
      expect(
        find.descendant(
          of: rowOf(strings.messageActionRecall),
          matching: find.byType(ColoredBox),
        ),
        findsNothing,
      );
    });
  });
}
