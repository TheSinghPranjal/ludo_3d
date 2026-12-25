import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/tone.dart';
import '../../../../app/widgets.dart';
import '../../../../core/audio/audio_service.dart';
import 'award_art.dart';
import 'home_art.dart';

/// White text with a dark outline-like shadow, as used on glossy buttons.
TextStyle outlinedText(
  double size, {
  Color color = Colors.white,
  Color shadow = const Color(0xFF173A73),
  FontWeight weight = FontWeight.w900,
}) => TextStyle(
  fontFamily: 'Nunito',
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: 1.05,
  shadows: [
    Shadow(color: shadow, offset: const Offset(0, 1.5), blurRadius: 0),
    Shadow(color: shadow.withValues(alpha: 0.6), offset: const Offset(0, 0), blurRadius: 3),
  ],
);

/// Lays [child] out at the available width and shrinks it only when it would
/// be taller than the available height (e.g. with a large system font).
class ShrinkToFit extends StatelessWidget {
  const ShrinkToFit({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: SizedBox(width: box.maxWidth, child: child),
    ),
  );
}

/// Press-to-shrink tap wrapper with the click sound.
class Pressable extends ConsumerStatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap, this.semanticLabel, this.tooltip});
  final Widget child;
  final VoidCallback onTap;
  final String? semanticLabel;
  final String? tooltip;

  @override
  ConsumerState<Pressable> createState() => _PressableState();
}

class _PressableState extends ConsumerState<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    Widget child = Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          ref.read(audioServiceProvider).play(Sfx.click);
          widget.onTap();
        },
        child: AnimatedScale(scale: _down ? 0.94 : 1, duration: const Duration(milliseconds: 90), child: widget.child),
      ),
    );
    if (widget.tooltip != null) child = Tooltip(message: widget.tooltip!, child: child);
    return child;
  }
}

/// Shared glossy blue surface (profile pill, side tiles, settings button).
BoxDecoration glossyBlue({required BorderRadius radius, bool circle = false}) => BoxDecoration(
  shape: circle ? BoxShape.circle : BoxShape.rectangle,
  borderRadius: circle ? null : radius,
  gradient: const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF2E7DE6), Color(0xFF0F52C4), Color(0xFF0A3C9E)],
    stops: [0, 0.5, 1],
  ),
  border: Border.all(color: const Color(0xFF9FD1FF), width: 2),
  boxShadow: [
    const BoxShadow(color: Color(0xFF0A2F7A), offset: Offset(0, 3)),
    BoxShadow(color: Colors.black.withValues(alpha: 0.25), offset: const Offset(0, 6), blurRadius: 8),
  ],
);

/// Top-half sheen overlay for glossy surfaces.
class Sheen extends StatelessWidget {
  const Sheen({super.key, required this.radius, this.opacity = 0.28});
  final BorderRadius radius;
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ClipRRect(
      borderRadius: radius,
      child: FractionallySizedBox(
        heightFactor: 0.5,
        alignment: Alignment.topCenter,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: opacity),
                Colors.white.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Character portrait rendered by the 3D engine (cached).
class Portrait extends StatefulWidget {
  const Portrait({
    super.key,
    required this.characterId,
    this.teamColor = 0xFF2FA84F,
    this.fit = BoxFit.cover,
    this.pedestal = false,
    this.showcase = false,
  });
  final bool pedestal;

  /// Smooth high-detail render framed like the home screen's hero.
  final bool showcase;
  final String characterId;
  final int teamColor;
  final BoxFit fit;

  @override
  State<Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<Portrait> {
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant Portrait old) {
    super.didUpdateWidget(old);
    if (old.characterId != widget.characterId || old.teamColor != widget.teamColor || old.pedestal != widget.pedestal) {
      _load();
    }
  }

  void _load() {
    final id = widget.characterId;
    unawaited(
      (widget.showcase
              ? CharacterPortraits.showcase(id, widget.teamColor)
              : CharacterPortraits.get(id, widget.teamColor, size: 220, pedestal: widget.pedestal))
          .then((img) {
            if (mounted && id == widget.characterId) setState(() => _img = img);
          }),
    );
  }

  @override
  Widget build(BuildContext context) => _img == null
      ? const SizedBox.shrink()
      : RawImage(image: _img, fit: widget.fit, filterQuality: FilterQuality.medium);
}

/// Small gold crown.
class CrownPainter extends CustomPainter {
  const CrownPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(w * 0.08, h * 0.85)
      ..lineTo(w * 0.02, h * 0.25)
      ..lineTo(w * 0.3, h * 0.5)
      ..lineTo(w * 0.5, h * 0.05)
      ..lineTo(w * 0.7, h * 0.5)
      ..lineTo(w * 0.98, h * 0.25)
      ..lineTo(w * 0.92, h * 0.85)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF0A0), Color(0xFFFFC82C), Color(0xFFE08A12)],
        ).createShader(Offset.zero & s),
    );
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFFB06A0A),
    );
    for (final x in [0.02, 0.5, 0.98]) {
      canvas.drawCircle(
        Offset(w * x, h * (x == 0.5 ? 0.05 : 0.25)),
        w * 0.07,
        Paint()..color = const Color(0xFFFFE27A),
      );
    }
    canvas.drawCircle(Offset(w * 0.5, h * 0.62), w * 0.08, Paint()..color = const Color(0xFFE53935));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Round glossy green arrow used to cycle characters.
