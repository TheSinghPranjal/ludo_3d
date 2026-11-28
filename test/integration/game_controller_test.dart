import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/core/audio/audio_service.dart';
import 'package:ludo_3d/features/game/application/ai/ai_player.dart';
import 'package:ludo_3d/features/game/application/game_controller.dart';
import 'package:ludo_3d/features/game/application/match_config.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/dice_roller.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/domain/rules/rules_engine.dart';
import 'package:ludo_3d/features/game/rendering/animation/tween_runner.dart';
import 'package:ludo_3d/features/game/rendering/ludo_board_renderer.dart';

import '../unit/test_helpers.dart';

/// Renderer double: completes every animation instantly and records calls.
class FakeRenderer extends ChangeNotifier implements LudoBoardRenderer {
  final List<int> diceShown = [];
  final List<MoveResult> moves = [];
  Set<TokenRef> selectable = {};
  GameState? lastSynced;
  int rollsInFlight = 0;
  int maxConcurrentRolls = 0;
  Completer<void>? holdRoll;

  @override
  Future<void> load(RenderSetup setup) async {}
  @override
  void syncState(GameState state, {bool animate = false}) => lastSynced = state;
  @override
  Future<void> moveDiceTo(PlayerColor color) async {}
  @override
  Future<void> rollDice(int value, PlayerColor color) async {
    rollsInFlight++;
    maxConcurrentRolls = max(maxConcurrentRolls, rollsInFlight);
    diceShown.add(value);
    if (holdRoll != null) await holdRoll!.future;
    rollsInFlight--;
  }

  @override
  Future<void> animateMove(MoveResult result, {void Function(MoveFx fx)? onFx}) async {
    for (var i = 0; i < result.path.length; i++) {
      onFx?.call(MoveFx.hop);
      onFx?.call(MoveFx.land);
    }
    moves.add(result);
  }

  @override
  void setSelectableTokens(Set<TokenRef> tokens) => selectable = tokens;
  @override
  Future<void> celebrateSix(PlayerColor color) async {}
  @override
  Future<void> playVictory(PlayerColor color) async {}
  @override
  TokenRef? pickToken(Offset position) => selectable.isEmpty ? null : selectable.first;
  @override
  bool hitDice(Offset position) => true;
  @override
  double zoom = 1;
  @override
  void setViewportInsets(EdgeInsets insets) {}
  @override
  Widget buildView({Key? key, ValueChanged<Offset>? onTap}) => const SizedBox();
}

const fast = AnimationConfig(speed: 1000);

GameController makeController({
  required List<PlayerSeat> seats,
  required FakeRenderer renderer,
  DiceRoller? dice,
  MatchMode mode = MatchMode.vsComputer,
  bool autoMove = false,
  bool privacy = true,
}) =>
    GameController(
      config: MatchConfig(mode: mode, seats: seats, rules: LudoRules.classic),
      engine: RulesEngine(geometry),
      renderer: renderer,
      audio: AudioService(enabled: false),
      dice: dice,
      ai: AiPlayer(RulesEngine(geometry), random: Random(4)),
      animation: fast,
      autoMoveSingleOption: autoMove,
      passPlayPrivacy: privacy,
    );

