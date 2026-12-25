import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../app/theme.dart';
import '../../../core/audio/audio_service.dart';
import '../../../core/settings/app_settings.dart';
import '../../customization/domain/board_themes.dart';
import '../application/game_controller.dart';
import '../application/match_config.dart';
import '../application/match_link.dart';
import '../domain/board_geometry/classic_board.dart';
import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';
import '../domain/rules/rules_engine.dart';
import '../rendering/animation/tween_runner.dart';
import '../rendering/canvas_ludo_renderer.dart';
import '../rendering/ludo_board_renderer.dart';
import '../../home/presentation/widgets/home_components.dart';
import 'game_hud.dart';
import 'game_overlays.dart';
import 'turn_dice.dart';

/// The match screen: full-bleed 3D scene with Flutter HUD overlays.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key, required this.config, this.resumeState, this.link});
  final MatchConfig config;
  final GameState? resumeState;

  /// Wi-Fi match connection (host or guest); null for a match on this device.
  final MatchLink? link;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> with WidgetsBindingObserver {
  late final CanvasLudoRenderer _renderer;
  late final GameController _controller;
  late final RulesEngine _engine;
  late final AudioService _audio;
  StreamSubscription<PlayerColor>? _finishSub;
  StreamSubscription<PlayerColor>? _placedSub;
  StreamSubscription<(PlayerColor, String)>? _emoteSub;
  StreamSubscription<String>? _endedSub;
  bool _leftByMenu = false;
  bool _loading = true;
  PlayerColor? _winner;
  bool _recorded = false;
  String? _emote;
  Timer? _emoteTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final settings = ref.read(settingsProvider);
    final store = ref.read(localStoreProvider);
    _audio = ref.read(audioServiceProvider);
    final anim = AnimationConfig(speed: settings.animationSpeed);
    final geometry = ClassicBoardGeometry();
    _engine = RulesEngine(geometry);
    _renderer = CanvasLudoRenderer(geometry: geometry);
    _controller = GameController(
      config: widget.config,
      engine: _engine,
      renderer: _renderer,
      audio: _audio,
      animation: anim,
      autoMoveSingleOption: settings.autoMoveSingleOption,
      passPlayPrivacy: settings.passPlayPrivacy,
      resumeFrom: widget.resumeState,
      link: widget.link,
      onStateCommitted: widget.link != null
          ? null
          : (s) {
              if (s.isFinished) {
                store.clearSavedMatch();
              } else {
                store.saveMatch({'config': widget.config.toJson(), 'state': s.toJson()});
              }
            },
    );
    _finishSub = _controller.onFinished.listen(_onFinished);
    _placedSub = _controller.onPlaced.listen((_) => _recordResult());
    // Resuming after this player finished: already in the statistics.
    final start = _controller.state;
    _recorded = !start.isFinished && start.finishOrder.contains(_controller.localColor);
    final link = widget.link;
    if (link != null) {
      _emoteSub = link.emotes.listen((e) {
        final name = _controller.state.playerOf(e.$1).seat.name;
        _showEmote('$name: ${e.$2}');
      });
      _endedSub = link.ended.listen(_onLinkEnded);
    }
    _boot(settings, anim);
  }

  late final _diceSkin = DiceSkin.byId(
    widget.link != null ? ref.read(settingsProvider).diceSkinId : widget.config.diceSkinId,
  );

  Future<void> _boot(AppSettings settings, AnimationConfig anim) async {
    await _renderer.load(
      RenderSetup(
        seats: widget.config.seats,
        theme: BoardThemes.byId(widget.config.themeId),
        diceSkin: _diceSkin,
        quality: settings.quality,
        viewColor: _controller.localColor ?? widget.config.viewColor,
        animation: anim,
      ),
    );
    _renderer.zoom = settings.cameraZoom;
    if (!mounted) return;
    setState(() => _loading = false);
    _audio.startMusic();
    await _controller.start();
  }

  /// Records this device's result once: as soon as its player is done, so
  /// leaving while the others play on does not lose it.
  void _recordResult() {
    final s = _controller.state;
    final mine = _controller.localColor;
    if (_recorded || !mounted) return;
    if (mine != null && (s.isFinished || s.finishOrder.contains(mine))) {
      _recorded = true;
      final winner = s.winner!;
      final me = s.playerOf(mine);
      ref
          .read(statsProvider.notifier)
          .record(
            won: widget.link != null ? winner == mine : s.playerOf(winner).seat.isHuman,
            captures: me.captures,
            sixes: me.sixes,
            tokensHome: me.finishedCount(_engine.finish),
          );
    }
  }

  void _onFinished(PlayerColor winner) {
    if (!mounted) return;
    _recordResult();
    setState(() => _winner = winner);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final audio = _audio;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      audio.pauseMusic();
      if (widget.link == null) _controller.clockPaused = true;
    } else if (state == AppLifecycleState.resumed) {
      audio.resumeMusic();
      if (ModalRoute.of(context)?.isCurrent ?? true) _controller.clockPaused = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _finishSub?.cancel();
    _placedSub?.cancel();
    _emoteSub?.cancel();
    _endedSub?.cancel();
    _emoteTimer?.cancel();
    // The host leaving the match screen returns everyone to the room.
    final link = widget.link;
    if (link != null && link.isAuthority && !_leftByMenu) link.leaveMatch();
    _controller.dispose();
    _renderer.dispose();
    _audio.stopMusic();
    super.dispose();
  }

  void _onLinkEnded(String reason) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger?.showSnackBar(SnackBar(content: Text(reason)));
  }

  void _sendEmote(String text) {
    widget.link?.sendEmote(text);
    _showEmote(text);
  }

  void _showEmote(String text) {
    _emoteTimer?.cancel();
    setState(() => _emote = text);
    _emoteTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _emote = null);
    });
  }

  Future<void> _openMenu() async {
    final link = widget.link;
    // A match on this device pauses; a Wi-Fi match goes on for the others.
    _controller.clockPaused = link == null;
    final result = await showGameMenu(
      context,
      rules: widget.config.rules,
      quitLabel: link == null ? null : (link.isAuthority ? 'End match' : 'Leave match'),
    );
    if (!mounted) return;
    _controller.clockPaused = false;
    if (result == GameMenuResult.quit) {
      if (link != null) {
        _leftByMenu = true;
        _endedSub?.cancel();
        link.leaveMatch();
      }
      Navigator.of(context).pop();
    } else if (result == GameMenuResult.restart) {
      ref.read(localStoreProvider).clearSavedMatch();
      _playAgain();
    }
  }

  void _playAgain() {
    // Built once: the route may rebuild after this screen is gone.
    final game = GameScreen(config: widget.config);
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => game));
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    // HUD heights used to fit the board between the panels.
    final u = _Hud.scaleFor(MediaQuery.sizeOf(context));
    _renderer.setViewportInsets(EdgeInsets.only(top: pad.top + 68 * u, bottom: pad.bottom + 146 * u));
    final theme = BoardThemes.byId(widget.config.themeId);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_winner != null) {
          Navigator.of(context).pop();
          return;
        }
        await _openMenu();
      },
      child: Scaffold(
        backgroundColor: Color(theme.skyBottom),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: _renderer.buildView(onTap: _controller.onBoardTap)),
            ListenableBuilder(
              listenable: Listenable.merge([_controller, _renderer]),
              builder: (context, _) {
                final order = _controller.state.finishOrder;
                if (order.isEmpty || _controller.state.isFinished) return const SizedBox.shrink();
                return IgnorePointer(
                  child: Stack(
                    children: [
                      for (final (i, color) in order.indexed)
                        if (_renderer.yardScreenPosition(color) case final p?)
                          Positioned(
                            left: p.dx - 40 * u,
                            top: p.dy - 24 * u,
                            width: 80 * u,
                            height: 48 * u,
                            child: _PlaceBadge(place: i + 1, name: _controller.state.playerOf(color).seat.name),
                          ),
                    ],
                  ),
                );
              },
            ),
            ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => _Hud(
                controller: _controller,
                finish: _engine.finish,
                diceSkin: _diceSkin,
                onMenu: _openMenu,
                onEmote: _sendEmote,
                emote: _emote,
              ),
            ),
            if (widget.link != null)
              ValueListenableBuilder<String?>(
                valueListenable: widget.link!.problem,
                builder: (context, problem, _) => problem == null
                    ? const SizedBox.shrink()
                    : Positioned(
                        left: 16,
                        right: 16,
                        top: pad.top + 72 * u,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.ink.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    problem,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            if (_loading) LoadingOverlay(theme: theme),
            ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                final handover = _controller.awaitingHandover;
                if (handover == null || _winner != null) return const SizedBox.shrink();
                return HandoverOverlay(
                  player: _controller.state.playerOf(handover),
                  onReady: _controller.confirmHandover,
                );
              },
            ),
            if (_winner != null)
              VictoryOverlay(
                state: _controller.state,
                standings: _engine.standings(_controller.state),
                finish: _engine.finish,
                onHome: () => Navigator.of(context).pop(),
                homeLabel: widget.link != null ? 'ROOM' : 'HOME',
                onAgain: widget.link != null ? null : _playAgain,
              ),
          ],
        ),
      ),
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({
    required this.controller,
    required this.finish,
    required this.diceSkin,
    required this.onMenu,
    required this.onEmote,
    required this.emote,
  });

  final GameController controller;
  final int finish;
  final DiceSkin diceSkin;
  final VoidCallback onMenu;
  final ValueChanged<String> onEmote;
  final String? emote;

  /// The HUD is designed for phones and enlarged as a whole on tablets.
  static double scaleFor(Size screen) => (screen.width / 770).clamp(1.0, 1.5);

  @override
  Widget build(BuildContext context) {
    final scale = scaleFor(MediaQuery.sizeOf(context));
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, box) => FittedBox(
          child: SizedBox(width: box.maxWidth / scale, height: box.maxHeight / scale, child: _layout(context)),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context) {
    final s = controller.state;
    final current = s.currentPlayer;
    final color = Color(current.color.argb);
    final banner = controller.banner;
    final String status;
    if (s.isFinished) {
      status = '${s.playerOf(s.winner!).seat.name} wins!';
    } else if (current.seat.isAi) {
      status = '${current.seat.name} is playing…';
    } else if (controller.waitingForRemote) {
      status = 'Waiting for ${current.seat.name}…';
    } else if (controller.canSelect) {
      status = 'Tap a glowing ${current.color.label.toLowerCase()} piece';
    } else if (controller.canRoll) {
      status = '${current.seat.name}: Roll the dice!';
    } else {
      status = '${current.seat.name}\'s turn';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        children: [
          // ---- Top: menu + whose turn it is ----
          Row(
            children: [
              Pressable(
                onTap: onMenu,
                tooltip: 'Menu',
                semanticLabel: 'Game menu',
                child: Container(
                  width: 54,
                  height: 54,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        toneSurface(Colors.white),
                        toneSurface(const Color(0xFFEDEBE4)),
                        toneSurface(const Color(0xFFD8D4CA)),
                      ],
                    ),
                    border: Border.all(color: toneRim(Colors.white), width: 2),
                    boxShadow: [
                      BoxShadow(color: toneSurface(const Color(0xFFB0AA9C)), offset: Offset(0, 4)),
                      BoxShadow(color: Color(0x40000000), offset: Offset(0, 7), blurRadius: 8),
                    ],
                  ),
                  child: Icon(Icons.menu_rounded, size: 30, color: toneInk(const Color(0xFF1B2A5C))),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Center(
                  child: _StatusBanner(text: status, color: color),
                ),
              ),
              const SizedBox(width: 60), // keeps the banner centred
            ],
          ),
          Expanded(
            child: Align(
              alignment: const Alignment(0, -0.35),
              child: IgnorePointer(
                child: BannerToast(
                  text: banner?.text,
                  color: banner?.color == null ? AppColors.leaf : Color(banner!.color!.argb),
                ),
              ),
            ),
          ),
          // ---- Bottom: current player + dice ----
          Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.fromLTRB(10, 4, 8, 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [toneSurface(Colors.white), toneSurface(const Color(0xFFF6F3EC))],
                  ),
                  border: Border.all(color: color, width: 3.5),
                  boxShadow: [
                    BoxShadow(color: Color.lerp(color, Colors.black, 0.2)!, offset: const Offset(0, 5)),
                    const BoxShadow(color: Color(0x40000000), offset: Offset(0, 10), blurRadius: 12),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 70,
                      height: 70,
                      padding: const EdgeInsets.all(3.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color,
                        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 8)],
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [Colors.white, Color(current.color.lightArgb)]),
                        ),
                        child: ClipOval(
                          child: Portrait(
                            characterId: current.seat.characterId,
                            teamColor: current.color.argb,
                            showcase: true,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            current.seat.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 22,
                              color: toneInk(const Color(0xFF14213D)),
                            ),
                          ),
                          Text(
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            '${current.color.label} · Home ${current.finishedCount(finish)}/4'
                            '${controller.lastDice != null ? ' · rolled ${controller.lastDice}' : ''}',
                            style: TextStyle(
                              color: toneInk(const Color(0xFF4A5468)),
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _EmoteButton(onEmote: onEmote),
                    const SizedBox(width: 6),
                    TurnDice(
                      value: controller.lastDice,
                      enabled: controller.canRoll,
                      onTap: controller.requestRoll,
                      rolling: controller.phase == GamePhase.rollingDice,
                      skin: diceSkin,
                      secondsLeft: controller.secondsLeft,
                      totalSeconds: controller.turnSeconds,
                    ),
                  ],
                ),
              ),
              if (emote != null)
                Positioned(
                  left: 40,
                  top: -44,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: toneSurface(Colors.white),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: toneRim(AppColors.ink), width: 2),
                    ),
                    child: Text(emote!, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmoteButton extends StatelessWidget {
  const _EmoteButton({required this.onEmote});
  final ValueChanged<String> onEmote;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Quick emote',
      onSelected: onEmote,
      position: PopupMenuPosition.over,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      itemBuilder: (context) => [
        for (final e in const ['Nice move!', 'Oops!', 'Hurry up!', 'Good game!', 'So close!'])
          PopupMenuItem(
            value: e,
            child: Text(e, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
      ],
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [toneSurface(Colors.white), toneSurface(const Color(0xFFF1EFEA))],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: toneRim(Colors.white), width: 2),
          boxShadow: [BoxShadow(color: toneSurface(const Color(0xFFB9B2A4)), offset: Offset(0, 3))],
        ),
        child: Icon(Icons.sms_rounded, color: toneInk(const Color(0xFF1B2A5C)), size: 28),
      ),
    );
  }
}