class ArrowButton extends StatelessWidget {
  const ArrowButton({super.key, required this.left, required this.onTap, this.size = 52, this.gold = false});
  final bool left;

  /// Yellow coin-style arrow (home stage) instead of the green one.
  final bool gold;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: left ? 'Previous character' : 'Next character',
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.2, -0.5),
          radius: 0.9,
          colors: gold
              ? const [Color(0xFFFFF3A0), Color(0xFFFFC928), Color(0xFFE08A0C)]
              : const [Color(0xFF9BD46A), Color(0xFF4F9A3C), Color(0xFF2F6E2A)],
          stops: const [0, 0.6, 1],
        ),
        border: Border.all(color: gold ? const Color(0xFFFFF6C4) : Colors.white.withValues(alpha: 0.55), width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), offset: const Offset(0, 4), blurRadius: 6)],
      ),
      child: Icon(
        left ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
        color: gold ? const Color(0xFF2E7D32) : Colors.white,
        size: size * 0.75,
        shadows: [
          Shadow(color: gold ? const Color(0xFFFFF6C4) : const Color(0xFF1E4D1C), offset: const Offset(0, 1.5)),
        ],
      ),
    ),
  );
}

/// The big yellow PLAY / Quick Game button.
class PlayButton extends StatelessWidget {
  const PlayButton({super.key, required this.onTap, required this.height});
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final h = height;
    final r = BorderRadius.circular(h * 0.5);
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Play quick game',
      child: SizedBox(
        height: h * 1.12,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Purple underside.
            Positioned(
              left: -h * 0.05,
              right: -h * 0.05,
              top: h * 0.07,
              height: h * 1.05,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(h * 0.55),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFB79BFF), Color(0xFF7A35EE), Color(0xFF5A0FD0)],
                  ),
                  border: Border.all(color: const Color(0xFFCDB8FF), width: 1.5),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
              ),
            ),
            // Golden face.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: h,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: r,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFE95A), Color(0xFFFFDC2E), Color(0xFFFFC81A), Color(0xFFF9B010)],
                    stops: [0, 0.35, 0.75, 1],
                  ),
                  border: Border.all(color: const Color(0xFFFFF6C4), width: 3),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: h,
              child: Sheen(radius: r, opacity: 0.3),
            ),
            // Laurels.
            Positioned(
              left: h * 0.24,
              top: h * 0.2,
              width: h * 0.48,
              height: h * 0.62,
              child: const CustomPaint(painter: LaurelPainter(color: Color(0xFFEBA91A))),
            ),
            Positioned(
              right: h * 0.2,
              top: h * 0.24,
              width: h * 0.48,
              height: h * 0.62,
              child: const CustomPaint(painter: LaurelPainter(flip: true, color: Color(0xFFEBA91A))),
            ),
            // Play triangle + labels.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: h,
              child: Row(
                children: [
                  SizedBox(width: h * 0.64),
                  SizedBox(
                    width: h * 0.6,
                    height: h * 0.6,
                    child: const CustomPaint(painter: _PlayTrianglePainter()),
                  ),
                  SizedBox(width: h * 0.1),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            'PLAY',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: h * 0.54,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFFD8201A),
                              height: 0.95,
                              letterSpacing: 1,
                              shadows: const [
                                Shadow(color: Color(0xFF6E0E08), offset: Offset(0, 2.5)),
                                Shadow(color: Color(0xFFFFF3B0), offset: Offset(0, -1)),
                              ],
                            ),
                          ),
                          SizedBox(height: h * 0.02),
                          _Ribbon(text: 'Quick Game', height: h * 0.3),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: h * 0.1),
                ],
              ),
            ),
            // Two dice popping out of the top-right.
            Positioned(
              right: h * 0.42,
              top: -h * 0.4,
              width: h * 0.7,
              height: h * 0.7,
              child: Transform.rotate(angle: -0.15, child: const CustomPaint(painter: DiePainter())),
            ),
            Positioned(
              right: h * 0.05,
              top: -h * 0.21,
              width: h * 0.64,
              height: h * 0.64,
              child: Transform.rotate(angle: 0.22, child: const CustomPaint(painter: DiePainter())),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayTrianglePainter extends CustomPainter {
  const _PlayTrianglePainter();
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(w * 0.18, h * 0.1)
      ..quadraticBezierTo(w * 0.1, h * 0.02, w * 0.1, h * 0.16)
      ..lineTo(w * 0.1, h * 0.84)
      ..quadraticBezierTo(w * 0.1, h * 0.98, w * 0.18, h * 0.9)
      ..lineTo(w * 0.92, h * 0.56)
      ..quadraticBezierTo(w * 1.0, h * 0.5, w * 0.92, h * 0.44)
      ..close();
    canvas.drawPath(
      p.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0xFF8E1A10).withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF6A4D), Color(0xFFE5261A), Color(0xFFB0160E)],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pastel mode card (Wi-Fi Play, Pass & Play, ...).
