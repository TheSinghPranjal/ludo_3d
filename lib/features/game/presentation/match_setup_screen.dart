import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';
import '../../characters/domain/character_catalog.dart';
import '../../customization/domain/board_themes.dart';
import '../../customization/presentation/theme_thumbnail.dart';
import '../application/match_config.dart';
import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';
import '../domain/rules/ludo_rules.dart';
import '../rendering/preview_scene.dart';
import '../../home/presentation/widgets/home_components.dart';
import 'game_screen.dart';

class _SeatDraft {
  _SeatDraft({required this.name, required this.characterId, required this.controller});
  String name;
  String characterId;
  SeatController controller;
}

/// Player count, characters, team colours, human/AI and difficulty.
class MatchSetupScreen extends ConsumerStatefulWidget {
  const MatchSetupScreen({super.key, required this.mode});
  final MatchMode mode;

  @override
  ConsumerState<MatchSetupScreen> createState() => _MatchSetupScreenState();
}

class _MatchSetupScreenState extends ConsumerState<MatchSetupScreen> {
  int _players = 4;
  AiDifficulty _difficulty = AiDifficulty.medium;
  late RulesPreset _preset;
  late String _themeId;
  int _humanSeat = 0; // which colour the main player takes (vs computer)
  final Map<PlayerColor, _SeatDraft> _drafts = {};