Future<void> pumpUntil(bool Function() done, {int maxIterations = 200000}) async {
  for (var i = 0; i < maxIterations && !done(); i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('AI vs AI: complete 4-player match through the controller; visuals match engine dice', () async {
    final r = FakeRenderer();
    final seats = [
      for (final c in PlayerColor.values)
        PlayerSeat(color: c, name: c.label, controller: SeatController.ai, difficulty: AiDifficulty.hard),
    ];
    final c = makeController(seats: seats, renderer: r, dice: FairDiceRoller(Random(11)));
    PlayerColor? winner;
    c.onFinished.listen((w) => winner = w);
    await c.start();
    await pumpUntil(() => winner != null);
    expect(winner, isNotNull);
    expect(c.state.isFinished, isTrue);
    expect(c.state.playerOf(winner!).tokens, everyElement(geometry.finishProgress));
    // Every dice value shown equals the value recorded by the engine, in order.
    expect(r.diceShown, [for (final h in c.state.history) h.dice]);
    // Every animated hop corresponds to exactly one logical step.
    for (final m in r.moves) {
      expect(m.path.length, m.move.isRelease ? 1 : m.move.to - m.move.from);
    }
    c.dispose();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('rapid repeated roll taps only roll once', () async {
    final r = FakeRenderer()..holdRoll = Completer<void>();
    final c = makeController(
      seats: seats([PlayerColor.red, PlayerColor.yellow]),
      renderer: r,
      dice: ScriptedDiceRoller([3, 3, 3, 3]),
    );
    await c.start();
    expect(c.canRoll, isTrue);
    unawaited(c.requestRoll());
    unawaited(c.requestRoll());
    unawaited(c.requestRoll());
    c.onBoardTap(Offset.zero);
    await pumpUntil(() => false, maxIterations: 50);
    expect(r.diceShown.length, 1);
    expect(r.maxConcurrentRolls, 1);
    expect(c.canRoll, isFalse);
    r.holdRoll!.complete();
    c.dispose();
  });

  test('human selects a highlighted token; non-highlighted taps are ignored', () async {
    final r = FakeRenderer();
    final c = makeController(
      seats: [
        const PlayerSeat(color: PlayerColor.red, name: 'Me', controller: SeatController.human),
        const PlayerSeat(color: PlayerColor.yellow, name: 'Bot', controller: SeatController.ai),
      ],
      renderer: r,
      dice: ScriptedDiceRoller([6, 2, 1]),
    );
    await c.start();
    await c.requestRoll();
    expect(c.phase, GamePhase.selectingToken);
    expect(r.selectable.length, 4);
    await c.selectToken(const TokenRef(PlayerColor.yellow, 0)); // not mine
    expect(c.phase, GamePhase.selectingToken);
    await c.selectToken(const TokenRef(PlayerColor.red, 2));
    await pumpUntil(() => c.canRoll);
    expect(c.state.playerOf(PlayerColor.red).tokens[2], 0);
    expect(c.state.currentPlayer.color, PlayerColor.red); // bonus roll after six
    c.dispose();
  });

  test('pass & play shows the handover screen between different humans', () async {
    final r = FakeRenderer();
    final c = makeController(
      seats: seats([PlayerColor.red, PlayerColor.yellow]),
      renderer: r,
      mode: MatchMode.passAndPlay,
      dice: ScriptedDiceRoller([2, 2, 2]),
    );
    await c.start();
    expect(c.awaitingHandover, isNull); // first player starts directly
    await c.requestRoll(); // no moves → passes to yellow
    await pumpUntil(() => c.awaitingHandover != null);
    expect(c.awaitingHandover, PlayerColor.yellow);
    expect(c.canRoll, isFalse);
    c.confirmHandover();
    expect(c.canRoll, isTrue);
    c.dispose();
  });

  test('resuming a saved state mid-selection restores highlights', () async {
    final r = FakeRenderer();
    var s = newGame(colors: [PlayerColor.red, PlayerColor.yellow]);
    s = engine.applyRoll(s, 6).state;
    final c = GameController(
      config: MatchConfig(mode: MatchMode.vsComputer, seats: seats([PlayerColor.red, PlayerColor.yellow]), rules: LudoRules.classic),
      engine: engine,
      renderer: r,
      audio: AudioService(enabled: false),
      animation: fast,
      autoMoveSingleOption: false,
      resumeFrom: GameState.fromJson(s.toJson()),
    );
    await c.start();
    expect(c.phase, GamePhase.selectingToken);
    expect(r.selectable.length, 4);
    expect(c.canSelect, isTrue);
    c.dispose();
  });
}