class ModeCard extends StatelessWidget {
  const ModeCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.edge,
    required this.art,
    required this.onTap,
    required this.height,
    this.artWidth = 0.66,
  });

  final String title;
  final String subtitle;
  final Widget icon;
  final List<Color> colors;
  final Color edge;
  final Widget art;

  /// Width of [art] as a fraction of the card height.
  final double artWidth;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final h = height;
    final r = BorderRadius.circular(h * 0.26);
    return Pressable(
      onTap: onTap,
      semanticLabel: title,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: toneSurfaces(colors),
          ),
          border: Border.all(color: toneRim(Colors.white.withValues(alpha: 0.9)), width: 2.5),
          boxShadow: [
            BoxShadow(color: toneSurface(edge), offset: const Offset(0, 5)),
            BoxShadow(color: Colors.black.withValues(alpha: 0.22), offset: const Offset(0, 9), blurRadius: 10),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            // Roomy tablet cards follow the mockup; phone cards are squarer,
            // so icon, art and text tighten up to avoid overlapping.
            final roomy = box.maxWidth > h * 2.4;
            final pad = h * (roomy ? 0.17 : 0.1);
            final iconW = h * (roomy ? 0.54 : 0.38);
            final textLeft = pad + iconW + h * (roomy ? 0.17 : 0.09);
            final artW = h * artWidth * (roomy ? 1 : 0.82);
            final artRight = h * (roomy ? 0.1 : 0.05);
            Widget line(String text, double size, FontWeight weight, Color color) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: Text(
                text,
                style: TextStyle(fontFamily: 'Nunito', fontSize: size, fontWeight: weight, color: color, height: 1.15),
              ),
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(right: artRight, bottom: h * 0.07, width: artW, height: h * 0.54, child: art),
                Positioned(left: pad, top: h * (roomy ? 0.16 : 0.2), width: iconW, height: iconW, child: icon),
                Positioned(
                  left: textLeft,
                  right: h * 0.08,
                  top: h * 0.1,
                  height: h * 0.32,
                  child: line(title, h * (roomy ? 0.265 : 0.225), FontWeight.w900, toneInk(const Color(0xFF141B33))),
                ),
                Positioned(
                  left: textLeft,
                  right: artRight + artW + h * 0.03,
                  top: h * 0.43,
                  height: h * 0.42,
                  child: line(subtitle, h * (roomy ? 0.165 : 0.135), FontWeight.w700, toneInk(const Color(0xFF2B3142))),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Icon filled with a vertical gradient.
class GradientIcon extends StatelessWidget {
  const GradientIcon(this.icon, {super.key, required this.colors, this.size = 24});
  final IconData icon;
  final List<Color> colors;
  final double size;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (r) =>
        LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(r),
    child: Icon(icon, size: size, color: Colors.white),
  );
}

class NavEntry {
  const NavEntry(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
}

/// Dark green pill bottom bar with a gold highlight on the active tab.
class HomeNavBar extends StatelessWidget {
  const HomeNavBar({super.key, required this.items, required this.height, this.active = 0});
  final List<NavEntry> items;
  final double height;
  final int active;

  @override
  Widget build(BuildContext context) {
    final h = height;
    final r = BorderRadius.circular(h * 0.45);
    const gold = [Color(0xFFFFF07A), Color(0xFFFFDB2E), Color(0xFFF7B91A)];
    return SizedBox(
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF2C7440), Color(0xFF1B5630), Color(0xFF103F24)],
                ),
                border: Border.all(color: const Color(0xFF86CFA6), width: 2),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.35), offset: const Offset(0, 6), blurRadius: 10),
                ],
              ),
            ),
          ),
          Positioned.fill(child: Sheen(radius: r, opacity: 0.1)),
          Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  flex: i == active ? 8 : 10,
                  child: Pressable(
                    onTap: items[i].onTap ?? () {},
                    semanticLabel: items[i].label,
                    child: i == active
                        ? Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(h * 0.32),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xFFE0A21A), Color(0xFFB0740E), Color(0xFF7E4C08)],
                              ),
                              border: Border.all(color: const Color(0xFFFFD84A), width: 3),
                              boxShadow: [
                                BoxShadow(color: const Color(0xFFFFD84A).withValues(alpha: 0.6), blurRadius: 12),
                              ],
                            ),
                            child: _navContent(items[i], h, gold),
                          )
                        : _navContent(items[i], h, gold),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _navContent(NavEntry e, double h, List<Color> gold) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      GradientIcon(e.icon, colors: gold, size: h * 0.44),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: h * 0.07),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(e.label, maxLines: 1, style: outlinedText(h * 0.225, shadow: const Color(0xFF173A1A))),
        ),
      ),
    ],
  );
}