  static const _defaultChars = ['panda', 'fox', 'lion', 'penguin'];

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider);
    _preset = s.rulesPreset;
    _themeId = s.boardThemeId;
    final pool = [s.characterId, ..._defaultChars.where((c) => c != s.characterId)];
    for (var i = 0; i < 4; i++) {
      final color = PlayerColor.values[i];
      final human = widget.mode == MatchMode.passAndPlay || i == 0;
      _drafts[color] = _SeatDraft(
        name: widget.mode == MatchMode.passAndPlay
            ? (i == 0 ? s.playerName : 'Player ${i + 1}')
            : (i == 0 ? s.playerName : '${CharacterCatalog.byId(pool[i]).name} AI'),
        characterId: pool[i],
        controller: human ? SeatController.human : SeatController.ai,
      );
    }
  }

  List<PlayerColor> get _colors => MatchConfig.colorsFor(_players);

  MatchConfig _buildConfig() {
    final settings = ref.read(settingsProvider);
    final colors = _colors;
    final seats = <PlayerSeat>[];
    for (var i = 0; i < colors.length; i++) {
      final c = colors[i];
      final d = _drafts[PlayerColor.values[i]]!;
      var controller = d.controller;
      var name = d.name.trim().isEmpty ? c.label : d.name.trim();
      if (widget.mode == MatchMode.vsComputer) {
        controller = i == _humanSeat ? SeatController.human : SeatController.ai;
        name = controller == SeatController.human
            ? settings.playerName
            : '${CharacterCatalog.byId(d.characterId).name} AI';
      }
      seats.add(
        PlayerSeat(color: c, name: name, controller: controller, characterId: d.characterId, difficulty: _difficulty),
      );
    }
    return MatchConfig(
      mode: widget.mode,
      seats: seats,
      rules: LudoRules.forPreset(_preset, custom: settings.customRules),
      themeId: _themeId,
      diceSkinId: settings.diceSkinId,
    );
  }

  Future<void> _pickCharacter(int seatIndex) async {
    final draft = _drafts[PlayerColor.values[seatIndex]]!;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Choose a character', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  for (final c in CharacterCatalog.all)
                    InkWell(
                      onTap: () => Navigator.pop(context, c.id),
                      borderRadius: BorderRadius.circular(16),
                      child: Column(
                        children: [
                          CharacterAvatar(
                            characterId: c.id,
                            color: Color(_colors[seatIndex].argb),
                            size: 56,
                            active: c.id == draft.characterId,
                          ),
                          Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) setState(() => draft.characterId = picked);
  }

  void _start() {
    ref.read(localStoreProvider).clearSavedMatch();
    // Built once: the route may rebuild after this screen is gone.
    final game = GameScreen(config: _buildConfig());
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => game));
  }

  @override
  Widget build(BuildContext context) {
    final vsAi = widget.mode == MatchMode.vsComputer;
    return SignPanelPage(
      kicker: vsAi ? 'Play with' : null,
      title: vsAi ? 'Computer' : 'Pass & Play',
      builder: (context, k, wide, spare) => _content(k, wide, spare),
      footer: (k) => _StartButton(k: k, onTap: _start),
    );
  }

  Widget _content(double k, bool wide, double spare) {
    final vsAi = widget.mode == MatchMode.vsComputer;
    final settings = ref.watch(settingsProvider);
    final gap = (wide ? 8 : 12) * k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 6 * k),
          child: _SectionTitle(icon: Icons.groups_rounded, text: 'Players', k: k),
        ),
        SizedBox(height: 4 * k),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: (wide ? 12 : 0) * k),
          child: SegmentedPill<int>(
            k: k,
            height: 48 * k,
            values: const [2, 3, 4],
            labels: const ['2', '3', '4'],
            selected: _players,
            onChanged: (v) => setState(() {
              _players = v;
              if (_humanSeat >= _players) _humanSeat = 0;
            }),
          ),
        ),
        SizedBox(height: gap + 3 * k),
        _InfoChip(
          k: k,
          icon: Icons.chair_rounded,
          text: vsAi
              ? 'Seats · tap a seat to play as it, tap the avatar to change character'
              : 'Seats · tap the avatar to change character',
        ),
        SizedBox(height: gap + 3 * k),
        _seats(k, wide, spare, vsAi),
        SizedBox(height: gap + 5 * k),
        if (vsAi) ...[
          _Panel(
            k: k,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionTitle(icon: Icons.smart_toy_rounded, text: 'AI Difficulty', k: k),
                SizedBox(height: 5 * k),
                SegmentedPill<AiDifficulty>(
                  k: k,
                  height: (wide ? 38 : 44) * k,
                  values: const [AiDifficulty.easy, AiDifficulty.medium, AiDifficulty.hard],
                  labels: const ['Easy', 'Medium', 'Hard'],
                  selected: _difficulty,
                  onChanged: (v) => setState(() => _difficulty = v),
                ),
                SizedBox(height: 8 * k),
                _Note(
                  k: k,
                  text:
                      'AI uses the same fair dice as you — difficulty only changes '
                      "the computer's strategy.",
                ),
              ],
            ),
          ),
          SizedBox(height: gap),
        ],
        _Panel(
          k: k,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionTitle(icon: Icons.menu_book_rounded, text: 'Rules', k: k),
              SizedBox(height: 5 * k),
              SegmentedPill<RulesPreset>(
                k: k,
                height: (wide ? 38 : 44) * k,
                values: const [RulesPreset.classic, RulesPreset.indianClassic, RulesPreset.custom],
                labels: const ['Classic', 'Indian', 'Custom'],
                selected: _preset,
                onChanged: (v) => setState(() => _preset = v),
              ),
              SizedBox(height: 8 * k),
              _Note(
                k: k,
                text: LudoRules.forPreset(_preset, custom: settings.customRules).describe().join(' · '),
              ),
            ],
          ),
        ),
        SizedBox(height: gap),
        _Panel(
          k: k,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionTitle(
                icon: Icons.grid_view_rounded,
                text: 'Board',
                trailing: BoardThemes.byId(_themeId).name,
                k: k,
              ),
              SizedBox(height: 6 * k),
              LayoutBuilder(
                builder: (context, box) {
                  final columns = wide ? BoardThemes.all.length : 3;
                  final space = 12 * k;
                  final w = (box.maxWidth - space * (columns - 1)) / columns - 0.01;
                  return Wrap(
                    spacing: space,
                    runSpacing: space,
                    children: [
                      for (final t in BoardThemes.all)
                        _BoardTile(
                          k: k,
                          width: w,
                          theme: t,
                          selected: _themeId == t.id,
                          onTap: () => setState(() => _themeId = t.id),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Two seats per row; a lone third seat is centred.
  Widget _seats(double k, bool wide, double spare, bool vsAi) {
    final colors = _colors;
    final rows = (colors.length / 2).ceil();
    final double height;
    if (wide) {
      final base = (rows == 1 ? 215 : (vsAi ? 142 : 152)) * k;
      height = base + math.min(spare / rows, 60 * k);
    } else {
      height = 176 * k;
    }
    final gap = (wide ? 11 : 12) * k;
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - gap) / 2 - 0.01;
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: gap,
          runSpacing: gap + 2 * k,
          children: [
            for (var i = 0; i < colors.length; i++)
              SizedBox(width: width, height: height, child: _seatCard(i, colors[i], vsAi, k, Size(width, height))),
          ],
        );
      },
    );
  }

  Widget _seatCard(int i, PlayerColor color, bool vsAi, double k, Size size) {
    final d = _drafts[PlayerColor.values[i]]!;
    final look = _SeatLook.of(color);
    final isHuman = vsAi ? i == _humanSeat : true;
    final selected = vsAi && isHuman;
    final h = size.height;
    final r = BorderRadius.circular(18 * k);
    final fieldW = math.min(size.width * 0.86, 186 * k);
    final fieldH = 30 * k;
    final tagH = 23 * k;
    final tagBottom = 6 * k;
    final fieldBottom = tagBottom + tagH + 3 * k;
    // Feet stand on the disc just above the name; ears poke past the top edge.
    final feet = fieldBottom + fieldH + 1 * k;
    final charH = h - feet + 5 * k;
    final unit = charH / Preview3D.showcaseHeight;
    final portrait = unit * Preview3D.showcaseSpan;
    final discW = math.min(size.width * 0.62, 140 * k);

    final card = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              borderRadius: r,
              color: look.base,
              border: Border.all(color: selected ? const Color(0xFFFFD21E) : Colors.white, width: 3 * k),
              boxShadow: [
                BoxShadow(color: look.edge, offset: Offset(0, 3.5 * k)),
                BoxShadow(
                  color: selected
                      ? const Color(0xFFFFD21E).withValues(alpha: 0.7)
                      : Colors.black.withValues(alpha: 0.18),
                  offset: selected ? Offset.zero : Offset(0, 6 * k),
                  blurRadius: 8 * k,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15 * k),
              child: CustomPaint(painter: _SunburstPainter(look), child: const SizedBox.expand()),
            ),
          ),
        ),
        // Disc the character stands on.
        Positioned(
          left: (size.width - discW) / 2,
          width: discW,
          bottom: feet - 9 * k,
          height: 24 * k,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.elliptical(discW / 2, 12 * k)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(look.disc, Colors.white, 0.18)!, look.disc],
              ),
              boxShadow: [BoxShadow(color: look.edge, offset: Offset(0, 2 * k))],
            ),
          ),
        ),
        Positioned(
          left: (size.width - portrait) / 2,
          width: portrait,
          height: portrait,
          bottom: feet - unit * Preview3D.showcaseFloor,
          child: IgnorePointer(
            child: Portrait(characterId: d.characterId, teamColor: look.scarf, fit: BoxFit.contain, showcase: true),
          ),
        ),
        Positioned(
          left: size.width * 0.14,
          right: size.width * 0.14,
          top: 0,
          bottom: feet,
          child: Semantics(
            button: true,
            label: 'Change ${color.label} character',
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _pickCharacter(i)),
          ),
        ),
        Positioned(
          left: (size.width - fieldW) / 2,
          width: fieldW,
          bottom: fieldBottom,
          height: fieldH,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(fieldH / 2),
              gradient: LinearGradient(colors: toneSurfaces([look.field, Colors.white, look.field])),
              border: Border.all(color: look.disc, width: 1.6 * k),
            ),
            alignment: Alignment.center,
            child: vsAi ? _seatRole(isHuman, color, k) : _nameField(d, color, k),
          ),
        ),
        Positioned(
          left: (size.width - fieldW * 0.83) / 2,
          width: fieldW * 0.83,
          bottom: tagBottom,
          height: tagH,
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(tagH / 2), color: look.tag),
            alignment: Alignment.center,
            child: Text(
              CharacterCatalog.byId(d.characterId).name,
              maxLines: 1,
              style: outlinedText(15 * k, shadow: Color.lerp(look.tag, Colors.black, 0.4)!),
            ),
          ),
        ),
        if (selected)
          Positioned(
            top: -5 * k,
            right: -4 * k,
            child: _TickBadge(size: 27 * k),
          ),
      ],
    );
    if (!vsAi) return Semantics(label: '${color.label} seat', child: card);
    return Pressable(onTap: () => setState(() => _humanSeat = i), semanticLabel: '${color.label} seat', child: card);
  }

  Widget _seatRole(bool isHuman, PlayerColor color, double k) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(isHuman ? Icons.person_rounded : Icons.smart_toy_rounded, color: _ink, size: 18 * k),
        SizedBox(width: 5 * k),
        Text(
          isHuman ? 'You · ${color.label}' : 'AI · ${color.label}',
          style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 15.5 * k, color: _ink),
        ),
      ],
    ),
  );

  Widget _nameField(_SeatDraft d, PlayerColor color, double k) => TextFormField(
    key: ValueKey(d),
    initialValue: d.name,
    textAlign: TextAlign.center,
    maxLength: 14,
    style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 16.5 * k, color: _ink, height: 1.1),
    decoration: InputDecoration(
      counterText: '',
      isCollapsed: true,
      filled: false,
      hintText: '${color.label} name',
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: EdgeInsets.symmetric(horizontal: 10 * k),
    ),
    onChanged: (v) => d.name = v,
  );
}

