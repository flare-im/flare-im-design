import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

// A picture's placeholder from its blurhash (https://blurha.sh): decoded once
// per hash at a small fixed size and stretched over the picture's frame — the
// hash only holds low frequencies, so stretching is exact. The four kits run
// the same decoder against `spec/blurhash-vectors.json`.

const _base83 =
    '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz#\$%*+,-.:;=?@[]^_{|}~';

int? _decode83(String text) {
  var value = 0;
  for (final unit in text.codeUnits) {
    final digit = _base83.indexOf(String.fromCharCode(unit));
    if (digit < 0) return null;
    value = value * 83 + digit;
  }
  return value;
}

double _toLinear(int value) {
  final v = value / 255;
  return v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4) * 1.0;
}

int _toSrgb(double value) {
  final v = value.clamp(0.0, 1.0);
  final s = v <= 0.0031308 ? v * 12.92 : 1.055 * math.pow(v, 1 / 2.4) - 0.055;
  return (s * 255 + 0.5).truncate();
}

double _signPow(double value, double exp) =>
    (value < 0 ? -1 : 1) * math.pow(value.abs(), exp) * 1.0;

/// RGB pixels, row by row, of [hash] drawn at [width] × [height]; null when it
/// is not a valid blurhash.
Uint8List? flareDecodeBlurhash(
  String hash,
  int width,
  int height, {
  double punch = 1,
}) {
  if (hash.length < 6) return null;
  final sizeFlag = _decode83(hash[0]);
  final quantised = _decode83(hash[1]);
  if (sizeFlag == null || quantised == null) return null;
  final numY = sizeFlag ~/ 9 + 1;
  final numX = sizeFlag % 9 + 1;
  if (hash.length != 4 + 2 * numX * numY) return null;
  final maximum = (quantised + 1) / 166;
  final colors = <List<double>>[];
  for (var i = 0; i < numX * numY; i++) {
    if (i == 0) {
      final dc = _decode83(hash.substring(2, 6));
      if (dc == null) return null;
      colors.add([
        _toLinear(dc >> 16),
        _toLinear((dc >> 8) & 255),
        _toLinear(dc & 255),
      ]);
    } else {
      final ac = _decode83(hash.substring(4 + i * 2, 6 + i * 2));
      if (ac == null) return null;
      double component(int q) => _signPow((q - 9) / 9, 2) * maximum * punch;
      colors.add([
        component(ac ~/ 361),
        component((ac ~/ 19) % 19),
        component(ac % 19),
      ]);
    }
  }
  final pixels = Uint8List(width * height * 3);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var r = 0.0, g = 0.0, b = 0.0;
      for (var j = 0; j < numY; j++) {
        for (var i = 0; i < numX; i++) {
          final basis =
              math.cos(math.pi * x * i / width) *
              math.cos(math.pi * y * j / height);
          final color = colors[i + j * numX];
          r += color[0] * basis;
          g += color[1] * basis;
          b += color[2] * basis;
        }
      }
      final at = (y * width + x) * 3;
      pixels[at] = _toSrgb(r);
      pixels[at + 1] = _toSrgb(g);
      pixels[at + 2] = _toSrgb(b);
    }
  }
  return pixels;
}

/// The side, in pixels, every kit decodes a placeholder at.
const flareBlurhashDecodeSize = 32;

// A 24-bit top-down BMP: the engine decodes it like any picture, no codec of
// our own beyond the blurhash itself.
Uint8List _bmp(Uint8List rgb, int width, int height) {
  final row = (width * 3 + 3) ~/ 4 * 4;
  final bytes = Uint8List(54 + row * height);
  final view = ByteData.sublistView(bytes);
  bytes[0] = 0x42;
  bytes[1] = 0x4d;
  view.setUint32(2, bytes.length, Endian.little);
  view.setUint32(10, 54, Endian.little);
  view.setUint32(14, 40, Endian.little);
  view.setInt32(18, width, Endian.little);
  view.setInt32(22, -height, Endian.little);
  view.setUint16(26, 1, Endian.little);
  view.setUint16(28, 24, Endian.little);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final from = (y * width + x) * 3;
      final to = 54 + y * row + x * 3;
      bytes[to] = rgb[from + 2];
      bytes[to + 1] = rgb[from + 1];
      bytes[to + 2] = rgb[from];
    }
  }
  return bytes;
}

const _memoLimit = 256;
final _memo = LinkedHashMap<String, MemoryImage?>();

/// How many hashes have been decoded: a test reads it to see the memo work.
@visibleForTesting
int flareBlurhashDecodes = 0;

/// The placeholder picture for [hash], decoded on first use and remembered
/// (the same provider each time, so the image cache keeps its frame too); null
/// for a missing or invalid hash.
ImageProvider? flareBlurhashImage(String? hash) {
  final key = hash?.trim() ?? '';
  if (key.isEmpty) return null;
  if (_memo.containsKey(key)) {
    final known = _memo.remove(key);
    return _memo[key] = known;
  }
  flareBlurhashDecodes += 1;
  final rgb = flareDecodeBlurhash(
    key,
    flareBlurhashDecodeSize,
    flareBlurhashDecodeSize,
  );
  final image = rgb == null
      ? null
      : MemoryImage(
          _bmp(rgb, flareBlurhashDecodeSize, flareBlurhashDecodeSize),
        );
  _memo[key] = image;
  if (_memo.length > _memoLimit) _memo.remove(_memo.keys.first);
  return image;
}

/// [fallback] with [blurhash] stretched over it once decoded: a picture's
/// placeholder.
Widget flareImagePlaceholder(String? blurhash, Widget fallback) {
  final image = flareBlurhashImage(blurhash);
  if (image == null) return fallback;
  return Image(
    image: image,
    fit: BoxFit.fill,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    frameBuilder: (_, child, frame, sync) =>
        frame != null || sync ? child : fallback,
    errorBuilder: (_, _, _) => fallback,
  );
}
