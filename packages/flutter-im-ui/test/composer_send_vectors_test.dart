import 'dart:convert';
import 'dart:io';

import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

const _error = 'Could not build message';

Widget _host(String id, bool rich, List<String> sent) {
  var editing = id == 'edit';
  var replying = id == 'reply';
  String? hint;
  return MaterialApp(
    home: FlarePlatformScope(
      adapter: const FlareUnsupportedPlatformAdapter(
        capabilities: FlarePlatformCapabilities(
          pointer: FlarePointerKind.coarse,
        ),
      ),
      child: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: StatefulBuilder(
            builder: (_, update) => FlareComposer(
              editing: editing,
              editPreview: 'original',
              statusHint: hint,
              replyTo: replying
                  ? const FlareReplyTarget(senderName: 'Ann', summary: 'quoted')
                  : null,
              onCancelReply: () => update(() => replying = false),
              mentionCandidates: const [
                FlareMentionCandidate(id: '1', name: 'Ann'),
              ],
              rich: rich,
              onSendRich: sent.add,
              onSend: (text) async {
                sent.add(text);
                if (id == 'rejected') {
                  update(() => hint = _error);
                  return false;
                }
                if (editing) update(() => editing = false);
                return true;
              },
            ),
          ),
        ),
      ),
    ),
  );
}

final _field = find.byType(ExtendedTextField);
final _surfaces = {
  'emoji': find.byType(FlareEmojiStickerPicker),
  'mention': find.byType(FlareMentionPicker),
  'format': find.byKey(const ValueKey('composer-format-heading-1')),
  'reply': find.text('quoted'),
  'editing': find.byKey(const ValueKey('composer-edit-strip')),
};

Future<void> _prepare(WidgetTester tester, String id, String text) async {
  if (id == 'expanded') {
    await tester.tap(find.byKey(const ValueKey('composer-resize-action')));
    await tester.pumpAndSettle();
  }
  await tester.tap(_field);
  await tester.pump();
  tester.testTextInput.enterText(text);
  await tester.pumpAndSettle();
  if (id == 'emoji' || id == 'mention') {
    await tester.tap(strokeGlyph(id));
    await tester.pumpAndSettle();
  } else if (id == 'format') {
    await tester.tap(find.byKey(const ValueKey('composer-format-heading')));
    await tester.pumpAndSettle();
  }
  final surface = _surfaces[id == 'edit' ? 'editing' : id];
  if (surface != null) expect(surface, findsOneWidget);
}

void _testSend(Map<String, dynamic> row, {required bool rich}) {
  final id = row['id'] as String;
  final text = row['text'] as String;
  final expected = row['expected'] as Map<String, dynamic>;
  testWidgets('phone send: $id (rich: $rich)', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    final sent = <String>[];
    await tester.pumpWidget(_host(id, rich, sent));
    final field = tester.widget<ExtendedTextField>(_field);
    final height = tester.getSize(_field).height;
    await _prepare(tester, id, text);
    if (expected.containsKey('expanded')) {
      expect(tester.getSize(_field).height, greaterThan(height));
    }

    void checkKeyboard() {
      if (!expected.containsKey('keyboard')) return;
      expect(field.focusNode!.hasFocus, expected['keyboard']);
      expect(tester.testTextInput.isVisible, expected['keyboard']);
    }

    checkKeyboard();
    tester.testTextInput.log.clear();
    await tester.tap(find.byType(FlareComposerSendButton));
    await tester.pumpAndSettle();
    expect(sent, [text]);
    expect(field.controller!.text, expected['text']);
    checkKeyboard();
    if (expected['keyboard'] == true) {
      expect(
        tester.testTextInput.log.map((call) => call.method),
        isNot(contains('TextInput.hide')),
      );
    }
    if (expected.containsKey('expanded')) {
      expect(
        tester.getSize(_field).height,
        expected['expanded'] == true ? greaterThan(height) : equals(height),
      );
    }
    for (final entry in _surfaces.entries) {
      if (expected.containsKey(entry.key)) {
        expect(entry.value.evaluate().isNotEmpty, expected[entry.key]);
      }
    }
    if (id == 'rejected') expect(find.text(_error), findsOneWidget);
  });
}

void main() {
  final table =
      jsonDecode(
            File('../../spec/composer-send-vectors.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  final cases = (table['cases'] as List).cast<Map<String, dynamic>>();
  test('phone send scenarios', () => expect(cases, hasLength(8)));
  for (final row in cases) {
    _testSend(row, rich: row['id'] == 'format');
    if (row['id'] == 'emoji' || row['id'] == 'reply') {
      _testSend(row, rich: true);
    }
  }
}
