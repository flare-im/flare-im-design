part of 'plugin_view_test.dart';

void _staticMessageEntryTests() {
  for (final (content, animate) in const <(FlareMessageContent, bool)>[
    (FlareTextContent('local'), true),
    (FlareRichTextContent(docJson: '{}', plainText: 'draft'), true),
    (FlareEmojiContent('🙂'), true),
    (FlareStickerContent(url: '', label: 'sticker'), true),
    (FlareImageContent(url: ''), true),
    (
      FlareImageGroupContent(
        images: [
          FlareImageContent(url: ''),
          FlareImageContent(url: ''),
        ],
      ),
      true,
    ),
    (FlareVideoContent(url: ''), true),
    (FlareAudioContent(url: '', durationSec: 3), true),
    (FlareFileContent(name: 'readme', url: ''), true),
    (FlareLocationContent(name: '杭州'), true),
    (FlareCardContent(title: 'Ann'), true),
    (FlareLinkCardContent(title: 'title', url: 'https://example.test'), true),
    (FlareForwardContent(title: 'forward'), false),
    (FlareMiniAppContent(appId: 'app', title: 'mini'), false),
    (FlareGenericContent(contentType: 'custom', label: 'plugin'), false),
    (FlareGenericContent(contentType: 'thread', label: 'fallback'), false),
    (FlareNotificationContent('notice'), false),
    (FlarePlaceholderContent('hidden'), false),
  ]) {
    testWidgets('local body eligibility ${content.type}', (tester) async {
      final old = entryRow('history');
      await showEntry(tester, [old]);
      await tester.pumpAndSettle();
      await showEntry(tester, [
        old,
        entryRow('draft', content: content),
      ], token: Object());
      expect(entryLayers(tester), hasLength(animate ? 1 : 0));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  }
}
