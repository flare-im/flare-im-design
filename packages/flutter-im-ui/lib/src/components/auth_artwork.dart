part of 'flare_auth_shell.dart';

/// Linked chats in the shared 320 × 200 coordinate system. The rings extend
/// past that box and are clipped only at the edge of the brand panel.
class _LinkedChatsPainter extends CustomPainter {
  const _LinkedChatsPainter(this.colors);
  final FlareColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 200);
    _orbits(canvas);
    _incoming(canvas);
    _reply(canvas);
    _sparkles(canvas);
    canvas.restore();
  }

  void _orbits(Canvas canvas) {
    canvas.save();
    const factor = 320 * 2.07 / 700;
    canvas.translate(160, 116 + 380 * factor * .04);
    canvas.scale(factor);
    Paint orbitPaint(Color color) {
      final edge = color.withValues(alpha: 0);
      return Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [edge, color, color, edge],
          stops: const [.02, .30, .78, 1],
          transform: const GradientRotation(math.pi / 10),
        ).createShader(const Rect.fromLTRB(-350, -190, 350, 190));
    }

    final stroke = orbitPaint(colors.authOrbit)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.rotate(-math.pi / 10);
    for (final (rx, ry) in const [
      (258.0, 113.0),
      (318.0, 142.0),
      (384.0, 172.0),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 2 * rx, height: 2 * ry),
        stroke,
      );
    }
    canvas.drawCircle(
      const Offset(205, -68.6),
      5,
      orbitPaint(colors.primaryText.withValues(alpha: .60)),
    );
    canvas.drawCircle(
      const Offset(-212, 106),
      4,
      orbitPaint(colors.primaryText.withValues(alpha: .55)),
    );
    canvas.restore();
  }

  void _incoming(Canvas canvas) {
    canvas.save();
    canvas.translate(117, 84);
    canvas.rotate(-7 * math.pi / 180);
    canvas.translate(-117, -84);
    final bubble = Path()
      ..moveTo(55, 13)
      ..lineTo(183, 13)
      ..quadraticBezierTo(215, 13, 215, 45)
      ..lineTo(215, 91)
      ..quadraticBezierTo(215, 123, 183, 123)
      ..lineTo(87, 123)
      ..lineTo(57, 143)
      ..quadraticBezierTo(51, 147, 51, 140)
      ..lineTo(51, 123)
      ..quadraticBezierTo(22, 122, 22, 91)
      ..lineTo(22, 45)
      ..quadraticBezierTo(22, 13, 55, 13)
      ..close();
    canvas.drawPath(bubble, Paint()..color = colors.bgPrimary);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = colors.authOrbit
      ..strokeWidth = 1.5;
    canvas.drawPath(bubble, stroke);
    stroke
      ..color = colors.primaryText.withValues(alpha: .26)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 9;
    canvas.drawLine(const Offset(54, 50), const Offset(166, 50), stroke);
    canvas.drawLine(const Offset(54, 73), const Offset(126, 73), stroke);
    canvas.restore();
  }

  void _reply(Canvas canvas) {
    canvas.save();
    canvas.translate(211, 132);
    canvas.rotate(math.pi / 30);
    canvas.translate(-211, -132);
    final bubble = Path()
      ..moveTo(151, 75)
      ..lineTo(260, 75)
      ..quadraticBezierTo(291, 75, 291, 106)
      ..lineTo(291, 139)
      ..quadraticBezierTo(291, 170, 264, 170)
      ..lineTo(264, 188)
      ..quadraticBezierTo(264, 195, 257, 191)
      ..lineTo(224, 170)
      ..lineTo(151, 170)
      ..quadraticBezierTo(120, 170, 120, 139)
      ..lineTo(120, 106)
      ..quadraticBezierTo(120, 75, 151, 75)
      ..close();
    canvas.drawPath(bubble, Paint()..color = colors.primary);
    final dot = Paint()..color = Colors.white;
    for (final x in const [174.0, 205.0, 236.0]) {
      canvas.drawCircle(Offset(x, 122), 7, dot);
    }
    canvas.restore();
  }

  void _sparkles(Canvas canvas) {
    final main = Path()
      ..moveTo(253, 3)
      ..quadraticBezierTo(255, 24, 275, 26)
      ..quadraticBezierTo(255, 28, 253, 49)
      ..quadraticBezierTo(251, 28, 231, 26)
      ..quadraticBezierTo(251, 24, 253, 3)
      ..close();
    final small = Path()
      ..moveTo(281, 33)
      ..quadraticBezierTo(282, 43, 291, 44)
      ..quadraticBezierTo(282, 45, 281, 55)
      ..quadraticBezierTo(280, 45, 271, 44)
      ..quadraticBezierTo(280, 43, 281, 33)
      ..close();
    canvas.drawPath(main, Paint()..color = colors.primaryText);
    canvas.drawPath(
      small,
      Paint()..color = colors.primaryText.withValues(alpha: .48),
    );
  }

  @override
  bool shouldRepaint(_LinkedChatsPainter oldDelegate) =>
      colors != oldDelegate.colors;
}
