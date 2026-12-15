import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../tokens/flare_strings.dart';
import '../../tokens/flare_tokens.dart';
import '../flare_content_transition.dart';
import '../flare_overlay.dart' show flareReduceMotion;
import 'flare_qr_encoder.dart';

/// The square frame (code or unavailable notice) and the scan hint. Keeps the
/// encoded symbol so rebuilds with the same payload do not encode again.
class FlareQrCodeFrame extends StatefulWidget {
  const FlareQrCodeFrame({
    required this.payload,
    required this.name,
    required this.hint,
    this.loading = false,
  });

  final String? payload;

  /// The payload is on its way. Show a static loading label in reduced motion.
  final bool loading;
  final String name;
  final String? hint;

  @override
  State<FlareQrCodeFrame> createState() => _FlareQrCodeFrameState();
}

class _FlareQrCodeFrameState extends State<FlareQrCodeFrame> {
  QrSymbol? _symbol;

  static QrSymbol? _encode(String? payload) =>
      payload == null || payload.isEmpty ? null : QrEncoder.encodeText(payload);

  @override
  void initState() {
    super.initState();
    _symbol = _encode(widget.payload);
  }

  @override
  void didUpdateWidget(FlareQrCodeFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload != widget.payload) _symbol = _encode(widget.payload);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final symbol = _symbol;
    final spinning =
        symbol == null && widget.loading && !flareReduceMotion(context);
    final notice = symbol != null || spinning
        ? null
        : widget.loading
        ? strings.loading
        : strings.qrCardUnavailable;
    Widget copy(String? text, EdgeInsets padding) => TickerMode(
      enabled: text != null,
      child: FlareContentTransition(
        changeKey: text ?? '',
        motion: FlareContentMotion.peer,
        child: text == null
            ? const SizedBox.shrink()
            : Padding(
                padding: padding,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: FlareSizes.fontSizeSm,
                  ),
                ),
              ),
      ),
    );
    // Scanners expect dark modules on a light ground, so the code keeps the
    // light palette whatever the current theme is. The painted quiet zone is
    // the code's margin, so the frame adds no padding of its own.
    final light = FlareColors.resolve(
      Brightness.light,
      brand: FlareTheme.maybeOf(context)?.brand ?? FlareBrandTheme.violet,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: symbol == null ? colors.bgSecondary : light.bgPrimary,
              borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
              border: Border.all(color: colors.borderPrimary),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                copy(notice, const EdgeInsets.all(FlareSizes.spacing2md)),
                if (spinning)
                  SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: strings.loading,
                    ),
                  ),
                if (symbol != null)
                  Semantics(
                    container: true,
                    image: true,
                    label: '${strings.qrCode}, ${widget.name}',
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _QrCodePainter(
                        symbol: symbol,
                        color: light.textPrimary,
                        devicePixelRatio:
                            MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
                        cornerRadius: FlareSizes.radiusLg,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        copy(
          symbol == null ? null : widget.hint ?? strings.qrCardHint,
          const EdgeInsets.only(top: FlareSizes.spacingMd),
        ),
      ],
    );
  }
}

/// Paints [symbol] centred with its quiet zone: one rectangle per run of dark
/// modules, each module a whole number of device pixels, no anti-aliasing — so
/// module edges stay crisp at any size.
class _QrCodePainter extends CustomPainter {
  _QrCodePainter({
    required this.symbol,
    required this.color,
    required this.devicePixelRatio,
    required this.cornerRadius,
  });

  final QrSymbol symbol;
  final Color color;
  final double devicePixelRatio;

  /// Corner radius of the light panel behind the code.
  final double cornerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final count = symbol.size + 2 * QrEncoder.quietZone;
    // The whole quiet zone stays on the rounded light panel: a square corner
    // clears a corner arc of radius r once it sits r·(1 − 1/√2) inside.
    final inset = cornerRadius * (1 - math.sqrt1_2);
    final side = math.min(size.width, size.height) - 2 * inset;
    final devicePixels = (side * devicePixelRatio / count).floorToDouble();
    final module = devicePixels >= 1
        ? devicePixels / devicePixelRatio
        : side / count;
    final left =
        (size.width - module * count) / 2 + module * QrEncoder.quietZone;
    final top =
        (size.height - module * count) / 2 + module * QrEncoder.quietZone;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var y = 0; y < symbol.size; y++) {
      var x = 0;
      while (x < symbol.size) {
        if (!symbol.isDark(x, y)) {
          x++;
          continue;
        }
        final start = x;
        while (x < symbol.size && symbol.isDark(x, y)) {
          x++;
        }
        canvas.drawRect(
          Rect.fromLTWH(
            left + start * module,
            top + y * module,
            (x - start) * module,
            module,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrCodePainter oldDelegate) =>
      oldDelegate.symbol != symbol ||
      oldDelegate.color != color ||
      oldDelegate.devicePixelRatio != devicePixelRatio ||
      oldDelegate.cornerRadius != cornerRadius;
}
