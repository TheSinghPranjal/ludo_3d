import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'home_art.dart';

Paint _vertical(Rect r, List<Color> colors) => Paint()
  ..shader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: colors,
    stops: [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)],
  ).createShader(r);

Path _star(Offset c, double r) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final q = c + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * 0.48);
    i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
  }
  return p..close();
}

/// Gold cup with a star, on a small plinth.
class TrophyPainter extends CustomPainter {
  const TrophyPainter({this.plinth = const Color(0xFFD01820)});
  final Color plinth;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    Rect r(double l, double t, double rr, double b) => Rect.fromLTRB(w * l, h * t, w * rr, h * b);
    const gold = [Color(0xFFFFE680), Color(0xFFFFC21E), Color(0xFFE08A08)];

    // Handles.
    for (final flip in [false, true]) {
      canvas.save();
      if (flip) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      final handle = Path()
        ..moveTo(w * 0.24, h * 0.16)
        ..cubicTo(w * 0.02, h * 0.08, w * 0.0, h * 0.42, w * 0.32, h * 0.5);
      for (final (width, color) in [(0.095, const Color(0xFFC87808)), (0.06, const Color(0xFFFFCB34))]) {
        canvas.drawPath(
          handle,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = w * width
            ..color = color,
        );
      }
      canvas.restore();
    }

    // Stem and plinth.
    final stem = Path()
      ..moveTo(w * 0.42, h * 0.56)
      ..lineTo(w * 0.58, h * 0.56)
      ..quadraticBezierTo(w * 0.53, h * 0.7, w * 0.66, h * 0.8)
      ..lineTo(w * 0.34, h * 0.8)
      ..quadraticBezierTo(w * 0.47, h * 0.7, w * 0.42, h * 0.56)
      ..close();
    canvas.drawPath(stem, _vertical(stem.getBounds(), gold));
    for (final box in [r(0.27, 0.79, 0.73, 0.9), r(0.2, 0.87, 0.8, 1.0)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(w * 0.035)),
        _vertical(box, [Color.lerp(plinth, Colors.white, 0.25)!, plinth, Color.lerp(plinth, Colors.black, 0.35)!]),
      );
    }

    // Cup.
    final cup = Path()
      ..moveTo(w * 0.2, h * 0.05)
      ..lineTo(w * 0.8, h * 0.05)
      ..cubicTo(w * 0.8, h * 0.42, w * 0.68, h * 0.6, w * 0.5, h * 0.6)
      ..cubicTo(w * 0.32, h * 0.6, w * 0.2, h * 0.42, w * 0.2, h * 0.05)
      ..close();
    canvas.drawPath(
      cup,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFE89A10), Color(0xFFFFE27A), Color(0xFFFFC21E), Color(0xFFD97E06)],
          stops: [0, 0.3, 0.62, 1],
        ).createShader(cup.getBounds()),
    );
    final rim = r(0.17, 0.0, 0.83, 0.1);
    canvas.drawOval(rim, _vertical(rim, const [Color(0xFFFFF3B0), Color(0xFFF0A414)]));
    canvas.drawOval(rim.deflate(w * 0.025), Paint()..color = const Color(0xFFB86C06));

    final c = Offset(w * 0.5, h * 0.32);
    canvas.drawPath(_star(c.translate(0, h * 0.012), w * 0.13), Paint()..color = const Color(0xFFB86C06));
    canvas.drawPath(_star(c, w * 0.13), Paint()..color = const Color(0xFFFFF0A8));
  }

  @override
  bool shouldRepaint(covariant TrophyPainter old) => old.plinth != plinth;
}

