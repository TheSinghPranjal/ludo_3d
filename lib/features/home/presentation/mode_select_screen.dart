import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/tone.dart';
import '../../game/application/match_config.dart';
import '../../game/presentation/match_setup_screen.dart';
import '../../multiplayer/presentation/lan_screen.dart';
import 'widgets/home_art.dart';
import 'widgets/home_components.dart';

/// Background art: title banner, characters and meadow are part of the image.
const _bgAsset = 'assets/images/choose_mode_bg.jpg';
const _bgAspect = 875 / 1798;

/// Fraction of the background's height where the open meadow starts, just
/// below the characters' feet.
const _meadowTop = 0.425;

class ModeSelectScreen extends StatelessWidget {
  const ModeSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    final pad = MediaQuery.paddingOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDarkTone ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: toneBackdrop(const Color(0xFF7CC23A)),
        body: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            // Background is drawn with BoxFit.cover, anchored to the top.
            final imgH = math.max(h, w / _bgAspect);
            final cardsTop = imgH * _meadowTop;
            final cw = math.min(w, 480.0);
            final k = (cw / 390).clamp(0.75, 1.3);
            final cardsBottomLimit = h - math.max(pad.bottom, 12) - 70 * k;
            final gap = 16 * k;
            final cardH = math.min(130 * k, (cardsBottomLimit - cardsTop - 2 * gap) / 3);
            final kc = cardH / 130; // scale for card internals

            return Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    _bgAsset,
                    color: toneImageTint,
                    colorBlendMode: BlendMode.srcATop,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                // Back button.
                Positioned(
                  left: 18 * k,
                  top: pad.top + 10 * k,
                  child: Pressable(
                    onTap: () => Navigator.of(context).maybePop(),
                    tooltip: 'Back',
                    semanticLabel: 'Back',
                    child: Container(
                      width: 56 * k,
                      height: 56 * k,
                      decoration: glossyBlue(radius: BorderRadius.zero, circle: true),
                      child: Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 32 * k,
                        shadows: const [Shadow(color: Color(0xFF173A73), offset: Offset(0, 1.5))],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: cardsTop,
                  left: (w - cw) / 2 + 14 * k,
                  width: cw - 28 * k,
                  child: Column(
                    children: [
                      _ModeCard(
                        height: cardH,
                        k: kc,
                        title: 'Play with Computer',
                        lines: const [
                          (Icons.sports_esports_rounded, '1–3 AI opponents'),
                          (Icons.bar_chart_rounded, 'Easy · Medium · Hard'),
                          (Icons.wifi_off_rounded, 'Works offline'),
                        ],
                        colors: const [Color(0xFFFFD45A), Color(0xFFFFE9A6), Color(0xFFFFF3CF)],
                        border: const Color(0xFFFFC93C),
                        edge: const Color(0xFFE9A21C),
                        arrow: const [Color(0xFFFFA73D), Color(0xFFE5730F)],
                        art: const CustomPaint(painter: _RobotPainter()),
                        onTap: () => push(const MatchSetupScreen(mode: MatchMode.vsComputer)),
                      ),
                      SizedBox(height: gap),
                      _ModeCard(
                        height: cardH,
                        k: kc,
                        title: 'Pass & Play',
                        lines: const [
                          (Icons.groups_rounded, '2–4 friends on one device'),
                          (Icons.lock_rounded, 'Optional privacy screen'),
                        ],
                        colors: const [Color(0xFFD9C4FA), Color(0xFFEDE2FF), Color(0xFFF5EEFF)],
                        border: const Color(0xFFC9A8F5),
                        edge: const Color(0xFF9C6FE0),
                        arrow: const [Color(0xFFA25CF0), Color(0xFF6E2FC4)],
                        art: const CustomPaint(
                          painter: PawnsPainter(
                            colors: [Color(0xFF2F6FE0), Color(0xFFE53935), Color(0xFFFFC21E), Color(0xFF3FBF4A)],
                            baseColor: Color(0xFFF2B630),
                          ),
                        ),
                        onTap: () => push(const MatchSetupScreen(mode: MatchMode.passAndPlay)),
                      ),
                      SizedBox(height: gap),
                      _ModeCard(
                        height: cardH,
                        k: kc,
                        title: 'Wi-Fi Play',
                        lines: const [
                          (Icons.wifi_rounded, '2–4 phones on the same Wi-Fi'),
                          (Icons.settings_input_antenna_rounded, 'Hotspot supported'),
                          (Icons.public_off_rounded, 'No internet needed'),
                        ],
                        colors: const [Color(0xFFB7DEFB), Color(0xFFD9EEFF), Color(0xFFEAF6FF)],
                        border: const Color(0xFF9FD1FF),
                        edge: const Color(0xFF5FA2E6),
                        arrow: const [Color(0xFF3F8EF0), Color(0xFF1F5FC4)],
                        art: const CustomPaint(painter: _RouterPainter()),
                        onTap: () => push(const LanScreen()),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.height,
    required this.k,
    required this.title,
    required this.lines,
    required this.colors,
    required this.border,
    required this.edge,
    required this.arrow,
    required this.art,
    required this.onTap,
  });

  final double height;
  final double k;
  final String title;
  final List<(IconData, String)> lines;
  final List<Color> colors;
  final Color border;
  final Color edge;
  final List<Color> arrow;
  final Widget art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(30 * k);
    final ink = toneInk(const Color(0xFF1C2333));
    return Pressable(
      onTap: onTap,
      semanticLabel: title,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: toneSurfaces(colors),
          ),
          border: Border.all(color: toneRim(Colors.white), width: 3),
          boxShadow: [
            BoxShadow(color: edge, offset: const Offset(0, 7)),
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), offset: const Offset(0, 12), blurRadius: 14),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: r,
          border: Border.all(color: border.withValues(alpha: 0.6), width: 1),
        ),
        child: Row(
          children: [
            SizedBox(width: 12 * k),
            SizedBox(width: 108 * k, height: height * 0.82, child: art),
            SizedBox(width: 12 * k),
            Expanded(
              child: ShrinkToFit(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontWeight: FontWeight.w900,
                          fontSize: 25 * k,
                          color: ink,
                          height: 1.15,
                          shadows: [Shadow(color: toneSurface(Colors.white), offset: Offset(0, 1.5))],
                        ),
                      ),
                    ),
                    SizedBox(height: 4 * k),
                    for (final (icon, text) in lines)
                      Padding(
                        padding: EdgeInsets.only(top: 3 * k),
                        child: Row(
                          children: [
                            Icon(icon, size: 19 * k, color: ink),
                            SizedBox(width: 10 * k),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  text,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15.5 * k,
                                    color: ink,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Arrow chip.
            Container(
              width: 44 * k,
              height: 44 * k,
              margin: EdgeInsets.only(left: 6 * k, right: 14 * k),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13 * k),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: arrow),
                border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
                boxShadow: [
                  BoxShadow(color: arrow.last.withValues(alpha: 0.6), offset: const Offset(0, 3), blurRadius: 4),
                ],
              ),
              child: Icon(Icons.chevron_right_rounded, color: Colors.white, size: 34 * k),
            ),
          ],
        ),
      ),
    );
  }
}

