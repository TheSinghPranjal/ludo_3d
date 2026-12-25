import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../core/settings/app_settings.dart';
import '../../game/domain/rules/ludo_rules.dart';
import '../../game/rendering/ludo_board_renderer.dart';
import '../../home/presentation/widgets/home_art.dart';
import '../../home/presentation/widgets/home_components.dart';

Color get _ink => toneInk(const Color(0xFF11115A));
const _leaf = Color(0xFF13801C);
Color get _green => toneInk(_leaf);

TextStyle _text(double size, {FontWeight weight = FontWeight.w900, Color? color}) =>
    TextStyle(fontFamily: 'Nunito', fontWeight: weight, fontSize: size, color: color ?? _ink, height: 1.15);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return SignPanelPage(
      title: 'Settings',
      panelWidth: 1010,
      builder: (context, k, wide, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Section(
            k: k,
            title: 'Sound',
            icon: Icons.volume_up_rounded,
            ribbon: const Color(0xFFF0134E),
            colors: const [Color(0xFFFFF6EF), Color(0xFFFFEBDD)],
            edge: const Color(0xFFDDB49A),
            children: [
              _SliderRow(
                k: k,
                icon: Icons.music_note_rounded,
                tint: const Color(0xFFEE2B3B),
                label: 'Music volume',
                labelWidth: 112 * k,
                value: s.musicVolume,
                describe: (v) => '${(v * 100).round()}%',
                divisions: 20,
                onChanged: (v) => n.update((x) => x.copyWith(musicVolume: v)),
              ),
              _SliderRow(
                k: k,
                icon: Icons.volume_up_rounded,
                tint: const Color(0xFFEE2B3B),
                label: 'Sound effects',
                labelWidth: 112 * k,
                value: s.sfxVolume,
                describe: (v) => '${(v * 100).round()}%',
                divisions: 20,
                onChanged: (v) => n.update((x) => x.copyWith(sfxVolume: v)),
              ),
              _ToggleRow(
                k: k,
                icon: Icons.vibration_rounded,
                tint: const Color(0xFFEE2B3B),
                label: 'Vibration',
                value: s.vibration,
                onChanged: (v) => n.update((x) => x.copyWith(vibration: v)),
              ),
            ],
          ),
          _Section(
            k: k,
            title: 'Graphics & Animation',
            icon: Icons.desktop_windows_rounded,
            ribbon: const Color(0xFF0B5FE8),
            colors: const [Color(0xFFDDEBFF), Color(0xFFC6DDFB)],
            edge: const Color(0xFF6FA0E4),
            children: [
              _ChoiceRow<ThemeMode>(
                k: k,
                wide: wide,
                icon: Icons.dark_mode_rounded,
                label: 'Appearance',
                values: const [ThemeMode.light, ThemeMode.dark, ThemeMode.system],
                labels: const ['Light', 'Dark', 'System'],
                selected: s.themeMode,
                onChanged: (v) => n.update((x) => x.copyWith(themeMode: v)),
              ),
              _ChoiceRow<GraphicsQuality>(
                k: k,
                wide: wide,
                icon: Icons.image_rounded,
                label: 'Graphics quality',
                hint: 'Low keeps the board readable with fewer decorations and simpler models.',
                values: const [GraphicsQuality.low, GraphicsQuality.medium, GraphicsQuality.high],
                labels: const ['Low', 'Medium', 'High'],
                selected: s.quality,
                onChanged: (v) => n.update((x) => x.copyWith(quality: v)),
              ),
              _ChoiceRow<double>(
                k: k,
                wide: wide,
                icon: Icons.movie_creation_rounded,
                label: 'Animation speed',
                values: const [0.7, 1.0, 1.6],
                labels: const ['Relaxed', 'Normal', 'Fast'],
                selected: s.animationSpeed,
                onChanged: (v) => n.update((x) => x.copyWith(animationSpeed: v)),
              ),
              _SliderRow(
                k: k,
                icon: Icons.search_rounded,
                tint: toneInk(const Color(0xFF1140B8)),
                label: 'Default camera zoom',
                labelWidth: (wide ? 190 : 112) * k,
                min: 0.85,
                max: 1.6,
                divisions: 15,
                value: s.cameraZoom,
                describe: (v) => '${v.toStringAsFixed(2)}×',
                onChanged: (v) => n.update((x) => x.copyWith(cameraZoom: v)),
              ),
              _ToggleRow(
                k: k,
                icon: Icons.open_with_rounded,
                tint: toneInk(const Color(0xFF1140B8)),
                label: 'Auto-move when only one move',
                value: s.autoMoveSingleOption,
                onChanged: (v) => n.update((x) => x.copyWith(autoMoveSingleOption: v)),
              ),
            ],
          ),
          _Section(
            k: k,
            title: 'Rules',
            icon: Icons.menu_book_rounded,
            ribbon: const Color(0xFFD9820A),
            colors: const [Color(0xFFFFF4D2), Color(0xFFFFEBBE)],
            edge: const Color(0xFFDDB04E),
            dividers: false,
            children: [
              Center(
                child: SizedBox(
                  width: wide ? 400 * k : null,
                  child: SegmentedPill<RulesPreset>(
                    k: k,
                    height: 38 * k,
                    values: const [RulesPreset.classic, RulesPreset.indianClassic, RulesPreset.custom],
                    labels: const ['Classic', 'Indian', 'Custom'],
                    selected: s.rulesPreset,
                    onChanged: (v) => n.update((x) => x.copyWith(rulesPreset: v)),
                  ),
                ),
              ),
              Container(
                margin: EdgeInsets.only(top: 7 * k, bottom: 5 * k),
                padding: EdgeInsets.symmetric(horizontal: 10 * k, vertical: 6 * k),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14 * k),
                  gradient: LinearGradient(
                    colors: [toneSurface(const Color(0xFFFFE6B4)), toneSurface(const Color(0xFFFFF1D2))],
                  ),
                  border: Border.all(color: toneRim(const Color(0xFFF2D292)), width: 1.2 * k),
                ),
                child: s.rulesPreset == RulesPreset.custom
                    ? _customRules(k, wide, s.customRules, (r) => n.update((x) => x.copyWith(customRules: r)))
                    : _rulesSummary(k, s.rules.describe()),
              ),
            ],
          ),
          _Section(
            k: k,
            title: 'Pass & Play',
            icon: Icons.groups_rounded,
            ribbon: const Color(0xFF7A1FD8),
            colors: const [Color(0xFFEFE7FF), Color(0xFFDFD2FC)],
            edge: const Color(0xFFA98BE4),
            children: [
              _ToggleRow(
                k: k,
                icon: Icons.shield_rounded,
                tint: const Color(0xFF6A22CC),
                label: 'Privacy screen between turns',
                value: s.passPlayPrivacy,
                onChanged: (v) => n.update((x) => x.copyWith(passPlayPrivacy: v)),
              ),
            ],
          ),
          _Section(
            k: k,
            title: 'Language, Privacy & Account',
            icon: Icons.settings_rounded,
            ribbon: const Color(0xFF079393),
            colors: const [Color(0xFFE9F6FC), Color(0xFFD5ECF6)],
            edge: const Color(0xFF7CC0CC),
            dividers: false,
            children: [_links(context, k, wide)],
          ),
        ],
      ),
    );
  }

  Widget _rulesSummary(double k, List<String> lines) => IntrinsicHeight(
    child: Row(
      children: [
        Expanded(
          flex: 2,
          child: Center(
            child: SizedBox(width: 132 * k, height: 122 * k, child: const _RulesArt()),
          ),
        ),
        Container(
          width: 1.2 * k,
          margin: EdgeInsets.symmetric(horizontal: 10 * k, vertical: 2 * k),
          color: const Color(0xFFD9A85A),
        ),
        Expanded(
          flex: 3,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in lines)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 0.6 * k),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 7 * k,
                        height: 7 * k,
                        margin: EdgeInsets.only(top: 4.5 * k, right: 8 * k),
                        decoration: BoxDecoration(shape: BoxShape.circle, color: _green),
                      ),
                      Expanded(
                        child: Text(line, style: _text(13 * k, weight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _customRules(double k, bool wide, LudoRules r, ValueChanged<LudoRules> set) {
    final toggles = <(String, bool, LudoRules Function(bool))>[
      ('Six required to release', r.sixRequiredToRelease, (v) => r.copyWith(sixRequiredToRelease: v)),
      ('Extra roll after six', r.extraRollOnSix, (v) => r.copyWith(extraRollOnSix: v)),
      ('Extra roll after capture', r.extraRollOnCapture, (v) => r.copyWith(extraRollOnCapture: v)),
      ('Extra roll on reaching home', r.extraRollOnFinish, (v) => r.copyWith(extraRollOnFinish: v)),
      ('Three sixes forfeit turn', r.threeSixesForfeit, (v) => r.copyWith(threeSixesForfeit: v)),
      ('Safe squares', r.safeSquaresEnabled, (v) => r.copyWith(safeSquaresEnabled: v)),
      ('Exact roll to finish', r.exactFinish, (v) => r.copyWith(exactFinish: v)),
      ('Own tokens may share a square', r.friendlyStacking, (v) => r.copyWith(friendlyStacking: v)),
      ('Blockades', r.blockades, (v) => r.copyWith(blockades: v)),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final gap = 22 * k;
        final w = wide ? (box.maxWidth - gap) / 2 - 0.01 : box.maxWidth;
        return Wrap(
          spacing: gap,
          children: [
            for (final (label, value, change) in toggles)
              SizedBox(
                width: w,
                child: _ToggleRow(k: k, compact: true, label: label, value: value, onChanged: (v) => set(change(v))),
              ),
          ],
        );
      },
    );
  }

  Widget _links(BuildContext context, double k, bool wide) {
    final links = [
      _LinkButton(
        k: k,
        icon: Icons.language_rounded,
        label: 'Language',
        onTap: () => _info(
          context,
          title: 'Language',
          value: 'English',
          text: 'More languages will be added with localisation files.',
        ),
      ),
      _LinkButton(
        k: k,
        icon: Icons.verified_user_rounded,
        label: 'Privacy',
        onTap: () => _info(
          context,
          title: 'Privacy',
          text: 'Off by default. This version sends no analytics.',
          extra: Consumer(
            builder: (context, ref, _) => _ToggleRow(
              k: 1,
              compact: true,
              label: 'Share anonymous gameplay analytics',
              value: ref.watch(settingsProvider).analyticsOptIn,
              onChanged: (v) => ref.read(settingsProvider.notifier).update((x) => x.copyWith(analyticsOptIn: v)),
            ),
          ),
        ),
      ),
      _LinkButton(
        k: k,
        icon: Icons.person_rounded,
        label: 'Account',
        onTap: () => _info(
          context,
          title: 'Account',
          value: 'Guest',
          text: 'No account needed. Wi-Fi Play uses your name and character from Profile.',
        ),
      ),
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: 6 * k),
      child: wide
          ? Row(
              children: [
                for (final (i, l) in links.indexed) ...[if (i > 0) SizedBox(width: 14 * k), Expanded(child: l)],
              ],
            )
          : Column(
              children: [
                for (final (i, l) in links.indexed) ...[if (i > 0) SizedBox(height: 8 * k), l],
              ],
            ),
    );
  }

  Future<void> _info(
    BuildContext context, {
    required String title,
    String? value,
    required String text,
    Widget? extra,
  }) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: _text(24)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (value != null) ...[Text(value, style: _text(18, color: _green)), const SizedBox(height: 6)],
          ?extra,
          Text(text, style: _text(14, weight: FontWeight.w700)),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
    ),
  );
}

