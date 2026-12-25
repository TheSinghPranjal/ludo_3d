import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Hand-painted illustrations for the home screen. Everything is drawn with
/// Canvas so the screen needs no bitmap assets and stays crisp at any size.

// ---------------------------------------------------------------------------
// Backdrop: sky, clouds, castle on a cliff, trees and a meadow.
// ---------------------------------------------------------------------------

class GardenBackdropPainter extends CustomPainter {
  const GardenBackdropPainter({required this.horizon});

  /// Fraction of the height where the meadow begins (behind the stage).
  final double horizon;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final hy = h * horizon;

    // Sky.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3FA4F0), Color(0xFF7CC6F7), Color(0xFFC9ECFB)],
          stops: [0, 0.22, 0.42],
        ).createShader(Offset.zero & size),
    );

    // Soft clouds.
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.85);
    void puff(double x, double y, double s) {
      for (final c in [Offset(0, 0), Offset(s * 0.9, -s * 0.35), Offset(s * 1.8, 0), Offset(s * 0.9, s * 0.15)]) {
        canvas.drawCircle(Offset(x + c.dx, y + c.dy), s * 0.6, cloud);
      }
    }

    puff(w * 0.2, h * 0.17, w * 0.06);
    puff(w * 0.55, h * 0.13, w * 0.04);

    // Distant blue mountains.
    final far = Path()..moveTo(0, hy - h * 0.02);
    far.cubicTo(w * 0.2, hy - h * 0.09, w * 0.35, hy - h * 0.05, w * 0.5, hy - h * 0.07);
    far.cubicTo(w * 0.65, hy - h * 0.1, w * 0.8, hy - h * 0.05, w, hy - h * 0.08);
    far
      ..lineTo(w, hy + 10)
      ..lineTo(0, hy + 10)
      ..close();
    canvas.drawPath(far, Paint()..color = const Color(0xFF9CC8D8));

    // Cliff with a castle on the right.
    _cliffAndCastle(canvas, Offset(w * 0.86, hy - h * 0.05), w);

    // Far trees line.
    final treeLine = Paint()..color = const Color(0xFF5FA640);
    for (var i = 0; i < 14; i++) {
      final x = w * (i / 13);
      canvas.drawCircle(Offset(x, hy - h * 0.012 + (i.isEven ? 0 : 4)), w * 0.06, treeLine);
    }

    // Meadow.
    final meadow = Rect.fromLTWH(0, hy - h * 0.01, w, h - hy + h * 0.01);
    final meadowPath = Path()
      ..moveTo(0, hy + h * 0.01)
      ..quadraticBezierTo(w * 0.5, hy - h * 0.025, w, hy + h * 0.01)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      meadowPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9BD45A), Color(0xFF6DB83F), Color(0xFF3E8E3A), Color(0xFF2D6E33)],
          stops: [0, 0.25, 0.6, 1],
        ).createShader(meadow),
    );

    // Light patches on the grass.
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFFE8F7A0).withValues(alpha: 0.55), Colors.transparent],
      ).createShader(Rect.fromCircle(center: Offset(w * 0.5, hy + h * 0.08), radius: w * 0.55));
    canvas.drawCircle(Offset(w * 0.5, hy + h * 0.08), w * 0.55, glow);

    // Big trees framing both sides.
    _tree(canvas, Offset(-w * 0.04, hy - h * 0.03), w * 0.2, flip: false);
    _tree(canvas, Offset(w * 1.04, hy - h * 0.06), w * 0.18, flip: true);

    // Bushes along the sides of the meadow.
    _bush(canvas, Offset(w * 0.02, hy + h * 0.1), w * 0.12);
    _bush(canvas, Offset(w * 0.98, hy + h * 0.09), w * 0.11);
    _bush(canvas, Offset(-w * 0.02, hy + h * 0.2), w * 0.14);
    _bush(canvas, Offset(w * 1.02, hy + h * 0.21), w * 0.13);

    // Rocks and flowers.
    _rock(canvas, Offset(w * 0.08, hy + h * 0.17), w * 0.045);
    _rock(canvas, Offset(w * 0.93, hy + h * 0.16), w * 0.05);
    _flower(canvas, Offset(w * 0.035, hy + h * 0.135), w * 0.022, const Color(0xFF8FC8FF));
    _flower(canvas, Offset(w * 0.97, hy + h * 0.125), w * 0.024, const Color(0xFFFF8FB0));
    _flower(canvas, Offset(w * 0.9, hy + h * 0.06), w * 0.014, const Color(0xFFFFE07A));
    _flower(canvas, Offset(w * 0.12, hy + h * 0.05), w * 0.013, Colors.white);
    for (var i = 0; i < 18; i++) {
      final r = math.Random(i * 31);
      final side = i.isEven ? r.nextDouble() * 0.22 : 0.78 + r.nextDouble() * 0.22;
      canvas.drawCircle(
        Offset(w * side, hy + h * (0.02 + r.nextDouble() * 0.12)),
        1.6,
        Paint()..color = [Colors.white, const Color(0xFFFFC4D8), const Color(0xFFFFF0A0)][i % 3],
      );
    }

    // Foliage dipping in from the top corners.
    _cornerLeaves(canvas, Offset.zero, w * 0.16, flip: false);
    _cornerLeaves(canvas, Offset(w, 0), w * 0.16, flip: true);

    // Foreground rocks and flowers behind the nav bar.
    _rock(canvas, Offset(w * 0.22, h * 0.985), w * 0.07);
    _rock(canvas, Offset(w * 0.93, h * 0.975), w * 0.08);
    _flower(canvas, Offset(w * 0.07, h * 0.965), w * 0.035, const Color(0xFFFF8FB0));
    _flower(canvas, Offset(w * 0.84, h * 0.965), w * 0.03, const Color(0xFFFF8FB0));
  }

  void _cliffAndCastle(Canvas canvas, Offset base, double w) {
    final cliff = Path()
      ..moveTo(base.dx - w * 0.22, base.dy + w * 0.2)
      ..lineTo(base.dx - w * 0.17, base.dy - w * 0.02)
      ..quadraticBezierTo(base.dx - w * 0.1, base.dy - w * 0.12, base.dx + w * 0.02, base.dy - w * 0.13)
      ..lineTo(base.dx + w * 0.15, base.dy - w * 0.08)
      ..lineTo(base.dx + w * 0.2, base.dy + w * 0.2)
      ..close();
    canvas.drawPath(
      cliff,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8DAFB6), Color(0xFF6E8F8C)],
        ).createShader(cliff.getBounds()),
    );
    // Waterfall.
    final fall = Rect.fromLTWH(base.dx - w * 0.07, base.dy - w * 0.09, w * 0.035, w * 0.26);
    canvas.drawRRect(
      RRect.fromRectAndRadius(fall, const Radius.circular(4)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.95), const Color(0xFFBFE8FF).withValues(alpha: 0.6)],
        ).createShader(fall),
    );
    // Grass cap.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx - w * 0.02, base.dy - w * 0.12), width: w * 0.3, height: w * 0.06),
      Paint()..color = const Color(0xFF7DBB52),
    );

    // Castle.
    final top = base.dy - w * 0.13;
    final wall = Paint()..color = const Color(0xFFE9E3F0);
    final shade = Paint()..color = const Color(0xFFC9BFD8);
    final roof = Paint()..color = const Color(0xFFE0607E);
    void tower(double x, double tw, double th) {
      final r = Rect.fromLTWH(x - tw / 2, top - th, tw, th);
      canvas.drawRect(r, wall);
      canvas.drawRect(Rect.fromLTWH(x + tw * 0.15, top - th, tw * 0.35, th), shade);
      final cone = Path()
        ..moveTo(x - tw * 0.65, top - th)
        ..lineTo(x, top - th - tw * 1.3)
        ..lineTo(x + tw * 0.65, top - th)
        ..close();
      canvas.drawPath(cone, roof);
      canvas.drawLine(
        Offset(x, top - th - tw * 1.3),
        Offset(x, top - th - tw * 1.7),
        Paint()
          ..color = const Color(0xFF9A6A6A)
          ..strokeWidth = 1,
      );
      canvas.drawPath(
        Path()
          ..moveTo(x, top - th - tw * 1.7)
          ..lineTo(x + tw * 0.45, top - th - tw * 1.58)
          ..lineTo(x, top - th - tw * 1.46)
          ..close(),
        Paint()..color = const Color(0xFFE0607E),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - tw * 0.12, top - th * 0.7, tw * 0.24, th * 0.18),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFF6C7FA6),
      );
    }

    canvas.drawRect(Rect.fromLTWH(base.dx - w * 0.12, top - w * 0.07, w * 0.24, w * 0.07), wall);
    tower(base.dx - w * 0.12, w * 0.04, w * 0.11);
    tower(base.dx - w * 0.05, w * 0.045, w * 0.16);
    tower(base.dx + w * 0.02, w * 0.05, w * 0.22);
    tower(base.dx + w * 0.09, w * 0.04, w * 0.13);
    tower(base.dx + w * 0.14, w * 0.032, w * 0.09);
  }

  void _tree(Canvas canvas, Offset base, double r, {required bool flip}) {
    final dir = flip ? -1.0 : 1.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: base.translate(0, r * 0.9), width: r * 0.35, height: r * 2.2),
        Radius.circular(r * 0.1),
      ),
      Paint()..color = const Color(0xFF7A5232),
    );
    final blobs = [
      (Offset(0, 0), 1.0, const Color(0xFF3F8F2F)),
      (Offset(dir * r * 0.7, -r * 0.5), 0.85, const Color(0xFF4FA238)),
      (Offset(-dir * r * 0.2, -r * 0.9), 0.8, const Color(0xFF5DB040)),
      (Offset(dir * r * 0.4, -r * 1.25), 0.6, const Color(0xFF79C24E)),
      (Offset(dir * r * 0.9, r * 0.2), 0.6, const Color(0xFF4A9A34)),
    ];
    for (final b in blobs) {
      final c = base + b.$1;
      canvas.drawCircle(
        c,
        r * b.$2,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.5),
            colors: [Color.lerp(b.$3, Colors.white, 0.2)!, b.$3, Color.lerp(b.$3, Colors.black, 0.25)!],
            stops: const [0, 0.55, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r * b.$2)),
      );
    }
  }

  void _bush(Canvas canvas, Offset c, double r) {
    for (final (o, s, col) in [
      (const Offset(-0.6, 0.1), 0.7, const Color(0xFF2F7F2E)),
      (const Offset(0.5, 0.15), 0.75, const Color(0xFF34882F)),
      (const Offset(0, -0.25), 0.85, const Color(0xFF45A03A)),
    ]) {
      final cc = c + o * r;
      canvas.drawCircle(
        cc,
        r * s,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.6),
            colors: [Color.lerp(col, Colors.white, 0.25)!, col, Color.lerp(col, Colors.black, 0.3)!],
          ).createShader(Rect.fromCircle(center: cc, radius: r * s)),
      );
    }
  }

  void _rock(Canvas canvas, Offset c, double r) {
    final rect = Rect.fromCenter(center: c, width: r * 2.2, height: r * 1.5);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.6),
          colors: [Color(0xFFC2C7CC), Color(0xFF8D949B), Color(0xFF5E656C)],
        ).createShader(rect),
    );
  }

  void _flower(Canvas canvas, Offset c, double r, Color petal) {
    final p = Paint()..color = petal;
    for (var i = 0; i < 5; i++) {
      final a = i / 5 * 2 * math.pi;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r * 0.7, r * 0.55, p);
    }
    canvas.drawCircle(c, r * 0.45, Paint()..color = const Color(0xFFFFC93C));
  }

  void _cornerLeaves(Canvas canvas, Offset corner, double r, {required bool flip}) {
    final d = flip ? -1.0 : 1.0;
    final paints = [const Color(0xFF3E8A2C), const Color(0xFF5DAA3C), const Color(0xFF79C24E)];
    for (var i = 0; i < 6; i++) {
      final a = (0.15 + i * 0.24);
      final len = r * (1.1 - i * 0.07);
      final start = corner + Offset(d * r * 0.1 * i, -r * 0.1);
      final tip = start + Offset(d * math.cos(a) * len, math.sin(a) * len);
      final mid = Offset.lerp(start, tip, 0.5)!;
      final n = Offset(-(tip - start).dy, (tip - start).dx) / (tip - start).distance * len * 0.22;
      final leaf = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(mid.dx + n.dx, mid.dy + n.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(mid.dx - n.dx, mid.dy - n.dy, start.dx, start.dy);
      canvas.drawPath(leaf, Paint()..color = paints[i % 3]);
    }
  }

  @override
  bool shouldRepaint(covariant GardenBackdropPainter old) => old.horizon != horizon;
}