/// Red ribbon banner with folded tails (used for "Quick Game").
class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.text, required this.height});
  final String text;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RibbonPainter(),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: height * 0.9),
      child: SizedBox(
        height: height,
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w900,
              fontSize: height * 0.66,
              color: Colors.white,
              height: 1,
              shadows: const [Shadow(color: Color(0xFF6E0E08), offset: Offset(0, 1.5))],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RibbonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final tail = h * 0.7;
    final dark = Paint()..color = const Color(0xFF8E1410);
    for (final d in [-1.0, 1.0]) {
      final x0 = d < 0 ? 0.0 : w;
      final p = Path()
        ..moveTo(x0 - d * tail * 0.2, h * 0.18)
        ..lineTo(x0 + d * tail * 0.45, h * 0.18)
        ..lineTo(x0 + d * tail * 0.15, h * 0.62)
        ..lineTo(x0 + d * tail * 0.45, h * 1.08)
        ..lineTo(x0 - d * tail * 0.2, h * 1.08)
        ..close();
      canvas.drawPath(p, dark);
    }
    final band = Path()
      ..moveTo(tail * 0.25, 0)
      ..quadraticBezierTo(w / 2, -h * 0.12, w - tail * 0.25, 0)
      ..lineTo(w - tail * 0.25, h * 0.9)
      ..quadraticBezierTo(w / 2, h * 0.78, tail * 0.25, h * 0.9)
      ..close();
    canvas.drawPath(
      band,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF2453A), Color(0xFFD02018), Color(0xFFA8160F)],
        ).createShader(Offset.zero & s),
    );
    canvas.drawPath(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFFB08A).withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Hanging wooden title sign with crown, leaves and a green back button.
class SignHeader extends StatelessWidget {
  const SignHeader({super.key, required this.k, required this.title, this.kicker});
  final double k;
  final String title;