Color get _ink => toneInk(const Color(0xFF11115A));
Color get _green => toneInk(const Color(0xFF13801C));

/// Vivid seat palette (brighter than the in-game team colours).
class _SeatLook {
  const _SeatLook({
    required this.glow,
    required this.base,
    required this.edge,
    required this.disc,
    required this.field,
    required this.tag,
    required this.scarf,
  });
  final Color glow, base, edge, disc, field, tag;
  final int scarf;

  static _SeatLook of(PlayerColor c) => switch (c) {
    PlayerColor.red => const _SeatLook(
      glow: Color(0xFFFFC4C4),
      base: Color(0xFFFB6A78),
      edge: Color(0xFFD23A4C),
      disc: Color(0xFFE0202E),
      field: Color(0xFFFFE9EA),
      tag: Color(0xFF9C0412),
      scarf: 0xFFE8222A,
    ),
    PlayerColor.green => const _SeatLook(
      glow: Color(0xFFC8FFB4),
      base: Color(0xFF50D844),
      edge: Color(0xFF239A26),
      disc: Color(0xFF1C9E22),
      field: Color(0xFFE9FFE6),
      tag: Color(0xFF0D5E16),
      scarf: 0xFF1E9A2C,
    ),
    PlayerColor.yellow => const _SeatLook(
      glow: Color(0xFFFFF6B0),
      base: Color(0xFFFFCB1C),
      edge: Color(0xFFDB930A),
      disc: Color(0xFFEFA50C),
      field: Color(0xFFFFF7DC),
      tag: Color(0xFF9A4A0A),
      scarf: 0xFFF7A818,
    ),
    PlayerColor.blue => const _SeatLook(
      glow: Color(0xFFCBE6FF),
      base: Color(0xFF4A98FA),
      edge: Color(0xFF1C5FCB),
      disc: Color(0xFF1C66E0),
      field: Color(0xFFE6F2FF),
      tag: Color(0xFF0B2C80),
      scarf: 0xFF1F5FDC,
    ),
  };
}

