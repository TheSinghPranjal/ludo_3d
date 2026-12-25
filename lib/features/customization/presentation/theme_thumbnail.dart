import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/domain/models/player_color.dart';
import '../domain/board_themes.dart';

/// One-line pitch for each board theme, shown on the Boards list.
String themeDescription(EnvironmentKind kind) => switch (kind) {
  EnvironmentKind.garden => 'A lush green garden with flowers and nature.',
  EnvironmentKind.snow => 'A magical winter world with snow and ice.',
  EnvironmentKind.desert => 'An exciting desert with dunes and ancient ruins.',
  EnvironmentKind.candy => 'A sweet and colorful candy land full of treats.',
  EnvironmentKind.jungle => 'A wild jungle with trees, waterfalls and hidden temples.',
};

/// Small painted landscape that previews a board theme's scenery.
class ThemeThumbnailPainter extends CustomPainter {
  const ThemeThumbnailPainter(this.kind);
  final EnvironmentKind kind;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final rect = Offset.zero & s;
    Paint grad(List<Color> c, {Rect? r}) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: c,
      ).createShader(r ?? rect);

    final (sky, ground) = switch (kind) {
      EnvironmentKind.garden => (
        [const Color(0xFF5DB2F2), const Color(0xFFCDEBFA)],
        [const Color(0xFF8ACB4E), const Color(0xFF4E9A35)],
      ),
      EnvironmentKind.snow => (
        [const Color(0xFF4AA3EE), const Color(0xFFD5EEFD)],
        [const Color(0xFFF4FAFF), const Color(0xFFC9E2F5)],
      ),
      EnvironmentKind.desert => (
        [const Color(0xFFF7B867), const Color(0xFFFFE2A8)],
        [const Color(0xFFF3C77A), const Color(0xFFD99A4A)],
      ),
      EnvironmentKind.candy => (
        [const Color(0xFFB59CF5), const Color(0xFFFFD1EA)],
        [const Color(0xFFFFB6D9), const Color(0xFFF27FB8)],
      ),
      EnvironmentKind.jungle => (
        [const Color(0xFF3E8F5A), const Color(0xFF9ED7A0)],
        [const Color(0xFF3F8A3A), const Color(0xFF235E26)],
      ),
    };
    canvas.drawRect(rect, grad(sky));
    final horizon = h * 0.62;

    switch (kind) {
      case EnvironmentKind.garden:
        _cloud(canvas, Offset(w * 0.62, h * 0.18), w * 0.07);
        _roundTree(canvas, Offset(w * 0.86, horizon), w * 0.11, const Color(0xFF4FA238));
        _drawGround(canvas, s, horizon, ground);
        _fence(canvas, w, horizon + h * 0.08, const Color(0xFF9A6A3A));
        _roundTree(canvas, Offset(w * 0.2, horizon + h * 0.08), w * 0.17, const Color(0xFF3F8F2F), trunk: true);
        for (final (x, c) in [
          (0.08, Colors.white),
          (0.35, const Color(0xFFFF6FA0)),
          (0.6, const Color(0xFFFFD23C)),
          (0.82, Colors.white),
        ]) {
          _flower(canvas, Offset(w * x, h * 0.88), w * 0.025, c);
        }
      case EnvironmentKind.snow:
        final m = Paint()..color = const Color(0xFF9CC4E6);
        for (final (x, hh) in [(0.3, 0.42), (0.55, 0.5), (0.78, 0.38)]) {
          canvas.drawPath(_tri(Offset(w * x, horizon - h * hh), w * 0.2, horizon), m);
          canvas.drawPath(
            _tri(Offset(w * x, horizon - h * hh), w * 0.2 * 0.14 / hh, horizon - h * hh + h * 0.14),
            Paint()..color = Colors.white,
          );
        }
        _drawGround(canvas, s, horizon, ground);
        _pine(canvas, Offset(w * 0.1, h * 0.95), w * 0.09, h * 0.72);
        _pine(canvas, Offset(w * 0.9, h * 0.95), w * 0.09, h * 0.65);
        _pine(canvas, Offset(w * 0.24, h * 0.92), w * 0.05, h * 0.35);
      case EnvironmentKind.desert:
        canvas.drawCircle(Offset(w * 0.15, h * 0.2), w * 0.06, Paint()..color = const Color(0xFFFFF4C2));
        canvas.drawPath(
          _tri(Offset(w * 0.4, h * 0.18), w * 0.2, horizon + h * 0.05),
          grad([const Color(0xFFE8B064), const Color(0xFFB9783A)]),
        );
        canvas.drawPath(
          _tri(Offset(w * 0.22, h * 0.38), w * 0.12, horizon + h * 0.05),
          grad([const Color(0xFFE8B064), const Color(0xFFB9783A)]),
        );
        _drawGround(canvas, s, horizon, ground);
        // Ruins arch.
        final ruin = Paint()..color = const Color(0xFFB07A44);
        canvas.drawRect(Rect.fromLTWH(w * 0.68, h * 0.38, w * 0.24, h * 0.42), ruin);
        canvas.drawRect(
          Rect.fromLTWH(w * 0.66, h * 0.32, w * 0.28, h * 0.08),
          Paint()..color = const Color(0xFF9A6634),
        );
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(w * 0.75, h * 0.52, w * 0.1, h * 0.28),
            topLeft: Radius.circular(w * 0.05),
            topRight: Radius.circular(w * 0.05),
          ),
          Paint()..color = const Color(0xFF5A3418),
        );
        _cactus(canvas, Offset(w * 0.1, h * 0.92), w * 0.035, h * 0.4);
      case EnvironmentKind.candy:
        _drawGround(canvas, s, horizon, ground);
        // Castle.
        final pink = Paint()..color = const Color(0xFFFF7FBF);
        final light = Paint()..color = const Color(0xFFFFC2E2);
        canvas.drawRect(Rect.fromLTWH(w * 0.4, h * 0.42, w * 0.3, h * 0.4), light);
        for (final (x, tw, th) in [(0.4, 0.08, 0.5), (0.55, 0.1, 0.62), (0.7, 0.08, 0.48)]) {
          canvas.drawRect(Rect.fromLTWH(w * (x - tw / 2), h * (0.85 - th), w * tw, h * th), pink);
          canvas.drawPath(
            _tri(Offset(w * x, h * (0.85 - th) - h * 0.16), w * tw * 0.7, h * (0.85 - th)),
            Paint()..color = const Color(0xFFD83C8A),
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(w * 0.51, h * 0.64, w * 0.08, h * 0.18),
            topLeft: Radius.circular(w * 0.04),
            topRight: Radius.circular(w * 0.04),
          ),
          Paint()..color = const Color(0xFFB0306E),
        );
        _lollipop(canvas, Offset(w * 0.13, h * 0.45), w * 0.08, h * 0.95, const Color(0xFFFF5C8A));
        _lollipop(canvas, Offset(w * 0.88, h * 0.55), w * 0.06, h * 0.95, const Color(0xFF6FC8FF));
        _lollipop(canvas, Offset(w * 0.27, h * 0.66), w * 0.045, h * 0.95, const Color(0xFFFFD23C));
      case EnvironmentKind.jungle:
        // Waterfall between two cliffs.
        canvas.drawRect(
          Rect.fromLTWH(w * 0.44, h * 0.15, w * 0.12, h * 0.7),
          grad([Colors.white, const Color(0xFF9EDCFF)], r: Rect.fromLTWH(0, h * 0.15, w, h * 0.7)),
        );
        final cliff = Paint()..color = const Color(0xFF6E7C5A);
        canvas.drawRect(Rect.fromLTWH(w * 0.2, h * 0.12, w * 0.24, h * 0.75), cliff);
        canvas.drawRect(Rect.fromLTWH(w * 0.56, h * 0.12, w * 0.26, h * 0.75), cliff);
        // Temple faces.
        final stone = Paint()..color = const Color(0xFF8C8A6A);
        canvas.drawRect(Rect.fromLTWH(w * 0.04, h * 0.35, w * 0.2, h * 0.5), stone);
        canvas.drawRect(Rect.fromLTWH(w * 0.76, h * 0.3, w * 0.2, h * 0.55), stone);
        for (final x in [0.1, 0.82]) {
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              Rect.fromLTWH(w * x, h * 0.58, w * 0.08, h * 0.27),
              topLeft: Radius.circular(w * 0.04),
              topRight: Radius.circular(w * 0.04),
            ),
            Paint()..color = const Color(0xFF3A3424),
          );
        }
        // Pool.
        canvas.drawOval(Rect.fromLTWH(w * 0.25, h * 0.78, w * 0.5, h * 0.2), Paint()..color = const Color(0xFF4FC3F7));
        // Canopy.
        final leaf = Paint()..color = const Color(0xFF2F7F2E);
        for (var i = 0; i < 7; i++) {
          canvas.drawCircle(Offset(w * i / 6, -h * 0.02), w * 0.1, leaf);
        }
        for (final x in [0.02, 0.98]) {
          canvas.drawCircle(Offset(w * x, h * 0.95), w * 0.1, Paint()..color = const Color(0xFF3F9A3A));
        }
    }
  }

  void _drawGround(Canvas canvas, Size s, double y, List<Color> c) {
    final p = Path()
      ..moveTo(0, y)
      ..quadraticBezierTo(s.width / 2, y - s.height * 0.08, s.width, y)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: c,
        ).createShader(Rect.fromLTWH(0, y, s.width, s.height - y)),
    );
  }

  Path _tri(Offset apex, double halfW, double baseY) => Path()
    ..moveTo(apex.dx, apex.dy)
    ..lineTo(apex.dx + halfW, baseY)
    ..lineTo(apex.dx - halfW, baseY)
    ..close();

  void _cloud(Canvas canvas, Offset c, double r) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.9);
    canvas.drawCircle(c, r, p);
    canvas.drawCircle(c.translate(r, r * 0.2), r * 0.8, p);
    canvas.drawCircle(c.translate(-r, r * 0.25), r * 0.7, p);
  }

  void _roundTree(Canvas canvas, Offset base, double r, Color c, {bool trunk = false}) {
    canvas.drawRect(
      Rect.fromCenter(center: base.translate(0, -r * 0.4), width: r * 0.4, height: r * 1.4),
      Paint()..color = const Color(0xFF7A5232),
    );
    for (final (o, f) in [
      (Offset(0, -r * 1.3), 1.0),
      (Offset(-r * 0.7, -r * 0.9), 0.7),
      (Offset(r * 0.7, -r * 0.95), 0.72),
    ]) {
      canvas.drawCircle(
        base + o,
        r * f,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.5),
            colors: [Color.lerp(c, Colors.white, 0.25)!, c],
          ).createShader(Rect.fromCircle(center: base + o, radius: r * f)),
      );
    }
  }

  void _fence(Canvas canvas, double w, double y, Color c) {
    final p = Paint()..color = c;
    canvas.drawRect(Rect.fromLTWH(0, y - 6, w, 2.5), p);
    canvas.drawRect(Rect.fromLTWH(0, y - 1, w, 2.5), p);
    for (var x = 4.0; x < w; x += w / 9) {
      canvas.drawRect(Rect.fromLTWH(x, y - 10, 3, 14), p);
    }
  }

  void _flower(Canvas canvas, Offset c, double r, Color petal) {
    for (var i = 0; i < 5; i++) {
      final a = i / 5 * 2 * math.pi;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r * 0.7, r * 0.55, Paint()..color = petal);
    }
    canvas.drawCircle(c, r * 0.4, Paint()..color = const Color(0xFFFFC93C));
  }

  void _pine(Canvas canvas, Offset base, double halfW, double height) {
    canvas.drawRect(
      Rect.fromCenter(center: base.translate(0, -height * 0.05), width: halfW * 0.3, height: height * 0.15),
      Paint()..color = const Color(0xFF6A4A2A),
    );
    for (var i = 0; i < 3; i++) {
      final top = base.dy - height + i * height * 0.25;
      final hw = halfW * (0.6 + i * 0.25);
      canvas.drawPath(_tri(Offset(base.dx, top), hw, top + height * 0.4), Paint()..color = const Color(0xFF2E7A55));
      canvas.drawPath(_tri(Offset(base.dx, top), hw * 0.55, top + height * 0.2), Paint()..color = Colors.white);
    }
  }

  void _cactus(Canvas canvas, Offset base, double r, double height) {
    final p = Paint()..color = const Color(0xFF3E9A47);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(base.dx - r, base.dy - height, r * 2, height), Radius.circular(r)),
      p,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(base.dx - r * 3, base.dy - height * 0.7, r * 1.4, height * 0.35),
        Radius.circular(r),
      ),
      p,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(base.dx + r * 1.6, base.dy - height * 0.85, r * 1.4, height * 0.4),
        Radius.circular(r),
      ),
      p,
    );
  }

  void _lollipop(Canvas canvas, Offset c, double r, double groundY, Color color) {
    canvas.drawLine(
      c,
      Offset(c.dx, groundY),
      Paint()
        ..color = Colors.white
        ..strokeWidth = r * 0.25,
    );
    canvas.drawCircle(c, r, Paint()..color = color);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.6),
      0,
      math.pi * 1.4,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.25
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant ThemeThumbnailPainter old) => old.kind != kind;
}