// ---------------------------------------------------------------------------
// Character stage: round red platform with gold rim, marquee lights and glow.
// ---------------------------------------------------------------------------

class StagePainter extends CustomPainter {
  const StagePainter({this.lightsPhase = 0, this.star = false, this.rays = false});

  /// Gold star on the front of the stage.
  final bool star;

  /// Fanned light rays behind the stage, without the star.
  final bool rays;
  final double lightsPhase;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final topH = h * 0.42;
    final top = Rect.fromLTWH(0, 0, w, topH);
    final sideDepth = h - topH / 2;

    if (star || rays) {
      _paintRays(canvas, Offset(w / 2, topH * 0.3), w);
    } else {
      // Light beam rising from the stage.
      final beam = Path()
        ..moveTo(w * 0.12, topH / 2)
        ..lineTo(w * 0.25, -h * 2.4)
        ..lineTo(w * 0.75, -h * 2.4)
        ..lineTo(w * 0.88, topH / 2)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [const Color(0xFFFFE27A).withValues(alpha: 0.75), const Color(0xFFFFE27A).withValues(alpha: 0)],
          ).createShader(beam.getBounds()),
      );
    }

    // Drop shadow on the grass.
    canvas.drawOval(
      Rect.fromLTWH(-w * 0.04, sideDepth - topH * 0.35, w * 1.08, topH * 1.1),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // Cylinder side.
    final side = Path()
      ..moveTo(0, topH / 2)
      ..lineTo(0, sideDepth)
      ..arcTo(Rect.fromLTWH(0, sideDepth - topH / 2, w, topH), math.pi, -math.pi, false)
      ..lineTo(w, topH / 2)
      ..close();
    canvas.drawPath(
      side,
      Paint()
        ..shader = LinearGradient(
          colors: const [Color(0xFF8E1F1A), Color(0xFFD23B2C), Color(0xFFE5523A), Color(0xFFC33327), Color(0xFF7D1A16)],
          stops: [0, 0.25, 0.5, 0.75, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    // Gold band at the base.
    final band = Path()..addArc(Rect.fromLTWH(0, sideDepth - topH / 2 - 4, w, topH), 0, math.pi);
    canvas.drawPath(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFF7C64A),
    );

    // Top surface with gold rim.
    canvas.drawOval(
      top,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xFFFFE08A), Color(0xFFE9A92A)],
        ).createShader(top),
    );
    final inner = top.deflate(w * 0.045);
    canvas.drawOval(
      inner,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0xFFFF8A5A), Color(0xFFE24B33), Color(0xFFC23324)],
          stops: [0, 0.65, 1],
        ).createShader(inner),
    );
    final innerRing = inner.deflate(w * 0.06);
    canvas.drawOval(
      innerRing,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFFB27A).withValues(alpha: 0.7),
    );

    // Marquee bulbs around the rim (front half).
    final bulbs = star ? 11 : 15;
    for (var i = 0; i <= bulbs; i++) {
      final a = math.pi * i / bulbs;
      final p = Offset(w / 2 + math.cos(a) * (w / 2 - w * 0.022), topH / 2 + math.sin(a) * (topH / 2 - w * 0.022));
      final on = ((i + (lightsPhase * 4).floor()) % 4) != 0;
      final r = w * (star ? 0.019 : 0.016);
      canvas.drawCircle(
        p,
        r * 2.4,
        Paint()
          ..color = const Color(0xFFFFF2B0).withValues(alpha: on ? 0.55 : 0.15)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(p, r, Paint()..color = on ? Colors.white : const Color(0xFFFFE2A0));
    }
    if (star) {
      final c = Offset(w / 2, topH * 0.98);
      final r = w * 0.075;
      final p = Path();
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5;
        final rr = i.isEven ? r : r * 0.45;
        final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
        i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      p.close();
      canvas.drawPath(p.shift(const Offset(0, 2)), Paint()..color = const Color(0xFF8A4A08));
      canvas.drawPath(
        p,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF3A0), Color(0xFFFFC928), Color(0xFFE08A0C)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  /// Soft golden glow, fanned light rays and a few sparkles behind the hero.
  void _paintRays(Canvas canvas, Offset c, double w) {
    final glow = Rect.fromCircle(center: c.translate(0, -w * 0.12), radius: w * 0.62);
    canvas.drawOval(
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFF3A8).withValues(alpha: 0.85), const Color(0xFFFFF3A8).withValues(alpha: 0)],
        ).createShader(glow),
    );
    final reach = w * 1.05;
    final area = Rect.fromCircle(center: c, radius: reach);
    final ray = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withValues(alpha: 0.32), Colors.white.withValues(alpha: 0)],
      ).createShader(area);
    for (final deg in [-62.0, -43.0, -25.0, 25.0, 43.0, 62.0]) {
      final a = -math.pi / 2 + deg * math.pi / 180;
      const half = 0.075;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + math.cos(a - half) * reach, c.dy + math.sin(a - half) * reach)
          ..lineTo(c.dx + math.cos(a + half) * reach, c.dy + math.sin(a + half) * reach)
          ..close(),
        ray,
      );
    }
    for (final (dx, dy, r) in [(-0.54, -0.7, 0.022), (0.53, -0.65, 0.014), (0.63, -0.5, 0.01)]) {
      final o = c.translate(dx * w, dy * w);
      final p = Path()..moveTo(o.dx, o.dy - r * w);
      for (final (ex, ey) in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)]) {
        p.quadraticBezierTo(o.dx, o.dy, o.dx + ex * r * w, o.dy + ey * r * w);
      }
      canvas.drawPath(p, Paint()..color = Colors.white.withValues(alpha: 0.9));
    }
  }

  @override
  bool shouldRepaint(covariant StagePainter old) =>
      old.lightsPhase != lightsPhase || old.rays != rays || old.star != star;
}

