import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// The engine decodes every frame into the buffer type frame 0 implies; a later frame it
// cannot draw there fails the stream and the message view falls back. Decode them all.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final catalog = FlareEmojiStickerCatalog.instance;
  setUpAll(catalog.ensureLoaded);

  test('every frame of every bundled emoji and sticker decodes', () async {
    final assets = <String, String>{
      for (final key in catalog.bundledEmojiKeys)
        'emoji/$key': FlareEmojiStickerCatalog.emojiAssetPath(key),
      for (final pack in catalog.stickerPacks)
        for (final id in pack.stickerIds)
          '${pack.id}/$id': FlareEmojiStickerCatalog.stickerAssetPath(
            stickerId: id,
            packageId: pack.id,
          ),
    };
    final failures = <String>[];
    for (final MapEntry(key: name, value: path) in assets.entries) {
      try {
        await _decodeEveryFrame(FlareEmojiStickerCatalog.bundleKey(path));
      } catch (error) {
        failures.add('$name: $error');
      }
    }
    expect(assets.keys.where((name) => !name.startsWith('emoji/')), isNotEmpty);
    expect(
      failures,
      isEmpty,
      reason: '${failures.length} of ${assets.length} assets fail',
    );
  });
}

// The same load and decoder AssetImage uses.
Future<void> _decodeEveryFrame(String key) async {
  final buffer = await rootBundle.loadBuffer(key);
  final codec = await PaintingBinding.instance.instantiateImageCodecWithSize(
    buffer,
  );
  try {
    for (var i = 0; i < codec.frameCount; i++) {
      (await codec.getNextFrame()).image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