/// Tinted card with a slanted title ribbon over its top-left corner.
class _Section extends StatelessWidget {
  const _Section({
    required this.k,
    required this.title,
    required this.icon,
    required this.ribbon,
    required this.colors,
    required this.edge,
    required this.children,
    this.dividers = true,
  });
  final double k;
  final String title;
  final IconData icon;
  final Color ribbon;
  final List<Color> colors;
  final Color edge;
  final List<Widget> children;
  final bool dividers;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 9 * k),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          margin: EdgeInsets.only(top: 15 * k),
          padding: EdgeInsets.fromLTRB(13 * k, 23 * k, 13 * k, 3 * k),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18 * k),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: toneSurfaces(colors),
            ),
            border: Border.all(color: toneRim(Colors.white), width: 2.2 * k),
            boxShadow: [BoxShadow(color: toneSurface(edge), offset: Offset(0, 2.5 * k))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0 && dividers) Container(height: 1.2 * k, color: edge.withValues(alpha: 0.45)),
                c,
              ],
            ],
          ),
        ),
        Positioned(
          left: -3 * k,
          top: 0,
          height: 35 * k,
          child: CustomPaint(
            painter: _RibbonPainter(ribbon),
            child: Padding(
              padding: EdgeInsets.only(left: 18 * k, right: 38 * k),
              child: Row(
                children: [
                  Icon(icon, color: Colors.white, size: 24 * k),
                  SizedBox(width: 13 * k),
                  Text(title, style: outlinedText(19 * k, shadow: Color.lerp(ribbon, Colors.black, 0.5)!)),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, r = h * 0.36, slant = h * 0.42;
    final p = Path()
      ..moveTo(r, 0)
      ..lineTo(w - r * 0.4, 0)
      ..quadraticBezierTo(w, 0, w - slant * 0.14, h * 0.16)
      ..lineTo(w - slant, h * 0.84)
      ..quadraticBezierTo(w - slant * 1.15, h, w - slant * 1.7, h)
      ..lineTo(r * 0.8, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
    canvas.drawPath(p.shift(Offset(0, h * 0.07)), Paint()..color = Color.lerp(color, Colors.black, 0.35)!);
    canvas.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, 0.18)!, color, Color.lerp(color, Colors.black, 0.12)!],
        ).createShader(Offset.zero & s),
    );
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.045
        ..color = Colors.white.withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(covariant _RibbonPainter old) => old.color != color;
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.k,
    required this.icon,
    required this.tint,
    required this.label,
    required this.labelWidth,
    required this.value,
    required this.divisions,
    required this.describe,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
  });
  final double k;
  final IconData icon;
  final Color tint;
  final String label;
  final double labelWidth;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String Function(double) describe;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 39 * k,
    child: Row(
      children: [
        Icon(icon, color: toneInk(tint), size: 28 * k),
        SizedBox(width: 13 * k),
        SizedBox(
          width: labelWidth,
          child: Text(label, style: _text(15.5 * k)),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              trackHeight: 10 * k,
              activeTrackColor: _leaf,
              inactiveTrackColor: toneInk(const Color(0x40505A6A)),
              trackShape: const RoundedRectSliderTrackShape(),
              tickMarkShape: SliderTickMarkShape.noTickMark,
              overlayShape: RoundSliderOverlayShape(overlayRadius: 16 * k),
              overlayColor: const Color(0x33FFC21E),
              thumbShape: _GoldThumb(11.5 * k),
              valueIndicatorColor: _leaf,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              label: describe(value),
              semanticFormatterCallback: describe,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    ),
  );
}

