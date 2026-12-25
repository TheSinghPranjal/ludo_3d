import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../customization/domain/board_themes.dart';
import '../../home/presentation/widgets/home_components.dart';

/// Dice control: a die in a blue well whose gold ring counts down the turn.
/// Tapping it rolls; the faces tumble while [rolling] and settle on [value].
class TurnDice extends StatefulWidget {
  const TurnDice({
    super.key,
    required this.value,
    required this.enabled,
    required this.rolling,
    required this.skin,
    required this.onTap,
    required this.totalSeconds,
    this.secondsLeft,
  });
  final int? value;
  final bool enabled;
  final bool rolling;
  final DiceSkin skin;
  final VoidCallback onTap;
  final int totalSeconds;

  /// Null while no turn clock is running (a computer player's turn).
  final int? secondsLeft;

  static const size = Size(104, 120);
  static const urgentSeconds = 5;

  @override
  State<TurnDice> createState() => _TurnDiceState();
}

class _TurnDiceState extends State<TurnDice> with SingleTickerProviderStateMixin {
  static const _spinFaces = [1, 3, 5, 2, 6, 4, 3, 5, 1, 2];
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didUpdateWidget(covariant TurnDice old) {
    super.didUpdateWidget(old);
    if (widget.rolling && !old.rolling) _spin.repeat();
    if (!widget.rolling && old.rolling) _spin.reset();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = widget.secondsLeft;
    final urgent = seconds != null && seconds <= TurnDice.urgentSeconds;
    final enabled = widget.enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: enabled ? 'Roll dice' : 'Dice ${widget.value ?? ''}',
      excludeSemantics: true,
      onTap: enabled ? widget.onTap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onTap : null,
        child: SizedBox.fromSize(
          size: TurnDice.size,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: 11,
                child: Container(
                  width: 98,
                  height: 98,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFFD54F).withValues(alpha: enabled ? 0.75 : 0.15),
                        blurRadius: 16,
                      ),
                      const BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 3)),
                    ],
                  ),
                  child: CustomPaint(
                    painter: _RingPainter(
                      progress: seconds == null ? 1 : (seconds / widget.totalSeconds).clamp(0.0, 1.0),
                      urgent: urgent,
                    ),
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _spin,
                        builder: (context, _) {
                          final t = _spin.value;
                          final face = widget.rolling
                              ? _spinFaces[(t * _spinFaces.length).floor().clamp(0, _spinFaces.length - 1)]
                              : widget.value ?? 1;
                          return Transform.rotate(
                            angle: widget.rolling ? math.sin(t * math.pi * 6) * 0.28 : 0,
                            child: Opacity(
                              opacity: enabled || widget.rolling ? 1 : 0.8,
                              child: CustomPaint(
                                size: const Size.square(52),
                                painter: DieFacePainter(
                                  face,
                                  body: Color(widget.skin.body),
                                  pip: Color(widget.skin.pip),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              if (seconds != null)
                Positioned(
                  top: 0,
                  child: _Pill(
                    colors: urgent
                        ? const [Color(0xFFFF6B5E), Color(0xFFC41F17)]
                        : const [Color(0xFFFFE36B), Color(0xFFFFB800)],
                    edge: urgent ? const Color(0xFF8E120C) : const Color(0xFFD08A00),
                    child: Text(
                      '${seconds}s',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        height: 1.2,
                        color: urgent ? Colors.white : const Color(0xFF4A2A06),
                      ),
                    ),
                  ),
                ),
              if (enabled)
                Positioned(
                  bottom: 0,
                  child: _Pill(
                    width: 78,
                    colors: const [Color(0xFFFF4A44), Color(0xFFD0141C), Color(0xFFA80A12)],
                    edge: const Color(0xFFFFD54A),
                    child: Text('ROLL', style: outlinedText(18, shadow: const Color(0xFF5E0408))),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.colors, required this.edge, required this.child, this.width = 52});
  final List<Color> colors;
  final Color edge;
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.symmetric(vertical: 2),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: edge, width: 1.8),
      boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 3, offset: Offset(0, 2))],
    ),
    child: child,
  );
}

/// Gold bezel around a blue well. The bright arc shows the turn time left.
class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.urgent});
  final double progress;
  final bool urgent;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.width / 2;
    const ring = 9.0;
    final track = Rect.fromCircle(center: c, radius: outer - ring / 2);
    Paint stroke() => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ring;

    canvas.drawCircle(c, outer, Paint()..color = const Color(0xFF9A5E00));
    canvas.drawCircle(c, outer - ring / 2, stroke()..color = const Color(0xFFB07818));
    if (progress > 0) {
      canvas.drawArc(
        track,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        stroke()
          ..strokeCap = progress < 1 ? StrokeCap.round : StrokeCap.butt
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: urgent
                ? const [Color(0xFFFF8A80), Color(0xFFF23B2E)]
                : const [Color(0xFFFFF0A0), Color(0xFFFFC21A), Color(0xFFF2A100)],
            stops: urgent ? null : const [0, 0.5, 1],
          ).createShader(Offset.zero & size),
      );
    }
    final well = Rect.fromCircle(center: c, radius: outer - ring);
    canvas.drawOval(
      well,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.2),
          colors: [Color(0xFF56A4FF), Color(0xFF2266DD), Color(0xFF0D3A9E)],
          stops: [0, 0.6, 1],
        ).createShader(well),
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress || old.urgent != urgent;
}

/// Front-facing die with a bevelled lower edge.
class DieFacePainter extends CustomPainter {
  const DieFacePainter(this.value, {required this.body, required this.pip});
  final int value;
  final Color body;
  final Color pip;

  static const _pips = <int, List<(double, double)>>{
    1: [(0, 0)],
    2: [(-1, -1), (1, 1)],
    3: [(-1, -1), (0, 0), (1, 1)],
    4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
    5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
    6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    final radius = Radius.circular(side * 0.22);
    final face = Rect.fromLTWH(0, 0, side, side * 0.9);
    canvas.drawRRect(
      RRect.fromRectAndRadius((Offset.zero & size).shift(Offset(0, side * 0.05)), radius),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.06),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = Color.lerp(body, const Color(0xFF1C2C54), 0.3)!,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(face, radius),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(body, Colors.white, 0.4)!, Color.lerp(body, const Color(0xFF1C2C54), 0.12)!],
        ).createShader(face),
    );
    for (final (x, y) in _pips[value]!) {
      final o = face.center + Offset(x * side * 0.25, y * face.height * 0.25);
      final r = side * (value == 1 ? 0.11 : 0.085);
      canvas.drawCircle(o.translate(0, side * 0.015), r * 1.05, Paint()..color = Color.lerp(pip, Colors.black, 0.4)!);
      canvas.drawCircle(
        o,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.4),
            colors: [Color.lerp(pip, Colors.white, 0.35)!, pip],
          ).createShader(Rect.fromCircle(center: o, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant DieFacePainter old) => old.value != value || old.body != body || old.pip != pip;
}
