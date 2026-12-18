import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'message_samples_data.dart';

void main() {
  final output = Platform.environment['MESSAGE_SAMPLES_SHOTS'];
  final evidence = Platform.environment['MESSAGE_SAMPLES_EVIDENCE'];
  final fontPath = Platform.environment['MESSAGE_SAMPLES_FONT'];
  final cases = readMessageSamples();

  setUpAll(() async {
    final fonts = {
      'Message Sample CJK': fontPath,
      'monospace': Platform.environment['MESSAGE_SAMPLES_MONO_FONT'],
      'Message Sample Emoji':
          Platform.environment['MESSAGE_SAMPLES_EMOJI_FONT'],
      'MaterialIcons': Platform.environment['MESSAGE_SAMPLES_ICON_FONT'],
    };
    for (final MapEntry(key: family, value: path) in fonts.entries) {
      if (path == null) continue;
      await (FontLoader(
        family,
      )..addFont(File(path).readAsBytes().then(ByteData.sublistView))).load();
    }
  });

  for (final size in [const Size(375, 812), const Size(1280, 800)]) {
    for (final brightness in Brightness.values) {
      final key = '${size.width.toInt()}-${brightness.name}';
      testWidgets('message samples $key', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        debugDefaultTargetPlatformOverride = size.width == 375
            ? TargetPlatform.android
            : TargetPlatform.linux;
        final semantics = tester.ensureSemantics();
        addTearDown(() {
          debugDefaultTargetPlatformOverride = null;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final layoutFile = evidence == null
            ? null
            : File('$evidence/layout-$key.json');
        final layout = layoutFile != null && layoutFile.existsSync()
            ? jsonDecode(layoutFile.readAsStringSync()) as SampleJson
            : <String, dynamic>{};
        final measurements = <String, dynamic>{};
        for (final sample in cases) {
          final id = sample['id'] as String;
          final rows = List<SampleJson>.from(sample['rows'] as List);
          final pane = layout[id] as SampleJson?;
          final bounds = pane == null
              ? Offset.zero & size
              : Rect.fromLTWH(
                  (pane['left'] as num).toDouble(),
                  (pane['top'] as num).toDouble(),
                  (pane['width'] as num).toDouble(),
                  (pane['height'] as num).toDouble(),
                );
          final controller = FlareMessageListController();
          final boundary = GlobalKey();
          await _mount(
            tester,
            sample,
            rows,
            brightness,
            bounds,
            boundary,
            controller,
            fontPath != null,
          );
          measurements[id] = await _capture(
            tester,
            rows,
            bounds,
            boundary,
            controller,
            output,
            '$id-$key',
          );
          await tester.pumpWidget(const SizedBox.shrink());
          controller.dispose();
          expect(tester.takeException(), isNull, reason: id);
        }
        if (evidence != null) {
          File(
            '$evidence/$key-flutter.json',
          ).writeAsStringSync(jsonEncode(measurements));
        }
        await _audit(
          tester,
          cases.first,
          brightness,
          evidence,
          key,
          fontPath != null,
        );
        semantics.dispose();
        // The binding checks debug variables before tear-down callbacks run.
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}

Future<void> _mount(
  WidgetTester tester,
  SampleJson sample,
  List<SampleJson> rows,
  Brightness brightness,
  Rect bounds,
  GlobalKey boundary,
  FlareMessageListController controller,
  bool customFont, {
  double scale = 1,
  bool reduce = false,
}) async {
  final unreadAt = rows.indexWhere((row) => row['unreadDivider'] == true);
  final messages = rows
      .where((row) => row['unreadDivider'] != true)
      .map(sampleMessage)
      .toList();
  final active = sample['scene'] != 'projection' && sample['id'] != 'all-apps';
  final theme = ThemeData(
    brightness: brightness,
    fontFamily: customFont ? 'Message Sample CJK' : null,
    fontFamilyFallback: customFont ? const ['Message Sample Emoji'] : null,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: RepaintBoundary(
        key: boundary,
        child: Scaffold(
          backgroundColor: FlareColors.of(brightness).bgPrimary,
          body: MediaQuery(
            data: MediaQueryData.fromView(tester.view).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduce,
            ),
            child: Stack(
              children: [
                Positioned.fromRect(
                  rect: bounds,
                  child: FlareContentScope(
                    builders: sampleRenderers,
                    onOpenEphemeral: (_) {},
                    child: FlareMessageList(
                      controller: controller,
                      conversationId: sample['id'] as String,
                      messages: messages,
                      currentUserId: 'me',
                      conversationKind: sample['conversationKind'] == 'group'
                          ? FlareConversationKind.group
                          : FlareConversationKind.single,
                      showSelfAvatar: false,
                      menu: FlareMessageMenuSource(
                        availability: (message) =>
                            FlareMessageActionAvailability(
                              canCopy: message.content is FlareRichTextContent,
                            ),
                        perform: (_, _) {},
                      ),
                      locale: 'zh-CN',
                      unreadFromId: unreadAt >= 0
                          ? rows[unreadAt + 1]['id'] as String
                          : null,
                      mediaDownloadStates: {
                        for (final row in rows)
                          if (row['downloadStatus'] != null)
                            row['id'] as String: FlareMediaDownloadState(
                              status: FlareMediaDownloadStatus.values.byName(
                                row['downloadStatus'] as String,
                              ),
                            ),
                      },
                      availableIntents: {
                        FlareMessageIntentAction.openFile,
                        FlareMessageIntentAction.cardOpen,
                        FlareMessageIntentAction.readReceiptOpen,
                        FlareMessageIntentAction.mediaDownload,
                        FlareMessageIntentAction.mediaReveal,
                        FlareMessageIntentAction.resend,
                        FlareMessageIntentAction.resumeUpload,
                        FlareMessageIntentAction.cancelUpload,
                        if (active) FlareMessageIntentAction.vote,
                        if (active) FlareMessageIntentAction.openPollDetails,
                        if (active) FlareMessageIntentAction.taskToggle,
                        for (final row in messages)
                          if (row.cardPresentation case final card?) ...{
                            if (card.headerAction case final action?)
                              action.action,
                            for (final item in card.actions) item.action,
                          },
                      },
                      onIntent: (_) => null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

Future<Map<String, dynamic>> _capture(
  WidgetTester tester,
  List<SampleJson> rows,
  Rect bounds,
  GlobalKey boundary,
  FlareMessageListController controller,
  String? output,
  String key,
) async {
  final scroll = controller.scroll;
  final timeline = find
      .descendant(
        of: find.byType(FlareMessageList),
        matching: find.byType(Scrollable),
      )
      .first;
  final screenshots = <List<int>>[];
  final measured = <String, Object?>{};
  for (var page = 1; page <= 20; page++) {
    await tester.pump();
    if (output != null) await _decodeFixtureImages(tester);
    for (final row in rows) {
      final id = row['id'] as String;
      final finder = find.byKey(ValueKey(id), skipOffstage: false);
      final elements = finder
          .evaluate()
          .where((element) => element.renderObject is RenderBox)
          .toList();
      if (elements.isEmpty) continue;
      measured[id] = _inspect(
        elements.last,
        bounds,
        scroll.position.maxScrollExtent - scroll.offset,
      );
    }
    if (output != null) {
      final bytes = await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        try {
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          return png.buffer.asUint8List();
        } finally {
          image.dispose();
        }
      });
      screenshots.add(bytes!);
    }
    final end = scroll.position.maxScrollExtent;
    if (scroll.offset >= end - 1) {
      expect(
        measured.keys.toSet(),
        rows
            .where((row) => row['unreadDivider'] != true)
            .map((row) => row['id'])
            .toSet(),
        reason: key,
      );
      if (measured['all-2'] case {
        'nodes': final List nodes,
      } when output != null) {
        expect(
          nodes.any(
            (node) =>
                node is Map &&
                node['kind'] == 'image' &&
                node['decoded'] == true,
          ),
          isTrue,
          reason: 'The shared fixture photo must decode',
        );
      }
      final split = key.lastIndexOf('-', key.lastIndexOf('-') - 1);
      for (final (index, bytes) in screenshots.reversed.indexed) {
        final marker = index == 0
            ? ''
            : '-${(index + 1).toString().padLeft(2, '0')}';
        final name =
            '${key.substring(0, split)}$marker${key.substring(split)}-flutter.png';
        File('$output/$name').writeAsBytesSync(bytes);
      }
      return {'rows': measured, 'canvas': _rect(bounds)};
    }
    await tester.timedDrag(
      timeline,
      Offset(0, bounds.height * 0.7),
      const Duration(milliseconds: 640),
    );
    await tester.pump(const Duration(milliseconds: 150));
  }
  throw StateError('Screenshot limit exceeded: $key');
}

Future<void> _decodeFixtureImages(WidgetTester tester) async {
  final images = find.byType(Image).evaluate().where((element) {
    final provider = (element.widget as Image).image;
    final original = provider is ResizeImage
        ? provider.imageProvider
        : provider;
    return original is MemoryImage ||
        original is AssetImage ||
        (original is NetworkImage &&
            Uri.tryParse(original.url)?.host == 'media.example.invalid');
  }).toList();
  await tester.runAsync(() async {
    await Future.wait(
      images.map((element) {
        return precacheImage(
          (element.widget as Image).image,
          element,
          onError: (error, stackTrace) {
            // The network fixtures include deliberate decode failures. The widget
            // draws its reload state when the stream reports the same error.
          },
        );
      }),
    );
  });
  await tester.pump();
}

List<double> _rect(Rect rect) => [
  rect.left,
  rect.top,
  rect.width,
  rect.height,
].map((value) => double.parse(value.toStringAsFixed(2))).toList();

String? _color(Color? value) => value == null
    ? null
    : '#${value.toARGB32().toRadixString(16).padLeft(8, '0')}';

Map<String, Object?> _inspect(Element row, Rect canvas, double scroll) {
  final nodes = <Map<String, Object?>>[];
  final seen = <RenderObject>{};
  Rect bounds(RenderBox box) =>
      (box.localToGlobal(Offset.zero) - canvas.topLeft + Offset(0, scroll)) &
      box.size;

  void visit(Element element) {
    final widget = element.widget;
    if (element is RenderObjectElement && element.renderObject is RenderBox) {
      final box = element.renderObject as RenderBox;
      if (box.hasSize && seen.add(box)) {
        if (box is RenderParagraph) {
          final runs = _textRuns(box.text).toList();
          final style = runs.firstOrNull?.style ?? box.text.style;
          nodes.add({
            'kind': 'text',
            'text': box.text.toPlainText(),
            'box': _rect(bounds(box)),
            'font': style?.fontSize,
            'weight': style?.fontWeight?.value,
            'height': style?.height,
            'color': _color(style?.color),
            'runs': [
              for (final run in runs)
                {
                  'text': run.text,
                  'font': run.style.fontSize,
                  'weight': run.style.fontWeight?.value,
                  'color': _color(run.style.color),
                  'height': run.style.height,
                },
            ],
            'maxLines': box.maxLines,
            'overflow': box.didExceedMaxLines,
            'scaledFont': style?.fontSize == null
                ? null
                : box.textScaler.scale(style!.fontSize!),
          });
        }
        if (box is RenderDecoratedBox && box.decoration is BoxDecoration) {
          final d = box.decoration as BoxDecoration;
          if (d.color != null || d.border != null || d.gradient != null) {
            final radius = d.borderRadius?.resolve(TextDirection.ltr);
            nodes.add({
              'kind': 'decoration',
              'box': _rect(bounds(box)),
              'bg': _color(d.color),
              'border': d.border?.toString(),
              'gradient': d.gradient?.colors.map(_color).toList(),
              'radius': radius == null
                  ? null
                  : [
                      radius.topLeft.x,
                      radius.topRight.x,
                      radius.bottomRight.x,
                      radius.bottomLeft.x,
                    ],
            });
          }
        }
        if (box is RenderClipRRect) {
          final radius = box.borderRadius.resolve(TextDirection.ltr);
          nodes.add({
            'kind': 'clip',
            'box': _rect(bounds(box)),
            'radius': [
              radius.topLeft.x,
              radius.topRight.x,
              radius.bottomRight.x,
              radius.bottomLeft.x,
            ],
          });
        }
        if (box is RenderImage) {
          nodes.add({
            'kind': 'image',
            'box': _rect(bounds(box)),
            'decoded': box.image != null,
          });
        }
        if (box is RenderPadding) {
          nodes.add({
            'kind': 'padding',
            'box': _rect(bounds(box)),
            'padding': box.padding.toString(),
          });
        }
        if (widget is Semantics &&
            widget.properties.label?.isNotEmpty == true) {
          nodes.add({
            'kind': 'semantics',
            'box': _rect(bounds(box)),
            'label': widget.properties.label,
            'button': widget.properties.button,
            'value': widget.properties.value,
          });
        }
      }
    }
    element.visitChildren(visit);
  }

  visit(row);
  return {'box': _rect(bounds(row.renderObject! as RenderBox)), 'nodes': nodes};
}

Iterable<({String text, TextStyle style})> _textRuns(
  InlineSpan span, [
  TextStyle inherited = const TextStyle(),
]) sync* {
  if (span is! TextSpan) return;
  final style = inherited.merge(span.style);
  if (span.text case final text? when text.isNotEmpty)
    yield (text: text, style: style);
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _textRuns(child, style);
  }
}

Future<void> _audit(
  WidgetTester tester,
  SampleJson sample,
  Brightness brightness,
  String? evidence,
  String key,
  bool font,
) async {
  final result = <String, Object?>{};
  final rows = List<SampleJson>.from(sample['rows'] as List).take(4).toList();
  final viewport = tester.view.physicalSize;
  for (final mode in ['normal', 'large', 'narrow', 'reduce']) {
    final size = mode == 'narrow' ? Size(320, viewport.height) : viewport;
    tester.view.physicalSize = size;
    final area = Offset.zero & size;
    final controller = FlareMessageListController();
    final boundary = GlobalKey();
    await _mount(
      tester,
      sample,
      rows,
      brightness,
      area,
      boundary,
      controller,
      font,
      scale: mode == 'large' ? 2 : 1,
      reduce: mode == 'reduce',
    );
    result[mode] = await _capture(
      tester,
      rows,
      area,
      boundary,
      controller,
      null,
      key,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    expect(tester.takeException(), isNull, reason: mode);
  }
  if (evidence != null)
    File(
      '$evidence/$key-flutter-access.json',
    ).writeAsStringSync(jsonEncode(result));
}