class _GoldThumb extends SliderComponentShape {
  const _GoldThumb(this.radius);
  final double radius;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => Size.fromRadius(radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final c = context.canvas;
    c.drawCircle(center.translate(0, radius * 0.16), radius, Paint()..color = const Color(0xFFB86E08));
    c.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.45),
          colors: [Color(0xFFFFF0A0), Color(0xFFFFC81E), Color(0xFFF09A0A)],
          stops: [0, 0.5, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }
}

/// Label with a green switch; the whole row is tappable.
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.k,
    required this.label,
    required this.value,
    required this.onChanged,
    this.icon,
    this.tint = _leaf,
    this.compact = false,
  });
  final double k;
  final IconData? icon;
  final Color tint;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final h = (compact ? 22 : 33) * k;
    return Semantics(
      toggled: value,
      label: label,
      excludeSemantics: true,
      onTap: () => onChanged(!value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: (compact ? 28 : 39) * k),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, color: toneInk(tint), size: 28 * k), SizedBox(width: 13 * k)],
              Expanded(child: Text(label, style: _text((compact ? 13 : 15.5) * k))),
              SizedBox(width: 8 * k),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: h * 1.86,
                height: h,
                padding: EdgeInsets.all(h * 0.12),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(h / 2),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: value
                        ? const [Color(0xFF0B6A14), Color(0xFF1C9A26)]
                        : const [Color(0xFF98A2AE), Color(0xFFB8C0CA)],
                  ),
                ),
                child: Container(
                  width: h * 0.76,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [BoxShadow(color: Color(0x50000000), offset: Offset(0, 1.5), blurRadius: 2)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label with a segmented control: beside it on tablets, below it on phones.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.k,
    required this.wide,
    required this.icon,
    required this.label,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.hint,
  });
  final double k;
  final bool wide;
  final IconData icon;
  final String label;
  final String? hint;
  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final title = Row(
      children: [
        Icon(icon, color: toneInk(const Color(0xFF1140B8)), size: 30 * k),
        SizedBox(width: 11 * k),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _text(15.5 * k)),
              if (hint != null)
                Text(
                  hint!,
                  style: _text(11 * k, weight: FontWeight.w700, color: toneInk(const Color(0xFF3A4468))),
                ),
            ],
          ),
        ),
      ],
    );
    final pill = SegmentedPill<T>(
      k: k,
      height: 35 * k,
      rim: false,
      values: values,
      labels: labels,
      selected: selected,
      onChanged: onChanged,
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5 * k),
      child: wide
          ? Row(
              children: [
                Expanded(child: title),
                SizedBox(width: 14 * k),
                SizedBox(width: 285 * k, child: pill),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                SizedBox(height: 6 * k),
                pill,
              ],
            ),
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.k, required this.icon, required this.label, required this.onTap});
  final double k;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 41 * k,
      padding: EdgeInsets.symmetric(horizontal: 16 * k),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(21 * k),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [toneSurface(Colors.white), toneSurface(const Color(0xFFE6F6F4))],
        ),
        border: Border.all(color: toneRim(Colors.white), width: 1.5 * k),
        boxShadow: [BoxShadow(color: toneSurface(const Color(0xFF7CBCC0)), offset: Offset(0, 2 * k))],
      ),
      child: Row(
        children: [
          Icon(icon, color: _green, size: 25 * k),
          SizedBox(width: 12 * k),
          Expanded(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _text(15.5 * k)),
          ),
          Icon(Icons.chevron_right_rounded, color: _green, size: 27 * k),
        ],
      ),
    ),
  );
}

/// Pawns on a gold tray with a die behind them.
class _RulesArt extends StatelessWidget {
  const _RulesArt();

  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox(
      width: 132,
      height: 122,
      child: Stack(
        children: [
          Positioned(
            left: 34,
            top: 0,
            width: 68,
            height: 68,
            child: Transform.rotate(angle: 0.1, child: const CustomPaint(painter: DiePainter())),
          ),
          const Positioned(
            left: 0,
            right: 0,
            top: 32,
            height: 90,
            child: CustomPaint(
              painter: PawnsPainter(
                colors: [Color(0xFFE5202A), Color(0xFF1D6BEE), Color(0xFFFFC21E), Color(0xFF1FA23A)],
                baseColor: Color(0xFFF2B32A),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