// ---------------------------------------------------------------------------
// Small illustrations.
// ---------------------------------------------------------------------------

Paint _grad(
  Rect r,
  List<Color> colors, {
  Alignment begin = Alignment.topCenter,
  Alignment end = Alignment.bottomCenter,
}) => Paint()..shader = LinearGradient(begin: begin, end: end, colors: colors).createShader(r);

/// Wheat/laurel sprig used on both ends of the PLAY button.
class LaurelPainter extends CustomPainter {
  const LaurelPainter({this.flip = false, this.color = const Color(0xFFE8A21C)});
  final bool flip;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    if (flip) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    final stem = Path()
      ..moveTo(w * 0.85, h * 0.95)
      ..quadraticBezierTo(w * 0.15, h * 0.75, w * 0.35, h * 0.05);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(stem, stroke);
    final fill = Paint()..color = color;
    final metric = stem.computeMetrics().first;
    for (var i = 1; i < 7; i++) {
      final t = metric.getTangentForOffset(metric.length * i / 6.6)!;
      for (final side in [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(t.position.dx, t.position.dy);
        canvas.rotate(-t.angle + side * 0.75);
        canvas.drawPath(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(w * 0.13, -w * 0.13, w * 0.27, 0)
            ..quadraticBezierTo(w * 0.13, w * 0.13, 0, 0),
          fill,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant LaurelPainter old) => old.flip != flip || old.color != color;
}

/// Isometric die showing 5 on top and 6 / 3 on the sides.
class DiePainter extends CustomPainter {
  const DiePainter({this.pip = const Color(0xFFE53935), this.body});
  final Color pip;

  /// Face colour; ivory white when null.
  final Color? body;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final c = Offset(w * 0.5, h * 0.5);
    final e = w * 0.42;
    // Corners of the hexagon outline.
    final top = c + Offset(0, -e);
    final ul = c + Offset(-e * 0.87, -e * 0.5);
    final ur = c + Offset(e * 0.87, -e * 0.5);
    final ll = c + Offset(-e * 0.87, e * 0.5);
    final lr = c + Offset(e * 0.87, e * 0.5);
    final bottom = c + Offset(0, e);

    canvas.drawOval(
      Rect.fromCenter(center: bottom.translate(0, -e * 0.05), width: e * 1.8, height: e * 0.5),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );

    Path face(List<Offset> pts) {
      final p = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (final q in pts.skip(1)) {
        p.lineTo(q.dx, q.dy);
      }
      return p..close();
    }

    Color tone(double dark, Color white) => body == null ? white : Color.lerp(body, Colors.black, dark)!;
    final faces = [
      (face([top, ur, c, ul]), tone(0, const Color(0xFFFFFFFF)), 5),
      (face([ul, c, bottom, ll]), tone(0.12, const Color(0xFFF1EDE8)), 6),
      (face([c, ur, lr, bottom]), tone(0.26, const Color(0xFFDCD6D0)), 3),
    ];
    final outline = face([top, ur, lr, bottom, ll, ul]);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(outline.getBounds(), Radius.circular(e * 0.2)));
    for (final f in faces) {
      canvas.drawPath(f.$1, Paint()..color = f.$2);
    }
    canvas.restore();
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = e * 0.12
        ..color = body == null ? const Color(0xFFEDE8E2) : Color.lerp(body, Colors.white, 0.12)!,
    );

    // Pips: map unit-square face coordinates to each parallelogram.
    void pips(Offset o, Offset u, Offset v, List<Offset> at, double scale) {
      for (final a in at) {
        final p = o + u * a.dx + v * a.dy;
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.transform(Matrix4(u.dx, u.dy, 0, 0, v.dx, v.dy, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1).storage);
        canvas.drawCircle(Offset.zero, 0.11 * scale, Paint()..color = pip);
        canvas.restore();
      }
    }

    const five = [Offset(0.25, 0.25), Offset(0.75, 0.25), Offset(0.5, 0.5), Offset(0.25, 0.75), Offset(0.75, 0.75)];
    const six = [
      Offset(0.27, 0.22),
      Offset(0.27, 0.5),
      Offset(0.27, 0.78),
      Offset(0.73, 0.22),
      Offset(0.73, 0.5),
      Offset(0.73, 0.78),
    ];
    const three = [Offset(0.25, 0.25), Offset(0.5, 0.5), Offset(0.75, 0.75)];
    pips(ul, top - ul, c - ul, five, 1);
    pips(ul, c - ul, ll - ul, six, 1);
    pips(c, ur - c, bottom - c, three, 1);
  }