  /// Optional smaller first line (e.g. "Play with" above "Computer").
  final String? kicker;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: (kicker == null ? 112 : 136) * k,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Ropes.
          Positioned(
            left: 0,
            right: 0,
            top: -40 * k,
            height: 70 * k,
            child: CustomPaint(painter: SignRopesPainter(k)),
          ),
          // Wooden sign.
          Positioned(
            left: 0,
            right: 0,
            top: 26 * k,
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  for (final side in [-1.0, 1.0])
                    Positioned(
                      left: side < 0 ? -36 * k : null,
                      right: side > 0 ? -36 * k : null,
                      top: 0,
                      bottom: 0,
                      width: 50 * k,
                      child: CustomPaint(painter: _LeafSprayPainter(right: side > 0)),
                    ),
                  Container(
                    padding: EdgeInsets.fromLTRB(30 * k, 8 * k, 30 * k, 10 * k),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22 * k),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFD08438), Color(0xFFB0621F), Color(0xFF8E4712)],
                      ),
                      border: Border.all(color: const Color(0xFF5A3214), width: 3 * k),
                      boxShadow: [
                        const BoxShadow(color: Color(0xFF4A2810), offset: Offset(0, 5)),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          offset: const Offset(0, 9),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (kicker != null) Text(kicker!, style: outlinedText(26 * k, shadow: const Color(0xFF4A2810))),
                        Text(
                          title,
                          style: outlinedText(kicker == null ? 35 * k : 36 * k, shadow: const Color(0xFF4A2810)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Crown.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Center(
              child: SizedBox(
                width: 52 * k,
                height: 36 * k,
                child: const CustomPaint(painter: CrownPainter()),
              ),
            ),
          ),
          // Back button.
          Positioned(
            left: 4 * k,
            top: 14 * k,
            child: Pressable(
              onTap: () => Navigator.of(context).maybePop(),
              tooltip: 'Back',
              semanticLabel: 'Back',
              child: Container(
                width: 54 * k,
                height: 54 * k,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF4FB548), Color(0xFF237A2C), Color(0xFF155A1E)],
                  ),
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.3), offset: const Offset(0, 4), blurRadius: 6),
                  ],
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                  size: 30 * k,
                  shadows: const [Shadow(color: Color(0xFF0E3A14), offset: Offset(0, 1.5))],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three glossy leaves fanning out from behind the wooden sign.
class _LeafSprayPainter extends CustomPainter {
  const _LeafSprayPainter({required this.right});
  final bool right;

  @override
  void paint(Canvas canvas, Size s) {
    if (!right) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    final len = s.width * 0.92;
    for (final (angle, scale) in const [(-0.75, 0.85), (0.7, 0.85), (-0.02, 1.0)]) {
      final l = len * scale, w = l * 0.27;
      canvas.save();
      canvas.translate(s.width * 0.1, s.height / 2);
      canvas.rotate(angle);
      final leaf = Path()
        ..moveTo(0, 0)
        ..cubicTo(l * 0.25, -w * 1.3, l * 0.7, -w, l, 0)
        ..cubicTo(l * 0.7, w, l * 0.25, w * 1.3, 0, 0);
      canvas.drawPath(
        leaf,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA6E03A), Color(0xFF4FAE1E), Color(0xFF2B7E16)],
          ).createShader(leaf.getBounds()),
      );
      canvas.drawLine(
        Offset.zero,
        Offset(l * 0.88, 0),
        Paint()
          ..color = const Color(0xFFD6F58A).withValues(alpha: 0.8)
          ..strokeWidth = w * 0.09,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _LeafSprayPainter old) => old.right != right;
}