/// Friendly white robot for "Play with Computer".
class _RobotPainter extends CustomPainter {
  const _RobotPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final u = math.min(s.width, s.height);
    final cx = s.width / 2;
    final top = (s.height - u) / 2;
    Offset p(double x, double y) => Offset(cx + x * u, top + y * u);
    Paint shaded(Rect r, List<Color> c) =>
        Paint()..shader = RadialGradient(center: const Alignment(-0.3, -0.5), colors: c).createShader(r);
    const white = [Colors.white, Color(0xFFE6EAF2), Color(0xFFB9C2D3)];
    const blue = [Color(0xFF7FB6FF), Color(0xFF2F6FE0), Color(0xFF1A47A8)];

    canvas.drawOval(
      Rect.fromCenter(center: p(0, 0.95), width: u * 0.6, height: u * 0.08),
      Paint()..color = Colors.black.withValues(alpha: 0.15),
    );
    // Body.
    final body = Rect.fromCenter(center: p(0, 0.74), width: u * 0.44, height: u * 0.36);
    canvas.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(u * 0.16)), shaded(body, white));
    canvas.drawCircle(p(0, 0.74), u * 0.06, Paint()..color = const Color(0xFF6FD6FF));
    // Arms and feet.
    for (final d in [-1.0, 1.0]) {
      final arm = Rect.fromCenter(center: p(d * 0.27, 0.74), width: u * 0.12, height: u * 0.22);
      canvas.drawRRect(RRect.fromRectAndRadius(arm, Radius.circular(u * 0.06)), shaded(arm, white));
      final hand = Rect.fromCircle(center: p(d * 0.28, 0.85), radius: u * 0.055);
      canvas.drawOval(hand, shaded(hand, blue));
      final foot = Rect.fromCenter(center: p(d * 0.1, 0.93), width: u * 0.16, height: u * 0.08);
      canvas.drawOval(foot, shaded(foot, blue));
    }
    // Antenna.
    canvas.drawLine(
      p(0, 0.08),
      p(0, 0.17),
      Paint()
        ..color = const Color(0xFF8A94A8)
        ..strokeWidth = u * 0.025,
    );
    canvas.drawCircle(
      p(0, 0.07),
      u * 0.04,
      shaded(Rect.fromCircle(center: p(0, 0.07), radius: u * 0.04), const [
        Color(0xFFFFF0A0),
        Color(0xFFF2B630),
        Color(0xFFC77F12),
      ]),
    );
    // Ear pods.
    for (final d in [-1.0, 1.0]) {
      final ear = Rect.fromCenter(center: p(d * 0.33, 0.37), width: u * 0.11, height: u * 0.18);
      canvas.drawRRect(RRect.fromRectAndRadius(ear, Radius.circular(u * 0.05)), shaded(ear, blue));
    }
    // Head.
    final head = Rect.fromCenter(center: p(0, 0.37), width: u * 0.62, height: u * 0.44);
    canvas.drawRRect(RRect.fromRectAndRadius(head, Radius.circular(u * 0.2)), shaded(head, white));
    // Visor.
    final visor = Rect.fromCenter(center: p(0, 0.39), width: u * 0.48, height: u * 0.28);
    canvas.drawRRect(
      RRect.fromRectAndRadius(visor, Radius.circular(u * 0.13)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A3550), Color(0xFF111827)],
        ).createShader(visor),
    );
    final glow = Paint()
      ..color = const Color(0xFF5FE3FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.035
      ..strokeCap = StrokeCap.round;
    for (final d in [-1.0, 1.0]) {
      canvas.drawArc(
        Rect.fromCenter(center: p(d * 0.1, 0.38), width: u * 0.1, height: u * 0.08),
        math.pi,
        math.pi,
        false,
        glow,
      );
    }
    canvas.drawArc(
      Rect.fromCenter(center: p(0, 0.43), width: u * 0.14, height: u * 0.08),
      0.2,
      math.pi - 0.4,
      false,
      glow,
    );
    // Sheen.
    canvas.drawOval(
      Rect.fromCenter(center: p(-0.14, 0.22), width: u * 0.14, height: u * 0.05),
      Paint()..color = Colors.white.withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Wi-Fi router with signal waves for "Wi-Fi Play".
class _RouterPainter extends CustomPainter {
  const _RouterPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final u = math.min(s.width, s.height);
    final cx = s.width / 2;
    final top = (s.height - u) / 2;
    Offset p(double x, double y) => Offset(cx + x * u, top + y * u);

    // Signal arcs.
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = u * 0.075
      ..shader = const LinearGradient(
        colors: [Color(0xFF3F8EF0), Color(0xFF1F5FC4)],
      ).createShader(Rect.fromLTWH(0, 0, s.width, s.height));
    for (final r in [0.14, 0.26, 0.38]) {
      canvas.drawArc(
        Rect.fromCircle(center: p(-0.08, 0.42), radius: u * r),
        -math.pi * 0.78,
        math.pi * 0.56,
        false,
        wave,
      );
    }
    canvas.drawCircle(p(-0.08, 0.4), u * 0.055, Paint()..color = const Color(0xFF1F5FC4));

    // Antenna.
    final ant = Rect.fromLTWH(p(0.26, 0.38).dx, p(0, 0.38).dy, u * 0.06, u * 0.28);
    canvas.drawRRect(RRect.fromRectAndRadius(ant, Radius.circular(u * 0.03)), Paint()..color = const Color(0xFF1F5FC4));

    // Router body (isometric-ish box).
    final topFace = Path()
      ..moveTo(p(-0.42, 0.68).dx, p(0, 0.68).dy)
      ..lineTo(p(0.3, 0.6).dx, p(0, 0.6).dy)
      ..lineTo(p(0.44, 0.68).dx, p(0, 0.68).dy)
      ..lineTo(p(-0.28, 0.77).dx, p(0, 0.77).dy)
      ..close();
    canvas.drawPath(topFace, Paint()..color = const Color(0xFFF3F6FB));
    final front = Path()
      ..moveTo(p(-0.42, 0.68).dx, p(0, 0.68).dy)
      ..lineTo(p(-0.28, 0.77).dx, p(0, 0.77).dy)
      ..lineTo(p(-0.28, 0.94).dx, p(0, 0.94).dy)
      ..lineTo(p(-0.42, 0.85).dx, p(0, 0.85).dy)
      ..close();
    canvas.drawPath(front, Paint()..color = const Color(0xFF1A47A8));
    final side = Path()
      ..moveTo(p(-0.28, 0.77).dx, p(0, 0.77).dy)
      ..lineTo(p(0.44, 0.68).dx, p(0, 0.68).dy)
      ..lineTo(p(0.44, 0.85).dx, p(0, 0.85).dy)
      ..lineTo(p(-0.28, 0.94).dx, p(0, 0.94).dy)
      ..close();
    canvas.drawPath(
      side,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFF3F7FE8), Color(0xFF2A5FC8)]).createShader(side.getBounds()),
    );
    canvas.drawPath(
      Path()
        ..moveTo(p(-0.28, 0.77).dx, p(0, 0.77).dy)
        ..lineTo(p(0.44, 0.68).dx, p(0, 0.68).dy)
        ..lineTo(p(0.44, 0.71).dx, p(0, 0.71).dy)
        ..lineTo(p(-0.28, 0.8).dx, p(0, 0.8).dy)
        ..close(),
      Paint()..color = Colors.white,
    );
    // Status lights.
    const lights = [Color(0xFF5FE3FF), Color(0xFF5FE3FF), Color(0xFF59E07A)];
    for (var i = 0; i < 3; i++) {
      final c = p(-0.1 + i * 0.1, 0.86 - i * 0.012);
      canvas.drawCircle(c, u * 0.045, Paint()..color = lights[i].withValues(alpha: 0.35));
      canvas.drawCircle(c, u * 0.028, Paint()..color = lights[i]);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