/// Top-down miniature of the Ludo board in a theme's colours, set in its
/// scenery.
class BoardThumbnailPainter extends CustomPainter {
  const BoardThumbnailPainter(this.theme);
  final BoardTheme theme;

  @override
  void paint(Canvas canvas, Size s) {
    ThemeThumbnailPainter(theme.kind).paint(canvas, s);
    final frame = Rect.fromLTRB(s.width * 0.1, s.height * 0.06, s.width * 0.9, s.height * 0.94);
    final corner = Radius.circular(s.height * 0.07);
    canvas.drawRRect(
      RRect.fromRectAndRadius(frame.shift(Offset(0, s.height * 0.025)), corner),
      Paint()..color = Colors.black.withValues(alpha: 0.3),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(frame, corner), Paint()..color = Color(theme.slabRim));
    final board = frame.deflate(s.height * 0.035);
    canvas.drawRRect(RRect.fromRectAndRadius(board, corner * 0.6), Paint()..color = Color(theme.slab));

    // Classic 15 x 15 grid, stretched to the tile's aspect ratio.
    final cw = board.width / 15, ch = board.height / 15;
    Rect cells(double x, double y, double w, double h) =>
        Rect.fromLTWH(board.left + x * cw, board.top + y * ch, w * cw, h * ch);
    Color team(PlayerColor c) => Color(c.argb);

    final tile = Paint()..color = Color(theme.tile);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.height * 0.006
      ..color = Color(theme.slabRim).withValues(alpha: 0.55);
    // One arm per colour, seen from red's side; its home lane is tinted.
    for (var i = 0; i < 15; i++) {
      if (i >= 6 && i <= 8) continue;
      for (var j = 6; j <= 8; j++) {
        for (final across in [true, false]) {
          final r = across ? cells(i + 0.0, j + 0.0, 1, 1) : cells(j + 0.0, i + 0.0, 1, 1);
          final lane = j == 7 && i != 0 && i != 14;
          final color = across
              ? (i < 6 ? PlayerColor.green : PlayerColor.blue)
              : (i < 6 ? PlayerColor.yellow : PlayerColor.red);
          canvas.drawRect(r, lane ? (Paint()..color = team(color)) : tile);
          canvas.drawRect(r, line);
        }
      }
    }
    for (final (x, y, c) in const [
      (0.0, 0.0, PlayerColor.green),
      (9.0, 0.0, PlayerColor.yellow),
      (9.0, 9.0, PlayerColor.blue),
      (0.0, 9.0, PlayerColor.red),
    ]) {
      final round = Radius.circular(ch * 0.9);
      canvas.drawRRect(RRect.fromRectAndRadius(cells(x + 0.2, y + 0.2, 5.6, 5.6), round), Paint()..color = team(c));
      canvas.drawRRect(
        RRect.fromRectAndRadius(cells(x + 1.2, y + 1.2, 3.6, 3.6), round),
        Paint()..color = Color.lerp(team(c), Colors.white, 0.25)!,
      );
      for (final (dx, dy) in const [(2.2, 2.2), (3.8, 2.2), (2.2, 3.8), (3.8, 3.8)]) {
        canvas.drawCircle(cells(x + dx, y + dy, 0, 0).topLeft, ch * 0.55, Paint()..color = Colors.white);
      }
    }
    final home = cells(6, 6, 3, 3);
    for (final (a, b, c) in [
      (home.bottomLeft, home.topLeft, PlayerColor.green),
      (home.topLeft, home.topRight, PlayerColor.yellow),
      (home.topRight, home.bottomRight, PlayerColor.blue),
      (home.bottomRight, home.bottomLeft, PlayerColor.red),
    ]) {
      canvas.drawPath(Path()..addPolygon([a, b, home.center], true), Paint()..color = team(c));
    }
  }

  @override
  bool shouldRepaint(covariant BoardThumbnailPainter old) => old.theme.id != theme.id;
}
