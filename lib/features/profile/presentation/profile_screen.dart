import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../core/settings/app_settings.dart';
import '../../characters/domain/character_catalog.dart';
import '../../customization/presentation/customize_screen.dart';
import '../../game/rendering/preview_scene.dart';
import '../../home/presentation/widgets/award_art.dart';
import '../../home/presentation/widgets/home_art.dart';
import '../../home/presentation/widgets/home_components.dart';

Color get _ink => toneInk(const Color(0xFF0C0A4E));
Color get _green => toneInk(const Color(0xFF0B6B1A));
const _maxName = 16;

TextStyle _text(double size, {FontWeight weight = FontWeight.w900, Color? color}) =>
    TextStyle(fontFamily: 'Nunito', fontWeight: weight, fontSize: size, color: color ?? _ink, height: 1.15);

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final _name = TextEditingController(text: ref.read(settingsProvider).playerName);
  final _nameFocus = FocusNode();

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _saveName(String v) {
    final name = v.trim();
    if (name.isEmpty) return;
    ref.read(settingsProvider.notifier).update((x) => x.copyWith(playerName: name));
  }

  @override
  Widget build(BuildContext context) {
    final characterId = ref.watch(settingsProvider.select((s) => s.characterId));
    final stats = ref.watch(statsProvider);
    return SignScrollPage(
      title: 'Profile',
      builder: (context, k, wide) => Column(
        children: [
          _hero(k, characterId),
          SizedBox(height: 9 * k),
          _identityCard(k, wide),
          SizedBox(height: (wide ? 14 : 12) * k),
          _statistics(k, wide, stats),
          SizedBox(height: 16 * k),
        ],
      ),
    );
  }

  /// Favourite character on the marquee stage, in front of a golden disc.
  Widget _hero(double k, String characterId) {
    const stageW = 162.0, stageTop = 156.0, stageH = 58.0;
    const feet = stageTop + stageH * 0.17;
    final unit = (feet + 8) / Preview3D.showcaseHeight * k;
    final view = unit * Preview3D.showcaseSpan;
    final width = 330 * k;
    return SizedBox(
      width: width,
      height: 228 * k,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: (width - 188 * k) / 2,
            top: 10 * k,
            width: 188 * k,
            height: 188 * k,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(colors: [Color(0xFFFFF6B8), Color(0xFFFFDE4A), Color(0xFFFFC21E)]),
                border: Border.all(color: const Color(0xFFFFF8D0), width: 3 * k),
                boxShadow: [BoxShadow(color: const Color(0xFFFFF2A0).withValues(alpha: 0.8), blurRadius: 16 * k)],
              ),
            ),
          ),
          for (final flip in [false, true])
            Positioned(
              left: flip ? null : 6 * k,
              right: flip ? 6 * k : null,
              top: 58 * k,
              width: 68 * k,
              height: 106 * k,
              child: CustomPaint(
                painter: LaurelPainter(flip: flip, color: const Color(0xFFFFC21E)),
              ),
            ),
          Positioned(
            left: (width - stageW * k) / 2,
            top: stageTop * k,
            width: stageW * k,
            height: stageH * k,
            child: const CustomPaint(painter: StagePainter()),
          ),
          Positioned(
            left: (width - view) / 2,
            top: feet * k + unit * Preview3D.showcaseFloor - view,
            width: view,
            height: view,
            child: Preview3D.character(
              characterId: characterId,
              teamColor: menuScarf(characterId),
              spin: false,
              showcase: true,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: Container(
                constraints: BoxConstraints(minWidth: 220 * k),
                padding: EdgeInsets.symmetric(horizontal: 24 * k, vertical: 6 * k),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20 * k),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFE8202A), Color(0xFFC40D16), Color(0xFFA00810)],
                  ),
                  border: Border.all(color: const Color(0xFFFFC83A), width: 2.4 * k),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.35), offset: Offset(0, 3 * k), blurRadius: 5 * k),
                  ],
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Favourite: ',
                        style: TextStyle(color: Color(0xFFFFF0A0)),
                      ),
                      TextSpan(text: CharacterCatalog.byId(characterId).name),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: outlinedText(20 * k, shadow: const Color(0xFF5E0408)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _identityCard(double k, bool wide) => Container(
    width: double.infinity,
    padding: EdgeInsets.fromLTRB((wide ? 28 : 14) * k, 18 * k, (wide ? 28 : 14) * k, 17 * k),
    decoration: creamPanel(k),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _GoldTile(k: k, size: (wide ? 53 : 40) * k, icon: Icons.person_rounded),
            SizedBox(width: (wide ? 11 : 8) * k),
            Text('Player name', style: _text((wide ? 19 : 15) * k)),
            SizedBox(width: (wide ? 19 : 9) * k),
            Expanded(child: _nameField(k, wide)),
          ],
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(0, 3 * k, 22 * k, 9 * k),
          child: ValueListenableBuilder(
            valueListenable: _name,
            builder: (context, value, _) => Text(
              '${value.text.characters.length}/$_maxName',
              textAlign: TextAlign.right,
              style: _text(16 * k, weight: FontWeight.w800, color: toneInk(const Color(0xFF8A8680))),
            ),
          ),
        ),
        Pressable(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CustomizeScreen())),
          semanticLabel: 'Change character',
          child: Container(
            height: 58 * k,
            padding: EdgeInsets.symmetric(horizontal: 22 * k),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(29 * k),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  toneSurface(const Color(0xFFE2F2FF)),
                  toneSurface(const Color(0xFFBBDDFB)),
                  toneSurface(const Color(0xFF93C8F6)),
                ],
              ),
              border: Border.all(color: toneRim(Colors.white), width: 2 * k),
              boxShadow: [BoxShadow(color: toneSurface(const Color(0xFF4A8CCB)), offset: Offset(0, 3 * k))],
            ),
            child: Row(
              children: [
                SizedBox(width: 30 * k),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        Icon(Icons.pets_rounded, color: _ink, size: 36 * k),
                        SizedBox(width: 13 * k),
                        Text('Change character', style: _text(23 * k)),
                      ],
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: _ink, size: 34 * k),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _nameField(double k, bool wide) => Container(
    height: (wide ? 58 : 50) * k,
    padding: EdgeInsets.only(left: (wide ? 21 : 13) * k, right: 7 * k),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24 * k),
      color: toneSurface(const Color(0xFFFFF9F0)),
      border: Border.all(color: toneRim(const Color(0xFFB8ADA0)), width: 2 * k),
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            label: 'Player name',
            child: TextField(
              controller: _name,
              focusNode: _nameFocus,
              inputFormatters: [LengthLimitingTextInputFormatter(_maxName)],
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              cursorColor: _ink,
              style: _text((wide ? 24 : 18) * k),
              decoration: const InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: _saveName,
            ),
          ),
        ),
        SizedBox(width: 6 * k),
        Pressable(
          onTap: _nameFocus.requestFocus,
          semanticLabel: 'Edit name',
          child: _GoldTile(k: k, size: (wide ? 40 : 34) * k, icon: Icons.edit_rounded),
        ),
      ],
    ),
  );

  Widget _statistics(double k, bool wide, PlayerStats stats) {
    final tiles = [
      _StatTile(
        k: k,
        wide: wide,
        label: 'Games',
        value: '${stats.games}',
        art: const GamepadPainter(),
        artSize: const Size(72, 50),
        colors: const [Color(0xFFE2F2FF), Color(0xFFA9D6FA)],
        edge: const Color(0xFF5FA3DC),
      ),
      _StatTile(
        k: k,
        wide: wide,
        label: 'Wins',
        value: '${stats.wins}',
        art: const TrophyPainter(),
        artSize: const Size(71, 66),
        colors: const [Color(0xFFECFBDF), Color(0xFFB9EE98)],
        edge: const Color(0xFF6DB84E),
      ),
      _StatTile(
        k: k,
        wide: wide,
        label: 'Win rate',
        value: '${(stats.winRate * 100).round()}%',
        art: const TargetPainter(),
        artSize: const Size(70, 70),
        colors: const [Color(0xFFFFEAEE), Color(0xFFFFB6C4)],
        edge: const Color(0xFFDC6A84),
      ),
      _StatTile(
        k: k,
        wide: wide,
        label: 'Captures',
        value: '${stats.captures}',
        art: const RedDicePainter(),
        artSize: const Size(72, 72),
        colors: const [Color(0xFFEFE6FF), Color(0xFFCDB6FA)],
        edge: const Color(0xFF8E6AD0),
      ),
      _StatTile(
        k: k,
        wide: wide,
        label: 'Sixes',
        value: '${stats.sixes}',
        art: const SixFacePainter(),
        artSize: const Size(56, 56),
        colors: const [Color(0xFFFFF4CC), Color(0xFFFFDA70)],
        edge: const Color(0xFFD9A41E),
      ),
      _StatTile(
        k: k,
        wide: wide,
        label: 'Tokens home',
        value: '${stats.tokensHome}',
        art: const HousePainter(),
        artSize: const Size(84, 66),
        colors: const [Color(0xFFE2FBF5), Color(0xFF9DEBD8)],
        edge: const Color(0xFF4DB49C),
      ),
    ];
    final gap = (wide ? 11 : 8) * k;
    return Stack(
      children: [
        Container(
          margin: EdgeInsets.only(top: 21 * k),
          padding: EdgeInsets.fromLTRB((wide ? 27 : 10) * k, 36 * k, (wide ? 27 : 10) * k, (wide ? 26 : 14) * k),
          decoration: creamPanel(k),
          child: Column(
            children: [
              for (var i = 0; i < tiles.length; i += 2) ...[
                if (i > 0) SizedBox(height: gap),
                Row(
                  children: [
                    Expanded(child: tiles[i]),
                    SizedBox(width: gap),
                    Expanded(child: tiles[i + 1]),
                  ],
                ),
              ],
            ],
          ),
        ),
        Positioned(
          left: (wide ? 23 : 14) * k,
          top: 0,
          child: _StatsRibbon(k: k),
        ),
      ],
    );
  }
}

