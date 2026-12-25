import 'package:flutter/material.dart';

/// Dark appearance for the hand-painted UI.
///
/// Every screen is drawn with fixed light colours. In light mode the functions
/// below return those colours untouched; in dark mode they map them to night
/// shades of the same hue. [ToneScope] keeps the flag in step with the app's
/// theme and rebuilds the tree when it changes.
bool _dark = false;

bool get isDarkTone => _dark;

const _rimDark = Color(0xFF55627F);

/// Card, panel and field backgrounds.
Color toneSurface(Color c) => surfaceFor(c, dark: _dark);

List<Color> toneSurfaces(List<Color> colors) => _dark ? [for (final c in colors) toneSurface(c)] : colors;

/// Text and icons that sit on a toned surface.
Color toneInk(Color c) => inkFor(c, dark: _dark);

/// Outlines around toned surfaces.
Color toneRim(Color c) => rimFor(c, dark: _dark);

/// Page colour behind background art.
Color toneBackdrop(Color c) => _dark ? const Color(0xFF142018) : c;

/// Tint for background art; null leaves the image as it is. Use it with
/// [BlendMode.srcATop].
Color? get toneImageTint => _dark ? const Color(0x990A1230) : null;

Color surfaceFor(Color c, {required bool dark}) {
  if (!dark) return c;
  final h = HSLColor.fromColor(c);
  if (h.lightness <= 0.5) return c;
  final t = (h.lightness - 0.5) * 2;
  return _shade(h, 0.09 + 0.13 * t * t, 0.32);
}

Color inkFor(Color c, {required bool dark}) {
  if (!dark) return c;
  final h = HSLColor.fromColor(c);
  if (h.lightness >= 0.6) return c;
  return _shade(h, 0.98 - 0.6 * h.lightness, 0.7);
}

Color rimFor(Color c, {required bool dark}) => dark ? _rimDark.withValues(alpha: c.a) : c;

Color _shade(HSLColor h, double lightness, double maxSaturation) {
  final gray = h.saturation < 0.05;
  return HSLColor.fromAHSL(
    h.alpha,
    gray ? 222 : h.hue,
    gray ? 0.16 : h.saturation.clamp(0.0, maxSaturation),
    lightness,
  ).toColor();
}

/// Placed above the navigator. Changing [dark] recolours every open screen,
/// dialog and sheet at once; their state (a running match included) is kept.
class ToneScope extends StatefulWidget {
  const ToneScope({super.key, required this.dark, required this.child});
  final bool dark;
  final Widget child;

  @override
  State<ToneScope> createState() => _ToneScopeState();
}

class _ToneScopeState extends State<ToneScope> {
  @override
  void initState() {
    super.initState();
    _dark = widget.dark;
  }

  @override
  void didUpdateWidget(ToneScope old) {
    super.didUpdateWidget(old);
    if (widget.dark == _dark) return;
    _dark = widget.dark;
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  void dispose() {
    _dark = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
