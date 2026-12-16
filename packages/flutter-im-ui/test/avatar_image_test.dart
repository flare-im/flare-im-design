import 'dart:async';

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
  setUp(() {
    FlareAvatarCache.resolver = null;
  });
  tearDown(() => FlareAvatarCache.resolver = null);

  Future<void> dpr2(WidgetTester tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    'a local copy is drawn from disk at display size, ahead of the address and the resolver',
    (tester) async {
      await dpr2(tester);
      var asked = 0;
      FlareAvatarCache.resolver = (_) async {
        asked++;
        return '/cache/other.png';
      };
      await tester.pumpWidget(
        _host([
          _avatar(url: 'https://cdn.test/a1.png', localPath: '/cache/a1.png'),
        ]),
      );
      final source = _source(tester);
      expect(source, isA<FileImage>());
      expect((source as FileImage).file.path, '/cache/a1.png');
      expect(find.text('B'), findsNothing);
      expect(asked, 0);
    },
  );

  testWidgets('an address is never read as a file', (tester) async {
    await tester.pumpWidget(_host([_avatar(url: '/etc/passwd')]));
    expect(find.byType(Image), findsNothing);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets(
    'the resolver is asked once per address; tint while pending, then the local copy',
    (tester) async {
      await dpr2(tester);
      final copy = Completer<String?>();
      var asked = 0;
      FlareAvatarCache.resolver = (url) {
        asked++;
        expect(url, 'https://cdn.test/a2.png');
        return copy.future;
      };
      await tester.pumpWidget(
        _host([
          _avatar(url: 'https://cdn.test/a2.png'),
          _avatar(url: 'https://cdn.test/a2.png'),
        ]),
      );
      expect(find.text('B'), findsNothing);
      expect(find.byType(Image), findsNothing);
      expect(asked, 1);

      copy.complete('/cache/a2.png');
      await tester.pump();
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(2));
      for (final image in images) {
        expect(
          ((image.image as ResizeImage).imageProvider as FileImage).file.path,
          '/cache/a2.png',
        );
      }

      // A later avatar draws the remembered copy in its first frame.
      await tester.pumpWidget(_host([_avatar(url: 'https://cdn.test/a2.png')]));
      expect((_source(tester) as FileImage).file.path, '/cache/a2.png');
      expect(asked, 1);
    },
  );

  testWidgets('no local copy falls back to the network address', (
    tester,
  ) async {
    await dpr2(tester);
    FlareAvatarCache.resolver = (_) async => null;
    await tester.pumpWidget(_host([_avatar(url: 'https://cdn.test/a3.png')]));
    await tester.pump();
    final source = _source(tester);
    expect(source, isA<NetworkImage>());
    expect((source as NetworkImage).url, 'https://cdn.test/a3.png');
  });

  testWidgets('a resolver error falls back to the network address', (
    tester,
  ) async {
    await dpr2(tester);
    FlareAvatarCache.resolver = (_) async => throw StateError('offline');
    await tester.pumpWidget(_host([_avatar(url: 'https://cdn.test/a4.png')]));
    await tester.pump();
    expect(_source(tester), isA<NetworkImage>());
  });

  testWidgets('no source shows initials at once', (tester) async {
    await tester.pumpWidget(_host([_avatar(url: '  ')]));
    expect(find.text('B'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets(
    'without a resolver the address loads at display size; initials only after it fails',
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

    final next = Completer<String?>();
    FlareAvatarCache.resolver = (_) => next.future;
    await tester.pumpWidget(_host([_avatar(url: 'https://cdn.test/a7.png')]));
    expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    next.complete(null);
    await tester.pump();
    expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    expect(find.text('B'), findsNothing);
  });
}
