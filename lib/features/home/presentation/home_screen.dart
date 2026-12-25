import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../core/settings/app_settings.dart';
import '../../characters/domain/character_catalog.dart';
import '../../customization/presentation/customize_screen.dart';
import '../../game/application/match_config.dart';
import '../../game/domain/models/game_state.dart';
import '../../game/presentation/game_screen.dart';
import '../../game/presentation/match_setup_screen.dart';
import '../../game/rendering/preview_scene.dart';
import '../../leaderboard/presentation/leaderboard_screen.dart';
import '../../multiplayer/presentation/lan_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import 'mode_select_screen.dart';
import 'widgets/home_art.dart';
import 'widgets/home_components.dart';

/// Player level derived from lifetime stats: 20 XP per game, +30 per win,
/// 100 XP per level.
({int level, double progress}) levelFor(PlayerStats s) {
  final xp = s.games * 20 + s.wins * 30;
  return (level: 1 + xp ~/ 100, progress: (xp % 100) / 100);
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Map<String, dynamic>? _saved;

  @override
  void initState() {
    super.initState();
    _refreshSaved();
  }

  void _refreshSaved() => setState(() => _saved = ref.read(localStoreProvider).loadSavedMatch());

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _refreshSaved();
  }

  void _resume() {
    final saved = _saved;
    if (saved == null) return;
    try {
      final config = MatchConfig.fromJson(Map<String, dynamic>.from(saved['config'] as Map));
      final state = GameState.fromJson(Map<String, dynamic>.from(saved['state'] as Map));
      _push(GameScreen(config: config, resumeState: state));
    } catch (_) {
      ref.read(localStoreProvider).clearSavedMatch();
      _refreshSaved();
    }
  }

  void _cycleCharacter(int delta) {
    const all = CharacterCatalog.all;
    final current = ref.read(settingsProvider).characterId;
    final i = all.indexWhere((c) => c.id == current);
    final next = all[(i + delta) % all.length];
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(characterId: next.id));
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final stats = ref.watch(statsProvider);
    final pad = MediaQuery.paddingOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: toneBackdrop(const Color(0xFF3E8E3A)),
        body: LayoutBuilder(
          builder: (context, box) {
            final cw = math.min(box.maxWidth, 480.0);
            final availH = box.maxHeight - pad.top - pad.bottom;
            // Design reference is a 390 x 770 logical-pixel content area.
            final k = math.min(cw / 390, availH / 770).clamp(0.6, 1.4);

            return Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/home_bg.jpg',
                    color: toneImageTint,
                    colorBlendMode: BlendMode.srcATop,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                // Tablets and unfolded phones use the wide mockup layout.
                Positioned.fill(
                  child: box.maxWidth / box.maxHeight > 0.62
                      ? _wideLayout(box.biggest, settings, stats)
                      : _phoneLayout(k, cw, pad, settings, stats),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _topBar(double k, AppSettings settings, PlayerStats stats, {bool wide = false}) => _TopBar(
    k: k,
    wide: wide,
    characterId: settings.characterId,
    name: settings.playerName,
    stats: stats,
    onProfile: () => _push(const ProfileScreen()),
    onSettings: () => _push(const SettingsScreen()),
  );

  Widget _navBar(double height) => HomeNavBar(
    height: height,
    items: [
      NavEntry('Home', Icons.home_rounded, () {}),
      NavEntry('Leaderboard', Icons.emoji_events_rounded, () => _push(const LeaderboardScreen())),
      NavEntry('Friends', Icons.groups_rounded, () => _push(const LanScreen())),
      NavEntry('Profile', Icons.person_rounded, () => _push(const ProfileScreen())),
    ],
  );

  /// Everything is placed in the mockup's own pixel coordinates and scaled
  /// uniformly to fit the screen.
  Widget _wideLayout(Size screen, AppSettings settings, PlayerStats stats) {
    const design = Size(1071, 1419);
    final s = math.min(screen.width / design.width, screen.height / design.height);
    final k = 1.54 * s;
    Widget at(double l, double t, double w, double? h, Widget child) =>
        Positioned(left: l * s, top: t * s, width: w * s, height: h == null ? null : h * s, child: child);
    final cards = _modeCards(112 * s, settings.characterId);
    return Center(
      child: SizedBox(
        width: design.width * s,
        height: design.height * s,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ..._stage(
              k: k,
              characterId: settings.characterId,
              centerX: 533 * s,
              stageTop: 612 * s,
              stageW: 357 * s,
              stageH: 116 * s,
              charH: 459 * s,
              arrowY: 496 * s,
              arrowDx: 166 * s,
            ),
            at(221, 39, 632, null, _topBar(k, settings, stats, wide: true)),
            at(0, 744, 1066, 76, _stageFooter(k, settings.characterId)),
            at(252, 830, 562, null, PlayButton(height: 132 * s, onTap: () => _push(const ModeSelectScreen()))),
            for (final (i, card) in cards.indexed) at(i.isEven ? 208 : 547, i < 2 ? 995 : 1128, 318, null, card),
            at(169, 1285, 734, null, _navBar(106 * s)),
          ],
        ),
      ),
    );
  }

  Widget _phoneLayout(double k, double cw, EdgeInsets pad, AppSettings settings, PlayerStats stats) {
    final cards = _modeCards(84 * k, settings.characterId);
    Widget row(Widget a, Widget b) => Row(
      children: [
        Expanded(child: a),
        SizedBox(width: 12 * k),
        Expanded(child: b),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(top: pad.top, bottom: math.max(pad.bottom, 8)),
      child: Center(
        child: SizedBox(
          width: cw,
          child: Column(
            children: [
              SizedBox(height: 8 * k),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12 * k),
                child: _topBar(k, settings, stats),
              ),
              Expanded(child: _stageArea(k, settings.characterId)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 18 * k),
                child: PlayButton(height: 92 * k, onTap: () => _push(const ModeSelectScreen())),
              ),
              SizedBox(height: 16 * k),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12 * k),
                child: Column(
                  children: [
                    row(cards[0], cards[1]),
                    SizedBox(height: 16 * k),
                    row(cards[2], cards[3]),
                  ],
                ),
              ),
              SizedBox(height: 18 * k),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 14 * k),
                child: _navBar(70 * k),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stageArea(double k, String characterId) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final stageW = w * 0.52;
      final stageH = stageW * 0.36;
      // Space for "Drag to spin" (or the taller resume button) + dots below
      // the stage's name plate.
      final footer = (_saved != null ? 74 : 58) * k;
      final stageTop = math.max(0.0, h - footer - stageH);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          ..._stage(
            k: k,
            characterId: characterId,
            centerX: w / 2,
            stageTop: stageTop,
            stageW: stageW,
            stageH: stageH,
            charH: stageTop + stageH * 0.17,
            arrowY: stageTop * 0.72,
            arrowDx: 80 * k,
          ),
          Positioned(left: 0, right: 0, bottom: 0, height: footer, child: _stageFooter(k, characterId)),
        ],
      );
    },
  );

  /// Stage, 3D character, name plate and arrows. [charH] is the height of the
  /// character from its feet (planted on the stage) to the top of its ears.
  List<Widget> _stage({
    required double k,
    required String characterId,
    required double centerX,
    required double stageTop,
    required double stageW,
    required double stageH,
    required double charH,
    required double arrowY,
    required double arrowDx,
  }) {
    final unit = charH / Preview3D.showcaseHeight;
    final viewH = unit * Preview3D.showcaseSpan;
    final feetY = stageTop + stageH * 0.17;
    final arrow = 43 * k;
    Widget arrowAt(double dx, {required bool left}) => Positioned(
      left: centerX + dx - arrow / 2,
      top: arrowY - arrow / 2,
      child: ArrowButton(left: left, gold: true, size: arrow, onTap: () => _cycleCharacter(left ? -1 : 1)),
    );
    return [
      Positioned(
        left: centerX - stageW / 2,
        top: stageTop,
        width: stageW,
        height: stageH,
        child: const CustomPaint(painter: StagePainter(star: true)),
      ),
      Positioned(
        left: centerX - viewH / 2,
        width: viewH,
        top: feetY + unit * Preview3D.showcaseFloor - viewH,
        height: viewH,
        child: Preview3D.character(characterId: characterId, teamColor: 0xFFF0342A, spin: false, showcase: true),
      ),
      Positioned(
        left: centerX - stageW,
        width: stageW * 2,
        top: stageTop + stageH * 0.59,
        child: Center(
          child: _NamePlate(name: CharacterCatalog.byId(characterId).name, k: k),
        ),
      ),
      arrowAt(-arrowDx, left: true),
      arrowAt(arrowDx, left: false),
    ];
  }

  /// "Drag to spin" hint (or the resume button) above the page dots.
  Widget _stageFooter(double k, String characterId) {
    const all = CharacterCatalog.all;
    final index = math.max(0, all.indexWhere((c) => c.id == characterId));
    // The resume button is taller than the hint; shrink to the strip's height.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_saved != null)
            Pressable(
              onTap: _resume,
              semanticLabel: 'Resume saved match',
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14 * k, vertical: 4 * k),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD232),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.play_circle_fill_rounded, size: 20 * k, color: const Color(0xFF8E1A10)),
                    SizedBox(width: 6 * k),
                    Text(
                      'Resume match',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15 * k, color: const Color(0xFF8E1A10)),
                    ),
                  ],
                ),
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.touch_app_outlined,
                  color: Colors.white,
                  size: 22 * k,
                  shadows: const [Shadow(color: Color(0xFF1E4D1C), blurRadius: 3)],
                ),
                SizedBox(width: 6 * k),
                Text(
                  'Drag to spin',
                  style: outlinedText(17 * k, shadow: const Color(0xFF1E4D1C), weight: FontWeight.w800),
                ),
              ],
            ),
          SizedBox(height: 10 * k),
          _Dots(count: 4, active: (index * 4 / all.length).floor(), k: k),
        ],
      ),
    );
  }

  List<Widget> _modeCards(double h, String characterId) => [
    ModeCard(
      title: 'Wi-Fi Play',
      subtitle: 'Play on same\nnetwork',
      height: h,
      colors: const [Color(0xFFDCEFFF), Color(0xFFA6D2FC)],
      edge: const Color(0xFF7FB2E6),
      icon: const FittedBox(child: Icon(Icons.wifi_rounded, color: Color(0xFF1E7BE0))),
      art: const CustomPaint(
        painter: PawnsPainter(colors: [Color(0xFF2F6FE0), Color(0xFFE53935)], baseColor: Color(0xFFC79A5A)),
      ),
      onTap: () => _push(const LanScreen()),
    ),
    ModeCard(
      title: 'Pass & Play',
      subtitle: 'Play on one\ndevice',
      height: h,
      colors: const [Color(0xFFEBDFFF), Color(0xFFC9AEFB)],
      edge: const Color(0xFFA88BE0),
      icon: const FittedBox(child: Icon(Icons.groups_rounded, color: Color(0xFF7A3FE0))),
      art: const CustomPaint(
        painter: PawnsPainter(
          colors: [Color(0xFFFFC21E), Color(0xFF3FBF4A), Color(0xFFE53935)],
          baseColor: Color(0xFFC79A5A),
        ),
      ),
      onTap: () => _push(const MatchSetupScreen(mode: MatchMode.passAndPlay)),
    ),
    ModeCard(
      title: 'Characters',
      subtitle: 'Choose your\nfavorite character',
      height: h,
      colors: const [Color(0xFFFFEBE4), Color(0xFFFBCBBB)],
      edge: const Color(0xFFE0A486),
      icon: const FittedBox(child: Icon(Icons.pets_rounded, color: Color(0xFFF2552C))),
      artWidth: 0.42,
      art: Portrait(characterId: characterId, teamColor: 0xFF3FAE4A),
      onTap: () => _push(const CustomizeScreen(initialTab: 0)),
    ),
    ModeCard(
      title: 'Boards & Dice',
      subtitle: 'Unlock new\nboards and dice',
      height: h,
      colors: const [Color(0xFFE0FBEA), Color(0xFFAAEFC4)],
      edge: const Color(0xFF82C99A),
      icon: const CustomPaint(painter: _GreenDiePainter()),
      art: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: h * 0.1,
            bottom: 0,
            child: const CustomPaint(painter: BoardSlabPainter()),
          ),
          Positioned(
            right: h * 0.14,
            top: -h * 0.02,
            width: h * 0.42,
            height: h * 0.42,
            child: const CustomPaint(painter: DiePainter()),
          ),
        ],
      ),
      onTap: () => _push(const CustomizeScreen(initialTab: 1)),
    ),
  ];
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.k,
    required this.wide,
    required this.characterId,
    required this.name,
    required this.stats,
    required this.onProfile,
    required this.onSettings,
  });

  final double k;

  /// Roomier level column and gaps on tablets.
  final bool wide;
  final String characterId;
  final String name;
  final PlayerStats stats;
  final VoidCallback onProfile;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final lv = levelFor(stats);
    final avatar = 70 * k;
    final pillH = 58 * k;
    return SizedBox(
      height: 80 * k,
      child: Row(
        children: [
          // Profile pill.
          Expanded(
            flex: 1,
            child: Pressable(
              onTap: onProfile,
              semanticLabel: 'Profile',
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  Positioned(
                    left: avatar * 0.45,
                    right: 0,
                    top: (80 * k - pillH) / 2,
                    height: pillH,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(decoration: glossyBlue(radius: BorderRadius.circular(pillH / 2))),
                        ),
                        Positioned.fill(child: Sheen(radius: BorderRadius.circular(pillH / 2), opacity: 0.14)),
                        Padding(
                          padding: EdgeInsets.only(left: avatar * 0.6, right: 8 * k),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: outlinedText(23 * k)),
                              SizedBox(height: 2 * k),
                              Row(
                                children: [
                                  GradientIcon(
                                    Icons.emoji_events_rounded,
                                    colors: const [Color(0xFFFFF0A0), Color(0xFFFFC82C), Color(0xFFE59012)],
                                    size: 17 * k,
                                  ),
                                  SizedBox(width: 3 * k),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        '${stats.wins} wins · ${stats.games} games',
                                        maxLines: 1,
                                        style: outlinedText(13 * k, weight: FontWeight.w800),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Avatar with gold ring and crown.
                  SizedBox(
                    width: avatar,
                    height: avatar,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFFFF0A0), Color(0xFFFFC82C), Color(0xFFD88A12)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                offset: const Offset(0, 3),
                                blurRadius: 5,
                              ),
                            ],
                          ),
                          padding: EdgeInsets.all(4 * k),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF3FAE4A), width: 2.5 * k),
                              gradient: const RadialGradient(colors: [Colors.white, Color(0xFFDDEFFF)]),
                            ),
                            child: SizedBox.expand(
                              child: ClipOval(child: Portrait(characterId: characterId, teamColor: 0xFF3FAE4A)),
                            ),
                          ),
                        ),
                        Positioned(
                          top: -14 * k,
                          left: avatar * 0.32,
                          width: avatar * 0.36,
                          height: avatar * 0.28,
                          child: const CustomPaint(painter: CrownPainter()),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: (wide ? 16 : 10) * k),
          // Level + XP.
          SizedBox(
            width: (wide ? 112 : 100) * k,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 30 * k,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 14 * k,
                        top: 3 * k,
                        bottom: 3 * k,
                        child: Container(
                          padding: EdgeInsets.only(left: 26 * k, right: 12 * k),
                          alignment: Alignment.center,
                          decoration: glossyBlue(radius: BorderRadius.circular(14 * k)),
                          child: Text('Lv. ${lv.level}', style: outlinedText(15 * k)),
                        ),
                      ),
                      SizedBox(
                        width: 34 * k,
                        height: 28 * k,
                        child: const CustomPaint(painter: CrownPainter()),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 6 * k),
                _XpBar(progress: lv.progress, k: k),
              ],
            ),
          ),
          SizedBox(width: (wide ? 16 : 10) * k),
          // Settings.
          Pressable(
            onTap: onSettings,
            tooltip: 'Settings',
            semanticLabel: 'Settings',
            child: Container(
              width: 58 * k,
              height: 58 * k,
              decoration: glossyBlue(radius: BorderRadius.zero, circle: true),
              child: Icon(
                Icons.settings_rounded,
                color: Colors.white,
                size: 34 * k,
                shadows: const [Shadow(color: Color(0xFF173A73), offset: Offset(0, 1.5))],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _XpBar extends StatelessWidget {
  const _XpBar({required this.progress, required this.k});
  final double progress;
  final double k;

  @override
  Widget build(BuildContext context) => Container(
    height: 16 * k,
    padding: EdgeInsets.all(2.5 * k),
    decoration: BoxDecoration(
      color: const Color(0xFF173A73),
      borderRadius: BorderRadius.circular(8 * k),
      border: Border.all(color: const Color(0xFF6FB2F2), width: 1.5),
    ),
    child: Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: math.max(0.12, progress),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6 * k),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFB6FF8A), Color(0xFF4FDC3A), Color(0xFF22A81E)],
            ),
          ),
        ),
      ),
    ),
  );
}

