import 'package:flutter/material.dart';
import '../models/red_packet.dart';
import '../tokens/flare_tokens.dart';
import '../tokens/flare_strings.dart';
import 'flare_icon.dart';
import 'flare_message_card_shell.dart';
import 'red_packet_tint.dart';

/// Red-packet (lucky-money) message card — a tappable envelope with a gold
/// wax seal, the greeting, one status line and a brand line.
/// Spec: Message/RedPacketCard (`FlareRedPacketCard`); red packet v5
/// (flare-im-plugins-commercial/plugins/redpacket/docs/design.md).
///
/// The card never shows an amount, not even the viewer's own. The brand line
/// carries the [kind] badge (拼手气, 专属; a normal packet has none) and, on an
/// exclusive packet, "给 [recipientName]". [state] comes from the plugin's
/// public layer and the viewer's personal layer ([flareRedPacketCardState]):
/// [FlareRedPacketCardState.unopened] and [FlareRedPacketCardState.viewable]
/// are the saturated envelope; claimed, finished, expired and refunded are the
/// same envelope, quieter — every colour mixed with `redPacketFadedMixTarget`
/// (white in light mode, a deep red in dark mode) by the shared ratio
/// (`FlareSizes.componentRedPacketFadedMix`), the words in `redPacketFadedInk`
/// because white on the light face is under 3:1. Busy and disabled cards keep
/// the unopened face; only the status line changes. Every state but busy and
/// disabled stays tappable: the host routes the tap by the personal layer's
/// tapAction (the open sheet, the details, or the not-eligible notice).
/// Status precedence (`spec/red-packet-vectors.json` → card): busy,
/// [statusLabel], then the state's copy ([flareRedPacketCardStatus]).
///
/// The card is the message's card surface: the timeline draws no bubble
/// around it, and a quoted reply ([FlareCardQuote]) sits inside the envelope.
class FlareRedPacketCard extends StatelessWidget {
  const FlareRedPacketCard({
    super.key,
    required this.blessing,
    this.brandName,
    this.kind = FlareRedPacketKind.normal,
    this.recipientName,
    this.state = FlareRedPacketCardState.unopened,
    this.disabled = false,
    this.busy = false,
    this.statusLabel,
    this.onOpen,
  });

  /// The greeting.
  final String blessing;

  /// Immutable packet brand snapshot; historical packets use the localized brand.
  final String? brandName;
  final FlareRedPacketKind kind;

  /// Exclusive packets: the designated member's name (from the IM directory).
  final String? recipientName;
  final FlareRedPacketCardState state;
  final bool disabled;
  final bool busy;
  final String? statusLabel;
  final VoidCallback? onOpen;

  /// Key of the small envelope glyph, for tests.
  static const Key glyphKey = Key('flare-red-packet-card-glyph');

  /// The status line this card shows for [strings].
  String statusFor(FlareStrings strings) => flareRedPacketCardStatus(
    strings,
    state: state,
    busy: busy,
    disabled: disabled,
    statusLabel: statusLabel,
  );

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final status = statusFor(strings);
    final brand = brandName?.trim();
    // Packets store the configured brand; the stock Chinese default is the
    // kit's own name, so it follows the reader's language like an empty one.
    final brandLabel =
        brand == null ||
            brand.isEmpty ||
            brand == const FlareStrings().packetBrand
        ? strings.packetBrand
        : brand;
    final dimmed = flareRedPacketCardDimmed(state);
    final badge = flareRedPacketCardBadge(
      strings,
      kind: kind,
      recipientName: recipientName,
    );
    final canOpen = !disabled && !busy && onOpen != null;
    final palette = _Palette(colors, faded: dimmed);
    final quote = FlareCardQuote.maybeOf(context);
    final kindLine = [?badge.badge, ?badge.recipient].join(' · ');
    final interactiveCard = Semantics(
      button: true,
      enabled: canOpen,
      label: blessing,
      value: status,
      hint: kindLine.isEmpty ? null : kindLine,
      liveRegion: busy,
      onTap: canOpen ? onOpen : null,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: canOpen ? onOpen : null,
            borderRadius: BorderRadius.circular(FlareSizes.radiusXl),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                FlareSizes.spacingLg,
                quote == null ? FlareSizes.spacingLg : FlareSizes.spacingSm,
                FlareSizes.spacingLg,
                FlareSizes.spacingSm,
              ),
              child: _contents(
                palette,
                status,
                brandLabel,
                badge,
                canOpen ? strings.packetCardDetails : null,
              ),
            ),
          ),
        ),
      ),
    );
    // Loosen a stretching parent's minimum width before applying the envelope
    // token, so the painted face and its tap target stay the same size.
    return Align(
      alignment: AlignmentDirectional.topStart,
      widthFactor: 1,
      heightFactor: 1,
      child: Container(
        width: FlareSizes.componentRedPacketCardWidth,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [palette.start, palette.middle, palette.end],
            stops: const [0, 0.52, 1],
          ),
          borderRadius: BorderRadius.circular(FlareSizes.radiusXl),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (quote != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  FlareSizes.spacing2md,
                  FlareSizes.spacing2md,
                  FlareSizes.spacing2md,
                  0,
                ),
                child: quote,
              ),
            interactiveCard,
          ],
        ),
      ),
    );
  }

  Widget _contents(
    _Palette palette,
    String status,
    String brandLabel,
    ({String? badge, String? recipient}) badge,
    String? details,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _glyph(palette),
          const SizedBox(width: FlareSizes.spacingMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  blessing,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: FlareSizes.fontSizeLg,
                    fontWeight: FontWeight.w600,
                    height: FlareSizes.lineHeightSnug,
                  ),
                ),
                const SizedBox(height: FlareSizes.spacingXs),
                Text(
                  status,
                  softWrap: true,
                  style: TextStyle(
                    color: palette.status,
                    fontSize: FlareSizes.fontSizeSm,
                    height: FlareSizes.lineHeightSnug,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: FlareSizes.spacingMd),
      Container(height: 1, color: palette.rule),
      const SizedBox(height: FlareSizes.spacingSm),
      Row(
        spacing: FlareSizes.spacingXs,
        children: [
          Expanded(
            child: Wrap(
              spacing: FlareSizes.spacingSm,
              children: [
                for (final value in [
                  ?badge.badge,
                  ?badge.recipient,
                  brandLabel,
                ])
                  Text(
                    value,
                    style: _brandStyle(palette),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (details != null)
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(child: Text(details, style: _brandStyle(palette))),
                  FlareIcon(
                    'chevron-right',
                    color: palette.soft,
                    size: FlareSizes.iconSizeSm,
                  ),
                ],
              ),
            ),
        ],
      ),
    ],
  );

  TextStyle _brandStyle(_Palette palette) => TextStyle(
    color: palette.soft,
    fontSize: FlareSizes.fontSizeSm,
    fontWeight: FontWeight.w500,
    height: FlareSizes.lineHeightSnug,
  );

  Widget _glyph(_Palette palette) => ExcludeSemantics(
    child: CustomPaint(
      key: glyphKey,
      size: const Size(
        _GlyphPainter.width,
        _GlyphPainter.width * _GlyphPainter.aspect,
      ),
      painter: _GlyphPainter(
        body: palette.end,
        flap: palette.envelopeFlap,
        seal: palette.gold,
        edge: palette.goldDeep,
      ),
    ),
  );
}

