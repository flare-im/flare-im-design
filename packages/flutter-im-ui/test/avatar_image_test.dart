import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(List<Widget> children) => MaterialApp(
  home: Scaffold(body: Column(children: children)),
);

Widget _avatar({String? url, String? localPath}) => FlareAvatar(
  userId: 'u1',
  displayName: 'Bob',
  avatarUrl: url,
  localPath: localPath,
  size: 40,
);

/// The decoded source of the only avatar picture, after checking it is decoded at 40 × dpr 2.
ImageProvider _source(WidgetTester tester) {
  final image = tester.widget<Image>(find.byType(Image)).image as ResizeImage;
  expect((image.width, image.height), (80, 80));
  return image.imageProvider;
}

void main() {
  Future<void> dpr2(WidgetTester tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    'a local copy is drawn from disk at display size, ahead of the address',
    (tester) async {
      await dpr2(tester);
      await tester.pumpWidget(
        _host([
          _avatar(url: 'https://cdn.test/a1.png', localPath: '/cache/a1.png'),
        ]),
      );
      final source = _source(tester);
      expect(source, isA<FileImage>());
      expect((source as FileImage).file.path, '/cache/a1.png');
      expect(find.text('B'), findsNothing);
    },
  );

  testWidgets('a local copy that cannot be read falls back to the address', (
    tester,
  ) async {
    await dpr2(tester);
    await tester.pumpWidget(
      _host([
        _avatar(url: 'https://cdn.test/a2.png', localPath: '/no/such/a2.png'),
      ]),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    final fallback =
        tester.widgetList<Image>(find.byType(Image)).last.image as ResizeImage;
    expect((fallback.width, fallback.height), (80, 80));
    expect(
      (fallback.imageProvider as NetworkImage).url,
      'https://cdn.test/a2.png',
    );
  });

  testWidgets('an address is never read as a file', (tester) async {
    await tester.pumpWidget(_host([_avatar(url: '/etc/passwd')]));
    expect(find.byType(Image), findsNothing);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('no source shows initials at once', (tester) async {
    await tester.pumpWidget(_host([_avatar(url: '  ')]));
    expect(find.text('B'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets(
    'the address loads at display size; initials only after it fails',
    (tester) async {
      await dpr2(tester);
      await tester.pumpWidget(_host([_avatar(url: 'https://cdn.test/a5.png')]));
      expect(_source(tester), isA<NetworkImage>());
      expect(find.text('B'), findsNothing);

      // Flutter's widget test HTTP client answers 400.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('B'), findsOneWidget);
    },
  );

  testWidgets('a new address keeps the shown picture until its own is ready', (
    tester,
  ) async {
    await dpr2(tester);
    const shown = NetworkImage('https://cdn.test/a6.png');
    final key = await ResizeImage(
      shown,
      width: 80,
      height: 80,
      policy: ResizeImagePolicy.fit,
    ).obtainKey(ImageConfiguration.empty);
    final photo = await tester.runAsync(() => createTestImage());
    imageCache.putIfAbsent(
      key,
      () =>
          OneFrameImageStreamCompleter(Future.value(ImageInfo(image: photo!))),
    );
    addTearDown(() => imageCache.evict(key));
    await tester.pumpWidget(_host([_avatar(url: shown.url)]));
    await tester.pump();
    expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);

    await tester.pumpWidget(_host([_avatar(url: 'https://cdn.test/a7.png')]));
    expect(_source(tester), isA<NetworkImage>());
    expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    expect(find.text('B'), findsNothing);
  });

  testWidgets('advancing retryGeneration retries a failed avatar instead of staying locked on initials', (
    tester,
  ) async {
    await dpr2(tester);
    await tester.pumpWidget(
      _host([
        const FlareAvatar(
          userId: 'u1',
          displayName: 'Bob',
          avatarUrl: 'https://cdn.test/retry.png',
          size: 40,
          retryGeneration: 0,
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    final beforeKey = tester.widget<Image>(find.byType(Image)).key;

    await tester.pumpWidget(
      _host([
        const FlareAvatar(
          userId: 'u1',
          displayName: 'Bob',
          avatarUrl: 'https://cdn.test/retry.png',
          size: 40,
          retryGeneration: 1,
        ),
      ]),
    );
    final afterKey = tester.widget<Image>(find.byType(Image)).key;
    expect(afterKey, isNot(beforeKey));
  });

  testWidgets('conversation list passes avatarBuilder and avatarRetryGeneration through to row avatars', (
    tester,
  ) async {
    final built = <FlareAvatar>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareConversationList(
            items: const [
              ConversationRowData(
                id: 'c1',
                title: 'Alice',
                avatarUrl: 'https://cdn.test/alice.png',
                avatarLocalPath: '/cache/alice.png',
              ),
            ],
            avatarRetryGeneration: 3,
            avatarBuilder: (avatar) {
              built.add(avatar);
              return avatar;
            },
          ),
        ),
      ),
    );
    expect(built, hasLength(1));
    expect(built.single.localPath, '/cache/alice.png');
    expect(built.single.retryGeneration, 3);
  });

  testWidgets('updating localPath switches to the new local file without getting stuck on old cache', (
    tester,
  ) async {
    await dpr2(tester);
    await tester.pumpWidget(
      _host([
        _avatar(url: 'https://cdn.test/u1.png', localPath: '/cache/u1_v1.png'),
      ]),
    );
    expect((_source(tester) as FileImage).file.path, '/cache/u1_v1.png');

    await tester.pumpWidget(
      _host([
        _avatar(url: 'https://cdn.test/u1.png', localPath: '/cache/u1_v2.png'),
      ]),
    );
    expect((_source(tester) as FileImage).file.path, '/cache/u1_v2.png');
  });

  testWidgets('profile, contact, group, moment and message models forward avatarLocalPath to FlareAvatar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(
                  height: 160,
                  child: FlareProfilePanel(
                    user: FlareUserProfile(
                      id: 'me',
                      name: 'Me',
                      avatarUrl: 'https://cdn.test/me.png',
                      avatarLocalPath: '/cache/me.png',
                    ),
                    sections: [],
                  ),
                ),
                const FlareContactItem(
                  item: FlareContact(
                    id: 'c1',
                    name: 'Ann',
                    avatarUrl: 'https://cdn.test/ann.png',
                    avatarLocalPath: '/cache/ann.png',
                  ),
                ),
                const SizedBox(
                  height: 100,
                  child: FlareGroupList(
                    items: [
                      FlareGroupSummary(
                        id: 'g1',
                        name: 'Team',
                        avatarUrl: 'https://cdn.test/team.png',
                        avatarLocalPath: '/cache/team.png',
                      ),
                    ],
                  ),
                ),
                const FlareMomentCard(
                  moment: FlareMoment(
                    id: 'm1',
                    author: FlareMomentAuthor(
                      id: 'a1',
                      name: 'Bob',
                      avatarUrl: 'https://cdn.test/bob.png',
                      avatarLocalPath: '/cache/bob.png',
                    ),
                    text: 'Hi',
                  ),
                ),
                FlareMessageBubble(
                  message: const FlareMessageData(
                    id: 'msg1',
                    senderId: 'u2',
                    senderName: 'Carl',
                    senderAvatarUrl: 'https://cdn.test/carl.png',
                    senderAvatarLocalPath: '/cache/carl.png',
                    content: FlareTextContent('Hello'),
                  ),
                  currentUserId: 'me',
                  rowPresentation: const FlareMessageRowPresentation(
                    showAvatar: true,
                    reserveAvatarSpace: true,
                    showSenderName: false,
                    avatarPlacement: FlareAvatarPlacement.leading,
                    tail: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final paths = tester
        .widgetList<FlareAvatar>(find.byType(FlareAvatar))
        .map((a) => a.localPath)
        .toList();
    expect(paths, [
      '/cache/me.png',
      '/cache/ann.png',
      '/cache/team.png',
      '/cache/bob.png',
      '/cache/carl.png',
    ]);
  });
}
