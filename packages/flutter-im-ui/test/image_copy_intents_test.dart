import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_media_controller.dart'
    show FlareMediaScope;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const strings = FlareStrings();
const first = FlareImageContent(url: 'https://example.test/first.png');
const next = FlareImageContent(url: 'https://example.test/next.png');
const last = FlareImageContent(url: 'https://example.test/last.png');

FlareMessageData message(
  String id,
  FlareMessageContent content, {
  FlareReplyTarget? replyTo,
  FlareMessageLifecycle? lifecycle,
}) => FlareMessageData(
  id: id,
  senderId: 'ivy',
  senderName: 'Ivy',
  content: content,
  replyTo: replyTo,
  lifecycle: lifecycle,
);

FlareCopyImageTarget body(String row, int index) =>
    (messageId: 'core:$row', part: FlareCopyImagePart.body, imageIndex: index);

FlareMessageMenuSource menu(FlareImageCopySource source) =>
    FlareMessageMenuSource(
      imageCopy: source,
      availability: (_) =>
          const FlareMessageActionAvailability(canReply: true, canCopy: true),
      perform: (_, _) {},
    );

Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets(
    'narrow original viewer retains a full-size copy target with large text',
    (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(320, 650);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final copied = <FlareCopyImageTarget>[];
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: FlareImagePreview(
            show: true,
            imageSrc: 'fixture',
            galleryIndex: 22,
            galleryCount: 47,
            author: 'Long author name identifying the picture',
            onDownload: () {},
            copyTarget: body('narrow', 1),
            copySource: FlareImageCopySource(
              state: (_) => FlareImageCopyState.available,
              onCopyImage: copied.add,
            ),
            imageBuilder: (_, _) => const SizedBox.expand(),
          ),
        ),
      );
      final copy = find.bySemanticsLabel(strings.mediaCopyImage);
      final rect = tester.getRect(copy);
      expect(rect.width, greaterThanOrEqualTo(FlareSizes.touchTarget));
      expect(rect.right, lessThanOrEqualTo(320));
      expect(tester.takeException(), isNull);
      await tester.tap(copy);
      expect(copied, [body('narrow', 1)]);
      semantics.dispose();
    },
  );

  testWidgets(
    'album menu omits copy off the tiles and emits only the pressed picture',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final copied = <FlareCopyImageTarget>[];
      await tester.pumpWidget(
        host(
          FlareMessageList(
            currentUserId: 'me',
            messages: [
              message(
                'album',
                const FlareImageGroupContent(
                  images: [first, next],
                  description: 'album caption',
                ),
              ),
            ],
            menu: menu(
              FlareImageCopySource(
                targetForBody: body,
                state: (_) => FlareImageCopyState.available,
                onCopyImage: copied.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final second = find.bySemanticsLabel(strings.messageImageGroupItem(2, 2));
      await tester.longPress(find.text('album caption'));
      await tester.pumpAndSettle();
      expect(find.text(strings.messageActionCopy), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      await tester.longPress(second);
      await tester.pumpAndSettle();
      final copy = find.bySemanticsLabel(strings.messageActionCopy);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, [body('album', 1)]);

      bool secondFocused() {
        var found = false;
        final tile = tester.element(second);
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((
          element,
        ) {
          found = element == tile;
          return !found;
        });
        return found;
      }

      for (var i = 0; i < 12 && !secondFocused(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(secondFocused(), isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.f10);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(copy, findsOneWidget);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, [body('album', 1), body('album', 1)]);
      semantics.dispose();
    },
  );

  testWidgets(
    'pointer menu refreshes availability and retires after a target remap',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      final semantics = tester.ensureSemantics();
      final copied = <FlareCopyImageTarget>[];
      final state = ValueNotifier(FlareImageCopyState.unavailable);
      addTearDown(state.dispose);
      var canonical = 'core:album';
      await tester.pumpWidget(
        host(
          FlareMessageList(
            currentUserId: 'me',
            messages: [
              message(
                'album',
                const FlareImageGroupContent(images: [first, next]),
              ),
            ],
            menu: menu(
              FlareImageCopySource(
                targetForBody: (_, index) => (
                  messageId: canonical,
                  part: FlareCopyImagePart.body,
                  imageIndex: index,
                ),
                state: (_) => state.value,
                onCopyImage: copied.add,
                updates: state,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final second = find.bySemanticsLabel(strings.messageImageGroupItem(2, 2));
      await tester.tapAt(
        tester.getCenter(second),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      final copy = find.text(strings.messageActionCopy);
      expect(copy, findsNothing);
      state.value = FlareImageCopyState.preparing;
      await tester.pumpAndSettle();
      expect(find.text(strings.mediaImageCopyPreparing), findsOneWidget);
      state.value = FlareImageCopyState.available;
      await tester.pumpAndSettle();
      expect(copy, findsOneWidget);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, [body('album', 1)]);

      await tester.tapAt(
        tester.getCenter(second),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      canonical = 'core:replacement';
      state.value = FlareImageCopyState.preparing;
      await tester.pumpAndSettle();
      expect(find.text(strings.mediaImageCopyPreparing), findsNothing);
      expect(copy, findsNothing);
      expect(copied, [body('album', 1)]);
      semantics.dispose();
    },
  );

  testWidgets(
    'quote image opens its own menu and summary still locates the original',
    (tester) async {
      final semantics = tester.ensureSemantics();
      const target = (
        messageId: 'core:reply',
        part: FlareCopyImagePart.quote,
        imageIndex: 0,
      );
      final copied = <FlareCopyImageTarget>[];
      final opened = <FlareCopyImageTarget>[];
      final located = <String>[];
      final state = ValueNotifier(FlareImageCopyState.available);
      addTearDown(state.dispose);
      await tester.pumpWidget(
        host(
          FlareMessageBubble(
            message: message(
              'reply',
              first,
              replyTo: const FlareReplyTarget(
                messageId: 'original',
                senderName: 'Ivy',
                summary: 'Album',
                quotedImage: FlareQuotedImagePreview(
                  target: target,
                  additionalImages: 2,
                ),
              ),
            ),
            currentUserId: 'me',
            imageCopy: FlareImageCopySource(
              state: (_) => state.value,
              onCopyImage: copied.add,
              onOpenQuotedImage: opened.add,
              updates: state,
            ),
            onLocateMessage: located.add,
          ),
        ),
      );
      final image = find.bySemanticsLabel(RegExp(strings.mediaQuotedImage));
      expect(tester.getSize(image).width, FlareSizes.touchTarget);
      expect(tester.widget<Text>(find.text('Ivy · Album')).maxLines, 1);
      await tester.tap(image);
      expect(opened, [target]);
      expect(located, isEmpty);
      await tester.longPress(image);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(strings.mediaLocateQuotedImage),
        findsOneWidget,
      );
      state.value = FlareImageCopyState.preparing;
      await tester.pumpAndSettle();
      expect(find.text(strings.mediaImageCopyPreparing), findsOneWidget);
      state.value = FlareImageCopyState.unavailable;
      await tester.pumpAndSettle();
      expect(find.text(strings.mediaImageCopyPreparing), findsNothing);
      state.value = FlareImageCopyState.available;
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(strings.messageActionCopy));
      await tester.pumpAndSettle();
      expect(copied, [target]);
      await tester.tap(find.text('Ivy · Album'));
      expect(located, ['original']);
      semantics.dispose();
    },
  );

  testWidgets(
    'gallery toolbar and shortcut use the current message index and live availability',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final state = ValueNotifier(FlareImageCopyState.available);
      addTearDown(state.dispose);
      final copied = <FlareCopyImageTarget>[];
      final source = FlareImageCopySource(
        targetForBody: body,
        state: (_) => state.value,
        onCopyImage: copied.add,
        updates: state,
      );
      await tester.pumpWidget(
        host(
          FlareMessageList(
            currentUserId: 'me',
            messages: [
              message('single', first),
              message(
                'album',
                const FlareImageGroupContent(images: [next, last]),
              ),
            ],
            menu: menu(source),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsLabel(strings.messageImageGroupItem(2, 2)),
      );
      await tester.pumpAndSettle();
      final copy = find.bySemanticsLabel(strings.mediaCopyImage);
      await tester.tap(copy);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.tap(copy);
      expect(copied, [body('album', 1), body('album', 0), body('single', 0)]);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(copied.last, body('single', 0));
      expect(copied, hasLength(4));

      state.value = FlareImageCopyState.preparing;
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(strings.mediaImageCopyPreparing));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(copied, hasLength(4));
      state.value = FlareImageCopyState.unavailable;
      await tester.pumpAndSettle();
      expect(copy, findsNothing);
      semantics.dispose();
    },
  );

  for (final scenario in [
    (
      label: 'recalled',
      lifecycle: const FlareMessageLifecycle(
        mutation: FlareMessageMutationState.recalled,
      ),
    ),
    (
      label: 'deleted',
      lifecycle: const FlareMessageLifecycle(
        mutation: FlareMessageMutationState.deleted,
      ),
    ),
    (
      label: 'ephemeral',
      lifecycle: const FlareMessageLifecycle(
        ephemeral: FlareMessageEphemeralState.burnAfterRead,
      ),
    ),
  ]) {
    testWidgets(
      '${scenario.label} image does not resolve a body copy target or show copy',
      (tester) async {
        final requested = <(String, int)>[];
        final copied = <FlareCopyImageTarget>[];
        await tester.pumpWidget(
          host(
            FlareMessageList(
              currentUserId: 'me',
              messages: [
                message(
                  '${scenario.label}-single',
                  first,
                  lifecycle: scenario.lifecycle,
                ),
                message(
                  '${scenario.label}-album',
                  const FlareImageGroupContent(images: [first, next]),
                  lifecycle: scenario.lifecycle,
                ),
              ],
              menu: menu(
                FlareImageCopySource(
                  targetForBody: (rowId, index) {
                    requested.add((rowId, index));
                    return body(rowId, index);
                  },
                  state: (_) => FlareImageCopyState.available,
                  onCopyImage: copied.add,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final scope = tester.widget<FlareMediaScope>(
          find.byType(FlareMediaScope),
        );
        scope.openPictureMenu!('${scenario.label}-single', 0);
        await tester.pumpAndSettle();
        scope.openPictureMenu!('${scenario.label}-album', 1);
        await tester.pumpAndSettle();
        expect(requested, isEmpty);
        expect(find.text(strings.messageActionCopy), findsNothing);
        expect(copied, isEmpty);
      },
    );
  }
}