class SignRopesPainter extends CustomPainter {
  const SignRopesPainter(this.k);
  final double k;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0xFF8A6A42)
      ..strokeWidth = 4 * k
      ..strokeCap = StrokeCap.round;
    for (final dx in [-95.0, 95.0]) {
      final x = s.width / 2 + dx * k;
      canvas.drawLine(Offset(x + dx * 0.1 * k, 0), Offset(x, s.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant SignRopesPainter old) => old.k != k;
}

/// Garden page with a hanging title sign over one framed, scrolling panel.
/// Tablets are laid out in the 1091 x 1441 mockup's proportions; phones use a
/// 390-wide column.
class SignPanelPage extends StatelessWidget {
  const SignPanelPage({
    super.key,
    required this.title,
    required this.builder,
    this.kicker,
    this.footer,
    this.panelWidth = 978,
  });
  final String title;
  final String? kicker;

  /// Tablet panel width in mockup pixels.
  final double panelWidth;

  /// Panel content. `k` is the layout unit and `spare` the tablet height left
  /// over beyond the mockup's proportions.
  final Widget Function(BuildContext context, double k, bool wide, double spare) builder;

  /// Pinned below the scrolling content.
  final Widget Function(double k)? footer;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    // Sized from the window, not the body, so the keyboard never rescales it.
    final screen = MediaQuery.sizeOf(context);
    final wide = screen.width / screen.height > 0.62;
    final s = math.min(screen.width / 1091, screen.height / 1441);
    final k = wide ? 1.45 * s : (math.min(screen.width, 480.0) / 390).clamp(0.75, 1.3).toDouble();
    final width = wide ? panelWidth * s : math.min(screen.width, 480.0) - 20 * k;
    final spare = wide ? math.max(0.0, screen.height - 1441 * s) : 0.0;
    final radius = Radius.circular((wide ? 26 : 28) * k);
    final side = (wide ? (panelWidth > 1000 ? 13 : 22) : 11) * k;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: toneBackdrop(const Color(0xFF6DB83F)),
        body: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/home_bg.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
                color: toneImageTint,
                colorBlendMode: BlendMode.srcATop,
              ),
            ),
            Positioned.fill(
              child: Column(
                children: [
                  SizedBox(height: wide ? 20 * s : pad.top + 2 * k),
                  SizedBox(
                    width: wide ? 730 * s : width,
                    child: SignHeader(k: wide ? k * (kicker == null ? 0.9 : 0.84) : k, kicker: kicker, title: title),
                  ),
                  Expanded(
                    child: Container(
                      width: width,
                      margin: EdgeInsets.only(bottom: math.max(pad.bottom, wide ? 24 * s : 10 * k)),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.all(radius),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            toneSurface(const Color(0xF2B9DAFB)),
                            toneSurface(const Color(0xF2D3E8F8)),
                            toneSurface(const Color(0xF2BFDDF8)),
                          ],
                        ),
                        border: Border.all(color: toneRim(Colors.white), width: 3 * k),
                        boxShadow: [
                          BoxShadow(color: toneSurface(const Color(0xFF6FA6DC)), offset: Offset(0, 3 * k)),
                          BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 14),
                        ],
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.vertical(
                                top: radius,
                                bottom: footer == null ? radius : Radius.zero,
                              ),
                              child: SingleChildScrollView(
                                padding: EdgeInsets.fromLTRB(side, 8 * k, side, 8 * k),
                                child: builder(context, k, wide, spare),
                              ),
                            ),
                          ),
                          if (footer != null)
                            Padding(padding: EdgeInsets.fromLTRB(14 * k, 4 * k, 14 * k, 13 * k), child: footer!(k)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pill-shaped segmented control; the selected segment is solid green with a
/// gold rim and a tick.
class SegmentedPill<T> extends StatelessWidget {
  const SegmentedPill({
    super.key,
    required this.k,
    required this.height,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.rim = true,
  });
  final double k;
  final double height;

  /// Gold rim around the selected segment.
  final bool rim;
  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final h = height;
    final font = h * 0.46;
    final current = values.indexOf(selected);
    return Container(
      height: h,
      padding: EdgeInsets.all(1.5 * k),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(h / 2),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            toneSurface(const Color(0xFFE2F7E4)),
            toneSurface(Colors.white),
            toneSurface(const Color(0xFFDDF5DF)),
          ],
        ),
        border: Border.all(color: toneRim(const Color(0xFFB4DFC0)), width: 2.5 * k),
        boxShadow: [BoxShadow(color: toneSurface(const Color(0xFF8CC4A4)), offset: Offset(0, 2 * k))],
      ),
      child: Row(
        children: [
          for (var i = 0; i < values.length; i++) ...[
            // Hairline between two unselected neighbours.
            if (i > 0)
              Container(
                width: 1.2 * k,
                margin: EdgeInsets.symmetric(vertical: h * 0.12),
                color: i != current && i - 1 != current ? toneRim(const Color(0xFFB4DFC0)) : Colors.transparent,
              ),
            Expanded(
              child: Semantics(
                button: true,
                selected: i == current,
                label: labels[i],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(values[i]),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: i == current
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(h / 2),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF2FA52C), Color(0xFF0E7A12), Color(0xFF07600C)],
                            ),
                            border: rim ? Border.all(color: const Color(0xFFFFD21E), width: 2.2 * k) : null,
                          )
                        : null,
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (i == current) ...[
                            Icon(Icons.check_rounded, color: Colors.white, size: font * 1.25),
                            SizedBox(width: 4 * k),
                          ],
                          Text(
                            labels[i],
                            style: i == current
                                ? outlinedText(font, shadow: const Color(0xFF0E4A16))
                                : TextStyle(
                                    fontFamily: 'Nunito',
                                    fontWeight: FontWeight.w900,
                                    fontSize: font,
                                    color: toneInk(const Color(0xFF13801C)),
                                    height: 1.05,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Cream card with a thick white rim used on record and profile pages.
BoxDecoration creamPanel(double k) => BoxDecoration(
  borderRadius: BorderRadius.circular(30 * k),
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      toneSurface(const Color(0xFFFBE8CE)),
      toneSurface(const Color(0xFFFFF3E2)),
      toneSurface(const Color(0xFFFDEDD6)),
    ],
    stops: [0, 0.3, 1],
  ),
  border: Border.all(color: toneRim(const Color(0xFFFFFCF4)), width: 5 * k),
  boxShadow: [
    BoxShadow(color: toneSurface(const Color(0xFFC9A878)), offset: Offset(0, 4 * k)),
    BoxShadow(color: Colors.black.withValues(alpha: 0.2), offset: Offset(0, 7 * k), blurRadius: 8 * k),
  ],
);

/// Garden page whose title sign, hero art and cards scroll together, and fill
/// at least the whole screen. Tablets follow the 1091 x 1441 mockups; phones
/// use a 390-wide column.
class SignScrollPage extends StatelessWidget {
  const SignScrollPage({super.key, required this.title, required this.builder, this.cornerBushes = false});
  final String title;

  /// Everything below the sign. Its height is bounded, so it may use [Expanded].
  final Widget Function(BuildContext context, double k, bool wide) builder;
  final bool cornerBushes;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    // Sized from the window, not the body, so the keyboard never rescales it.
    final screen = MediaQuery.sizeOf(context);
    final wide = screen.width / screen.height > 0.62;
    final s = math.min(screen.width / 1091, screen.height / 1441);
    final k = wide ? 1.45 * s : (math.min(screen.width, 480.0) / 390).clamp(0.75, 1.3).toDouble();
    final width = wide ? 1052 * s : math.min(screen.width, 480.0) - 16 * k;
    final bush = (wide ? 122 : 84) * k;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: toneBackdrop(const Color(0xFF6DB83F)),
        body: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/home_bg.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
                color: toneImageTint,
                colorBlendMode: BlendMode.srcATop,
              ),
            ),
            Positioned.fill(
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: screen.height, minWidth: screen.width),
                  child: IntrinsicHeight(
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        // Padding, unlike a fixed width, is honoured by intrinsic sizing.
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: (screen.width - width) / 2),
                          child: Column(
                            children: [
                              SizedBox(height: wide ? 20 * s : pad.top + 2 * k),
                              // Long titles shrink on phones to clear the back button.
                              SignHeader(k: wide ? k * 0.9 : (title.length > 9 ? k * 0.86 : k), title: title),
                              Expanded(child: builder(context, k, wide)),
                              SizedBox(height: wide ? 0 : pad.bottom),
                            ],
                          ),
                        ),
                        if (cornerBushes)
                          for (final right in [false, true])
                            Positioned(
                              left: right ? null : 0,
                              right: right ? 0 : null,
                              bottom: 0,
                              width: bush,
                              height: bush * 0.95,
                              child: IgnorePointer(
                                child: CustomPaint(painter: CornerBushPainter(flip: right)),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