  @override
  bool shouldRepaint(covariant DiePainter old) => old.pip != pip || old.body != body;
}

/// Ludo pawns standing on a round base.
class PawnsPainter extends CustomPainter {
  const PawnsPainter({required this.colors, required this.baseColor});
  final List<Color> colors;
  final Color baseColor;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final base = Rect.fromLTWH(w * 0.04, h * 0.62, w * 0.92, h * 0.3);
    canvas.drawOval(base.translate(0, h * 0.06), Paint()..color = Color.lerp(baseColor, Colors.black, 0.35)!);
    canvas.drawOval(base, _grad(base, [Color.lerp(baseColor, Colors.white, 0.35)!, baseColor]));
    final n = colors.length;
    for (var i = 0; i < n; i++) {
      final t = n == 1 ? 0.5 : i / (n - 1);
      // Middle pawn of three stands slightly behind and taller.
      final back = n == 3 && i == 1;
      final cx = w * (0.28 + t * 0.44);
      final by = h * (back ? 0.7 : 0.78);
      final sc = back ? 1.08 : 1.0;
      _pawn(canvas, Offset(cx, by), w * 0.17 * sc, h * 0.62 * sc, colors[i]);
    }
  }

  void _pawn(Canvas canvas, Offset foot, double pw, double ph, Color c) {
    final dark = Color.lerp(c, Colors.black, 0.35)!;
    final light = Color.lerp(c, Colors.white, 0.35)!;
    final body = Path()
      ..moveTo(foot.dx - pw, foot.dy)
      ..quadraticBezierTo(foot.dx - pw * 0.9, foot.dy - ph * 0.35, foot.dx - pw * 0.35, foot.dy - ph * 0.6)
      ..lineTo(foot.dx + pw * 0.35, foot.dy - ph * 0.6)
      ..quadraticBezierTo(foot.dx + pw * 0.9, foot.dy - ph * 0.35, foot.dx + pw, foot.dy)
      ..close();
    final r = body.getBounds();
    canvas.drawOval(Rect.fromCenter(center: foot, width: pw * 2, height: pw * 0.6), Paint()..color = dark);
    canvas.drawPath(body, _grad(r, [light, c, dark], begin: Alignment.centerLeft, end: Alignment.centerRight));
    final head = Offset(foot.dx, foot.dy - ph * 0.75);
    canvas.drawCircle(
      head,
      pw * 0.62,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          colors: [light, c, dark],
          stops: const [0, 0.5, 1],
        ).createShader(Rect.fromCircle(center: head, radius: pw * 0.62)),
    );
    canvas.drawCircle(head.translate(-pw * 0.2, -pw * 0.22), pw * 0.14, Paint()..color = Colors.white70);
  }

  @override
  bool shouldRepaint(covariant PawnsPainter old) => old.colors != colors || old.baseColor != baseColor;
}