class _GoldTile extends StatelessWidget {
  const _GoldTile({required this.k, required this.size, required this.icon});
  final double k;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size * 0.9,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.24),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFEE9C), Color(0xFFFFCB2E)],
      ),
      border: Border.all(color: const Color(0xFFFFF6CC), width: 1.5 * k),
      boxShadow: [BoxShadow(color: const Color(0xFFC98A10), offset: Offset(0, 2 * k))],
    ),
    child: Icon(icon, color: const Color(0xFF6A2408), size: size * 0.72),
  );
}

/// Purple title ribbon with a gold end cap.
class _StatsRibbon extends StatelessWidget {
  const _StatsRibbon({required this.k});
  final double k;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.centerRight,
    children: [
      Container(
        width: 40 * k,
        height: 25 * k,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6 * k),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE27A), Color(0xFFF5A812)],
          ),
        ),
      ),
      Container(
        height: 45 * k,
        margin: EdgeInsets.only(right: 16 * k),
        padding: EdgeInsets.symmetric(horizontal: 24 * k),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12 * k),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF8A2CE0), Color(0xFF6A0CC0), Color(0xFF55069E)],
          ),
          border: Border.all(color: const Color(0xFFA45CF0), width: 1.5 * k),
          boxShadow: [BoxShadow(color: const Color(0xFF3A0470), offset: Offset(0, 2.5 * k))],
        ),
        child: Row(
          children: [
            for (final h in [11.0, 19.0, 27.0])
              Container(
                width: 9.5 * k,
                height: h * k,
                margin: EdgeInsets.only(right: 1.5 * k, top: (27 - h) * k),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(2.5 * k), color: const Color(0xFFFFE06A)),
              ),
            SizedBox(width: 18 * k),
            Text('Statistics (this device)', style: outlinedText(20 * k, shadow: const Color(0xFF2A0350))),
          ],
        ),
      ),
    ],
  );
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.k,
    required this.wide,
    required this.label,
    required this.value,
    required this.art,
    required this.artSize,
    required this.colors,
    required this.edge,
  });
  final double k;
  final bool wide;
  final String label;
  final String value;
  final CustomPainter art;
  final Size artSize;
  final List<Color> colors;
  final Color edge;

  @override
  Widget build(BuildContext context) {
    final a = wide ? k : k * 0.66;
    return Container(
      height: (wide ? 97 : 80) * k,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24 * k),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: toneSurfaces(colors)),
        border: Border.all(color: toneRim(Colors.white), width: 2 * k),
        boxShadow: [BoxShadow(color: toneSurface(edge), offset: Offset(0, 2.5 * k))],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Center(
              child: SizedBox(
                width: artSize.width * a,
                height: artSize.height * a,
                child: CustomPaint(painter: art),
              ),
            ),
          ),
          Container(width: 1.4 * k, height: (wide ? 66 : 50) * k, color: edge),
          Expanded(
            flex: 3,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 6 * k),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text(value, style: _text((wide ? 37 : 29) * k, color: _green).copyWith(height: 1.05)),
                    Text(label, style: _text((wide ? 20 : 15.5) * k)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