class _NamePlate extends StatelessWidget {
  const _NamePlate({required this.name, required this.k});
  final String name;
  final double k;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minWidth: 190 * k),
    padding: EdgeInsets.symmetric(horizontal: 26 * k, vertical: 4 * k),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26 * k),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF04A3A), Color(0xFFC8231A), Color(0xFF9A1510)],
      ),
      border: Border.all(color: const Color(0xFFFFC93C), width: 3 * k),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), offset: const Offset(0, 4), blurRadius: 6)],
    ),
    child: Text(
      name,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Nunito',
        fontWeight: FontWeight.w900,
        fontSize: 26 * k,
        color: Colors.white,
        height: 1.1,
        shadows: const [Shadow(color: Color(0xFF5A0805), offset: Offset(0, 2.5))],
      ),
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.active, required this.k});
  final int count;
  final int active;
  final double k;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        Container(
          width: 16 * k,
          height: 16 * k,
          margin: EdgeInsets.symmetric(horizontal: 6 * k),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: i == active
                ? const RadialGradient(center: Alignment(-0.3, -0.4), colors: [Color(0xFFFFF3A0), Color(0xFFFFC21E)])
                : null,
            color: i == active ? null : Colors.white.withValues(alpha: 0.45),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.2), offset: const Offset(0, 1), blurRadius: 2),
            ],
          ),
        ),
    ],
  );
}

/// Green die icon for the Boards & Dice card.
class _GreenDiePainter extends CustomPainter {
  const _GreenDiePainter();
  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.width * 0.22));
    canvas.drawRRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5FE07A), Color(0xFF1FA845), Color(0xFF137A30)],
        ).createShader(Offset.zero & s),
    );
    final pip = Paint()..color = Colors.white;
    for (final p in const [
      Offset(0.27, 0.27),
      Offset(0.73, 0.27),
      Offset(0.5, 0.5),
      Offset(0.27, 0.73),
      Offset(0.73, 0.73),
    ]) {
      canvas.drawCircle(Offset(p.dx * s.width, p.dy * s.height), s.width * 0.09, pip);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