/// Small tilted game board under a die (Boards & Dice card).
class BoardSlabPainter extends CustomPainter {
  const BoardSlabPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    Path quad(List<Offset> p) => Path()
      ..moveTo(p[0].dx, p[0].dy)
      ..lineTo(p[1].dx, p[1].dy)
      ..lineTo(p[2].dx, p[2].dy)
      ..lineTo(p[3].dx, p[3].dy)
      ..close();
    final t = [
      Offset(w * 0.08, h * 0.45),
      Offset(w * 0.6, h * 0.2),
      Offset(w * 0.95, h * 0.5),
      Offset(w * 0.42, h * 0.78),
    ];
    final depth = h * 0.16;
    canvas.drawPath(
      quad([t[0], t[3], t[3].translate(0, depth), t[0].translate(0, depth)]),
      Paint()..color = const Color(0xFFB5401E),
    );
    canvas.drawPath(
      quad([t[3], t[2], t[2].translate(0, depth), t[3].translate(0, depth)]),
      Paint()..color = const Color(0xFF8E2F14),
    );
    canvas.drawPath(quad(t), _grad(quad(t).getBounds(), const [Color(0xFFFF8A3D), Color(0xFFE8602A)]));
    // Coloured corners on the top face.
    Offset lerp2(double u, double v) {
      final a = Offset.lerp(t[0], t[1], u)!;
      final b = Offset.lerp(t[3], t[2], u)!;
      return Offset.lerp(a, b, v)!;
    }

    final cols = [const Color(0xFF3FBF4A), const Color(0xFFFFD23C), const Color(0xFF3F8EF0), const Color(0xFFE53935)];
    final corners = [(0.0, 0.0), (0.62, 0.0), (0.62, 0.62), (0.0, 0.62)];
    for (var i = 0; i < 4; i++) {
      final (u, v) = corners[i];
      canvas.drawPath(
        quad([
          lerp2(u + 0.04, v + 0.04),
          lerp2(u + 0.34, v + 0.04),
          lerp2(u + 0.34, v + 0.34),
          lerp2(u + 0.04, v + 0.34),
        ]),
        Paint()..color = cols[i],
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