/// Radial glow with soft light rays behind a seat's character.
class _SunburstPainter extends CustomPainter {
  const _SunburstPainter(this.look);
  final _SeatLook look;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height * 0.45);
    final reach = s.width * 0.62;
    final area = Rect.fromCircle(center: c, radius: reach);
    canvas.drawRect(
      Offset.zero & s,
      Paint()..shader = RadialGradient(colors: [look.glow, look.base], stops: const [0, 0.95]).createShader(area),
    );
    final rays = Path();
    const n = 18;
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * i / n;
      const half = math.pi / n * 0.5;
      rays
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + math.cos(a - half) * reach, c.dy + math.sin(a - half) * reach)
        ..lineTo(c.dx + math.cos(a + half) * reach, c.dy + math.sin(a + half) * reach)
        ..close();
    }
    canvas.drawPath(
      rays,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withValues(alpha: 0.5), Colors.white.withValues(alpha: 0)],
          stops: const [0.15, 0.85],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(covariant _SunburstPainter old) => old.look != look;
}

/// Round green tick marking the current choice.
class _TickBadge extends StatelessWidget {
  const _TickBadge({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFF13801C),
      border: Border.all(color: Colors.white, width: size * 0.08),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), offset: const Offset(0, 2), blurRadius: 3)],
    ),
    child: Icon(Icons.check_rounded, color: Colors.white, size: size * 0.7),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.text, required this.k, this.trailing});
  final IconData icon;
  final String text;
  final String? trailing;
  final double k;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: _green, size: 29 * k),
      SizedBox(width: 10 * k),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w900,
              fontSize: 22 * k,
              color: _ink,
              height: 1.15,
            ),
          ),
        ),
      ),
      if (trailing != null) ...[
        SizedBox(width: 10 * k),
        Expanded(
          child: Text(
            trailing!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800, fontSize: 14 * k, color: _green),
          ),
        ),
      ],
    ],
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.k, required this.child});
  final double k;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(13 * k, 5 * k, 13 * k, 9 * k),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18 * k),
      color: toneSurface(const Color(0xFFE2F0F8)).withValues(alpha: 0.75),
      border: Border.all(color: toneRim(Colors.white), width: 2 * k),
      boxShadow: [
        BoxShadow(color: toneSurface(const Color(0xFF8DB9E2)).withValues(alpha: 0.6), offset: Offset(0, 2 * k)),
      ],
    ),
    child: child,
  );
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.k, required this.icon, required this.text});
  final double k;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 9 * k, vertical: 1.5 * k),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18 * k),
      color: toneSurface(const Color(0xFFCDE5FC)),
      border: Border.all(color: toneRim(Colors.white), width: 1.8 * k),
    ),
    child: Row(
      children: [
        Icon(icon, color: toneInk(const Color(0xFF7A4A12)), size: 29 * k),
        SizedBox(width: 10 * k),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w900,
              fontSize: 14.5 * k,
              color: _ink,
              height: 1.15,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.k, required this.text});
  final double k;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Icons.info_rounded, color: _green, size: 26 * k),
      SizedBox(width: 9 * k),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w800,
            fontSize: 13.5 * k,
            color: _ink,
            height: 1.18,
          ),
        ),
      ),
    ],
  );
}