/// Turn banner: team-coloured pill with a gold rim; text before ":" is gold.
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final split = text.indexOf(':');
    final shadow = Color.lerp(color, Colors.black, 0.55)!;
    final style = outlinedText(20, shadow: shadow);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Rays(flip: false),
        const SizedBox(width: 6),
        Flexible(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(color, Colors.white, 0.15)!, color, Color.lerp(color, Colors.black, 0.2)!],
              ),
              border: Border.all(color: const Color(0xFFFFD54A), width: 3),
              boxShadow: const [BoxShadow(color: Color(0x50000000), offset: Offset(0, 5), blurRadius: 8)],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: [
                    if (split > 0)
                      TextSpan(
                        text: text.substring(0, split + 1),
                        style: style.copyWith(color: const Color(0xFFFFE066)),
                      ),
                    TextSpan(text: split > 0 ? text.substring(split + 1) : text),
                  ],
                ),
                maxLines: 1,
                style: style,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        const _Rays(flip: true),
      ],
    );
  }
}

class _Rays extends StatelessWidget {
  const _Rays({required this.flip});
  final bool flip;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 18, height: 30, child: CustomPaint(painter: _RaysPainter(flip)));
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.flip);
  final bool flip;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0xFFFFD54A)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final x0 = flip ? 3.0 : s.width - 3;
    final dir = flip ? 1.0 : -1.0;
    canvas.drawLine(Offset(x0, s.height * 0.2), Offset(x0 + dir * 11, s.height * 0.05), p);
    canvas.drawLine(Offset(x0, s.height * 0.5), Offset(x0 + dir * 13, s.height * 0.5), p);
    canvas.drawLine(Offset(x0, s.height * 0.8), Offset(x0 + dir * 11, s.height * 0.95), p);
  }

  @override
  bool shouldRepaint(covariant _RaysPainter old) => old.flip != flip;
}

/// Final place of a player who is done, shown in their empty yard.
class _PlaceBadge extends StatelessWidget {
  const _PlaceBadge({required this.place, required this.name});
  final int place;
  final String name;

  static const _colors = [
    [Color(0xFFFFF0A0), Color(0xFFFFC21A), Color(0xFFE09000)],
    [Color(0xFFFFFFFF), Color(0xFFCBD3DF), Color(0xFF95A1B3)],
    [Color(0xFFFFD9B0), Color(0xFFDD9350), Color(0xFFA95F24)],
  ];

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$name finished ${GameController.placeLabel(place)}',
    excludeSemantics: true,
    child: FittedBox(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _colors[(place - 1).clamp(0, 2)],
          ),
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: const [BoxShadow(color: Color(0x55000000), offset: Offset(0, 3), blurRadius: 5)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events_rounded, size: 24, color: Color(0xFF4A2A06)),
            const SizedBox(width: 4),
            Text(
              GameController.placeLabel(place),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 21, color: Color(0xFF4A2A06)),
            ),
          ],
        ),
      ),
    ),
  );
}