/// The colours one card paints: the token colours while unopened (and while
/// busy or disabled), each mixed toward the fade target once the packet is
/// spent.
class _Palette {
  _Palette(FlareColors colors, {required bool faded})
    : start = faded
          ? _tone(colors.redPacketStart, colors, true)
          : colors.redPacketEnd,
      envelopeFlap = _tone(colors.redPacketStart, colors, faded),
      middle = faded
          ? _tone(colors.redPacketMiddle, colors, true)
          : colors.redPacketEnd,
      end = _tone(colors.redPacketEnd, colors, faded),
      gold = _tone(colors.redPacketGold, colors, faded),
      goldDeep = _tone(colors.redPacketGoldDeep, colors, faded),
      text = faded ? colors.redPacketFadedInk : colors.redPacketOnSurface,
      status = faded ? colors.redPacketFadedInk : colors.redPacketOnSurface,
      soft = faded
          ? colors.redPacketFadedInk.withValues(alpha: 0.72)
          : colors.redPacketOnSurface,
      rule = faded
          ? colors.redPacketFadedInk.withValues(alpha: 0.18)
          : colors.redPacketOnSurface.withValues(alpha: 0.28);

  final Color start;
  final Color middle;
  final Color end;
  final Color gold;
  final Color goldDeep;
  final Color text;
  final Color status;
  final Color soft;
  final Color rule;
  final Color envelopeFlap;

  static Color _tone(Color color, FlareColors colors, bool faded) =>
      faded ? flareRedPacketFaded(color, colors) : color;
}

/// The envelope and seal use the same proportions as Vue's RedPacketGlyph.
class _GlyphPainter extends CustomPainter {
  _GlyphPainter({
    required this.body,
    required this.flap,
    required this.seal,
    required this.edge,
  });

  static const double width = 40;
  static const double aspect = 1.15;
  final Color body;
  final Color flap;
  final Color seal;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 44, size.height / 50);
    final envelope = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2, 2, 40, 46),
      const Radius.circular(8),
    );
    canvas.drawRRect(envelope, Paint()..color = body);
    final crease = Path()
      ..moveTo(3, 13)
      ..quadraticBezierTo(22, 32, 41, 13);
    canvas.save();
    canvas.clipRRect(envelope);
    final lid = Path()
      ..moveTo(2, 2)
      ..lineTo(42, 2)
      ..lineTo(42, 13)
      ..quadraticBezierTo(22, 33, 2, 13)
      ..close();
    canvas.drawPath(lid, Paint()..color = flap);
    canvas.drawPath(
      crease,
      Paint()
        ..color = edge
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke,
    );
    canvas.restore();
    canvas.drawRRect(
      envelope.deflate(.5),
      Paint()
        ..color = edge.withValues(alpha: .62)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(const Offset(22, 22), 6.7, Paint()..color = seal);
    final mark = Path()
      ..moveTo(19, 25)
      ..lineTo(20.6, 19)
      ..lineTo(25.6, 19)
      ..moveTo(20, 22)
      ..lineTo(24, 22);
    canvas.drawPath(
      mark,
      Paint()
        ..color = body
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.body != body ||
      old.flap != flap ||
      old.seal != seal ||
      old.edge != edge;
}