/// Miniature of a board theme; the chosen one gets a green frame and tick.
class _BoardTile extends StatelessWidget {
  const _BoardTile({
    required this.k,
    required this.width,
    required this.theme,
    required this.selected,
    required this.onTap,
  });
  final double k;
  final double width;
  final BoardTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: Pressable(
      onTap: onTap,
      semanticLabel: '${theme.name} board',
      child: SizedBox(
        width: width,
        height: width * 0.72,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: EdgeInsets.all((selected ? 4 : 2.5) * k),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14 * k),
                  color: selected ? const Color(0xFF169A22) : toneRim(Colors.white),
                  boxShadow: [
                    BoxShadow(
                      color: selected ? const Color(0xFF0B6A14) : toneSurface(const Color(0xFF7FA6CC)),
                      offset: Offset(0, 2.5 * k),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11 * k),
                  child: CustomPaint(painter: BoardThumbnailPainter(theme), child: const SizedBox.expand()),
                ),
              ),
            ),
            if (selected)
              Positioned(
                top: -7 * k,
                right: -7 * k,
                child: _TickBadge(size: 29 * k),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Big green START MATCH pill with a gold rim.
class _StartButton extends StatelessWidget {
  const _StartButton({required this.k, required this.onTap});
  final double k;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = 66 * k;
    final r = BorderRadius.circular(h / 2);
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Start match',
      child: Container(
        height: h,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3DB836), Color(0xFF109016), Color(0xFF07660C)],
          ),
          border: Border.all(color: const Color(0xFFFFD21E), width: 4 * k),
          boxShadow: [
            BoxShadow(color: const Color(0xFFD9820A), offset: Offset(0, 4 * k)),
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), offset: Offset(0, 7 * k), blurRadius: 8 * k),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(child: Sheen(radius: r, opacity: 0.22)),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 50 * k,
                      shadows: const [Shadow(color: Color(0xFF0E4A16), offset: Offset(0, 2))],
                    ),
                    SizedBox(width: 8 * k),
                    Text('START MATCH', style: outlinedText(31 * k, shadow: const Color(0xFF0E4A16))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