class GamepadPainter extends CustomPainter {
  const GamepadPainter({this.color = const Color(0xFF1560D8), this.buttons = const Color(0xFFFFD63C)});
  final Color color;
  final Color buttons;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final body = Path()
      ..moveTo(w * 0.25, h * 0.08)
      ..quadraticBezierTo(w * 0.5, h * 0.2, w * 0.75, h * 0.08)
      ..cubicTo(w * 0.93, h * 0.06, w * 0.99, h * 0.55, w * 0.98, h * 0.82)
      ..cubicTo(w * 0.96, h * 1.04, w * 0.82, h * 1.0, w * 0.72, h * 0.72)
      ..lineTo(w * 0.28, h * 0.72)
      ..cubicTo(w * 0.18, h * 1.0, w * 0.04, h * 1.04, w * 0.02, h * 0.82)
      ..cubicTo(w * 0.01, h * 0.55, w * 0.07, h * 0.06, w * 0.25, h * 0.08)
      ..close();
    canvas.drawPath(body.shift(Offset(0, h * 0.05)), Paint()..color = Color.lerp(color, Colors.black, 0.4)!);
    canvas.drawPath(body, _vertical(Offset.zero & s, [Color.lerp(color, Colors.white, 0.28)!, color]));
    final p = Paint()..color = buttons;
    final c = Offset(w * 0.28, h * 0.42);
    for (final (bw, bh) in [(0.2, 0.09), (0.066, 0.28)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w * bw, height: h * bh), Radius.circular(w * 0.02)),
        p,
      );
    }
    for (final (dx, dy) in const [(-0.075, 0.0), (0.075, 0.0), (0.0, -0.11), (0.0, 0.11)]) {
      canvas.drawCircle(Offset(w * (0.72 + dx), h * (0.42 + dy)), w * 0.038, p);
    }
  }

  @override
  bool shouldRepaint(covariant GamepadPainter old) => old.color != color || old.buttons != buttons;
}

/// Bullseye with an arrow in the middle.
class TargetPainter extends CustomPainter {
  const TargetPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final c = Offset(w * 0.46, s.height * 0.55);
    canvas.drawCircle(c.translate(0, w * 0.03), w * 0.44, Paint()..color = const Color(0xFF9C0F1C));
    for (final (r, color) in const [
      (0.44, Color(0xFFE8202E)),
      (0.345, Colors.white),
      (0.25, Color(0xFFE8202E)),
      (0.16, Colors.white),
      (0.08, Color(0xFFE8202E)),
    ]) {
      canvas.drawCircle(c, w * r, Paint()..color = color);
    }
    final tip = Offset(w * 0.86, s.height * 0.16);
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = const Color(0xFFC07A0A)
        ..strokeWidth = w * 0.05
        ..strokeCap = StrokeCap.round,
    );
    final d = (tip - c) / (tip - c).distance;
    final n = Offset(-d.dy, d.dx);
    for (final side in [-1.0, 1.0]) {
      final o = tip - d * (w * 0.15);
      final feather = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo((o + n * side * w * 0.1 + d * w * 0.08).dx, (o + n * side * w * 0.1 + d * w * 0.08).dy)
        ..lineTo((o + n * side * w * 0.1 + d * w * 0.24).dx, (o + n * side * w * 0.1 + d * w * 0.24).dy)
        ..lineTo((o + d * w * 0.17).dx, (o + d * w * 0.17).dy)
        ..close();
      canvas.drawPath(feather, Paint()..color = side < 0 ? const Color(0xFFFFC928) : const Color(0xFFF0A010));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Two red dice, one tucked behind the other.
class RedDicePainter extends CustomPainter {
  const RedDicePainter();

  @override
  void paint(Canvas canvas, Size s) {
    const die = DiePainter(pip: Colors.white, body: Color(0xFFE8202E));
    for (final (x, y) in const [(0.36, 0.0), (0.0, 0.34)]) {
      canvas.save();
      canvas.translate(s.width * x, s.height * y);
      die.paint(canvas, s * 0.66);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// White die face showing six.
class SixFacePainter extends CustomPainter {
  const SixFacePainter();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final r = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(w * 0.18));
    canvas.drawRRect(r.shift(Offset(0, w * 0.06)), Paint()..color = const Color(0xFFCDBFA8));
    canvas.drawRRect(r, _vertical(Offset.zero & s, const [Colors.white, Color(0xFFF3EEE6)]));
    for (final x in [0.3, 0.7]) {
      for (final y in [0.22, 0.5, 0.78]) {
        canvas.drawCircle(Offset(w * x, s.height * y), w * 0.095, Paint()..color = const Color(0xFFE01822));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Little yellow house with a red roof and two bushes.
class HousePainter extends CustomPainter {
  const HousePainter();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    for (final x in [0.13, 0.87]) {
      final bush = Rect.fromCenter(center: Offset(w * x, h * 0.84), width: w * 0.28, height: h * 0.3);
      canvas.drawOval(bush, _vertical(bush, const [Color(0xFF6CCB3A), Color(0xFF1F8A2C)]));
    }
    final walls = Rect.fromLTRB(w * 0.2, h * 0.4, w * 0.8, h * 0.98);
    canvas.drawRRect(
      RRect.fromRectAndRadius(walls, Radius.circular(w * 0.03)),
      _vertical(walls, const [Color(0xFFFFE27A), Color(0xFFF8B81C)]),
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(w * 0.4, h * 0.6, w * 0.6, h * 0.98),
        topLeft: Radius.circular(w * 0.05),
        topRight: Radius.circular(w * 0.05),
      ),
      Paint()..color = const Color(0xFF1C62CC),
    );
    canvas.drawCircle(Offset(w * 0.555, h * 0.8), w * 0.018, Paint()..color = const Color(0xFFFFE27A));
    final roof = Path()
      ..moveTo(w * 0.13, h * 0.47)
      ..lineTo(w * 0.5, h * 0.1)
      ..lineTo(w * 0.87, h * 0.47);
    for (final (dy, color) in const [(0.025, Color(0xFF9C0F1C)), (0.0, Color(0xFFE8202E))]) {
      canvas.drawPath(
        roof.shift(Offset(0, h * dy)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.12
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

void _leaf(Canvas canvas, Offset base, double angle, double length) {
  final l = length, w = length * 0.27;
  canvas.save();
  canvas.translate(base.dx, base.dy);
  canvas.rotate(angle);
  final leaf = Path()
    ..moveTo(0, 0)
    ..cubicTo(l * 0.25, -w * 1.3, l * 0.7, -w, l, 0)
    ..cubicTo(l * 0.7, w, l * 0.25, w * 1.3, 0, 0);
  canvas.drawPath(leaf, _vertical(leaf.getBounds(), const [Color(0xFF9FDC34), Color(0xFF4BAA1C), Color(0xFF2B7E16)]));
  canvas.drawLine(
    Offset.zero,
    Offset(l * 0.88, 0),
    Paint()
      ..color = const Color(0xB3D6F58A)
      ..strokeWidth = w * 0.09,
  );
  canvas.restore();
}

/// Empty ranking list on a clipboard, for a leaderboard without records.
/// Designed for a 432 x 270 box.
class RankingBoardPainter extends CustomPainter {
  const RankingBoardPainter();

  void _crown(Canvas canvas, Rect r, List<Color> colors, Color gem) {
    final w = r.width, h = r.height;
    final p = Path()
      ..moveTo(r.left + w * 0.12, r.bottom)
      ..lineTo(r.left, r.top + h * 0.28)
      ..lineTo(r.left + w * 0.28, r.top + h * 0.48)
      ..lineTo(r.left + w * 0.5, r.top)
      ..lineTo(r.left + w * 0.72, r.top + h * 0.48)
      ..lineTo(r.right, r.top + h * 0.28)
      ..lineTo(r.right - w * 0.12, r.bottom)
      ..close();
    final join = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w * 0.12;
    canvas.drawPath(p.shift(Offset(0, h * 0.09)), join..color = Color.lerp(colors.last, Colors.black, 0.25)!);
    canvas.drawPath(p, join..color = colors.last);
    canvas.drawPath(p, _vertical(r, colors));
    final c = Offset(r.center.dx, r.top + h * 0.66);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - h * 0.2)
        ..lineTo(c.dx + w * 0.1, c.dy)
        ..lineTo(c.dx, c.dy + h * 0.2)
        ..lineTo(c.dx - w * 0.1, c.dy)
        ..close(),
      Paint()..color = gem,
    );
  }

  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.width / 432, s.height / 270);
    for (final flip in [false, true]) {
      canvas.save();
      if (flip) {
        canvas.translate(432, 0);
        canvas.scale(-1, 1);
      }
      _leaf(canvas, const Offset(128, 262), -1.95, 140);
      _leaf(canvas, const Offset(128, 264), -2.4, 145);
      _leaf(canvas, const Offset(130, 264), -2.85, 135);
      final ray = Paint()
        ..color = const Color(0xFFFFC21E)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(67, 17), const Offset(87, 40), ray);
      canvas.drawLine(const Offset(43, 53), const Offset(74, 64), ray);
      canvas.drawLine(const Offset(50, 98), const Offset(75, 92), ray);
      canvas.restore();
    }
    RRect rr(double l, double t, double r, double b, double c) =>
        RRect.fromRectAndRadius(Rect.fromLTRB(l, t, r, b), Radius.circular(c));
    canvas.drawRRect(rr(106, 36, 326, 270, 30), Paint()..color = const Color(0xFF26209A));
    canvas.drawRRect(rr(102, 34, 322, 264, 30), Paint()..color = const Color(0xFF4A43DC));
    canvas.drawRRect(rr(116, 50, 306, 250, 20), Paint()..color = const Color(0xFFD9CDB8));
    canvas.drawRRect(rr(116, 50, 306, 246, 20), Paint()..color = const Color(0xFFFFFBF2));
    const gold = [Color(0xFFFFE680), Color(0xFFFFBE1A), Color(0xFFE89408)];
    for (final (i, colors, gem, bar) in const [
      (0, gold, Color(0xFFB86408), Color(0xFFFFC21E)),
      (1, [Color(0xFFD5DEEA), Color(0xFFA9B6C8), Color(0xFF8493A8)], Color(0xFF66748A), Color(0xFFA9D4F2)),
      (2, [Color(0xFFF08A3C), Color(0xFFD2600F), Color(0xFFA84608)], Color(0xFF7C3004), Color(0xFFF39A50)),
    ]) {
      final y = 82.0 + i * 55;
      _crown(canvas, Rect.fromLTWH(135, y, 42, 32), colors, gem);
      canvas.drawRRect(rr(189, y + 5, 283, y + 32, 9), Paint()..color = bar);
    }
    _crown(canvas, const Rect.fromLTWH(174, 6, 80, 52), gold, const Color(0xFFB86408));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Leafy bush with two flowers for a bottom screen corner.
class CornerBushPainter extends CustomPainter {
  const CornerBushPainter({this.flip = false});
  final bool flip;

  @override
  void paint(Canvas canvas, Size s) {
    if (flip) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.scale(s.width / 180, s.height / 170);
    canvas.clipRect(const Rect.fromLTWH(0, -20, 200, 190));
    for (final (x, y, r) in const [
      (12.0, 42.0, 38.0),
      (56.0, 62.0, 36.0),
      (92.0, 96.0, 34.0),
      (20.0, 92.0, 50.0),
      (62.0, 118.0, 48.0),
    ]) {
      final o = Rect.fromCircle(center: Offset(x, y), radius: r);
      canvas.drawOval(
        o,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.1, -0.7),
            radius: 1.1,
            colors: [Color(0xFF9BE03A), Color(0xFF45AE1E), Color(0xFF1F7E18)],
            stops: [0, 0.5, 1],
          ).createShader(o),
      );
    }
    for (final (a, l) in const [(-2.5, 34.0), (-1.9, 42.0), (-1.3, 42.0), (-0.7, 36.0)]) {
      _leaf(canvas, const Offset(148, 168), a, l);
    }
    for (final (x, y, r, petal) in const [
      (40.0, 106.0, 36.0, Color(0xFFFF9AD2)),
      (106.0, 134.0, 21.0, Color(0xFFFF8272)),
    ]) {
      for (var i = 0; i < 5; i++) {
        final a = -math.pi / 2 + i * 2 * math.pi / 5;
        final c = Offset(x + math.cos(a) * r * 0.56, y + math.sin(a) * r * 0.56);
        final o = Rect.fromCircle(center: c, radius: r * 0.45);
        canvas.drawOval(o.shift(Offset(0, r * 0.05)), Paint()..color = Color.lerp(petal, Colors.black, 0.25)!);
        canvas.drawOval(o, _vertical(o, [Color.lerp(petal, Colors.white, 0.65)!, petal]));
      }
      canvas.drawCircle(Offset(x, y), r * 0.27, Paint()..color = const Color(0xFFFFB81C));
    }
  }

  @override
  bool shouldRepaint(covariant CornerBushPainter old) => old.flip != flip;
}
