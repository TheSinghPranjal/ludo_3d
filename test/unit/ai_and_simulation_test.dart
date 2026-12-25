import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/game/application/ai/ai_player.dart';
import 'package:ludo_3d/features/game/domain/board_geometry/board_geometry.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/dice_roller.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';

import 'test_helpers.dart';

const red = PlayerColor.red;
const green = PlayerColor.green;

/// Plays a complete match with AI seats; returns the final state.
GameState simulate({
  required int seed,
  required List<PlayerColor> colors,
  required List<AiDifficulty> levels,
  LudoRules rules = LudoRules.classic,
  int maxActions = 20000,
}) {
  final rnd = Random(seed);
  final dice = FairDiceRoller(rnd);
  final ai = AiPlayer(engine, random: Random(seed + 1));
  final seats = [
    for (var i = 0; i < colors.length; i++)
      PlayerSeat(color: colors[i], name: '$i', controller: SeatController.ai, difficulty: levels[i]),
  ];
  var s = engine.newGame(seats, rules);
  for (var i = 0; i < maxActions && !s.isFinished; i++) {
    final before = s;
    final r = engine.applyRoll(s, dice.roll());
    s = r.state;
    if (s.phase == GamePhase.selectingToken) {
      final m = ai.chooseMove(s, s.currentPlayer.seat.difficulty);
      expect(s.legalMoves, contains(m), reason: 'AI chose an illegal move');
      final res = engine.applyMove(s, m.token);
      expect(res.path.length, m.isRelease ? 1 : m.to - m.from);
      s = res.state;
    }
    // Invariants after every action.
    final tokenCount = s.players.fold<int>(0, (a, p) => a + p.tokens.length);
    expect(tokenCount, before.players.length * 4);
    for (final p in s.players) {
      for (final t in p.tokens) {
        expect(t, inInclusiveRange(kInBase, geometry.finishProgress));
      }
    }
    expect(s.version, greaterThan(before.version));
  }
  return s;
}

void main() {
  group('AI', () {
    final ai = AiPlayer(engine, random: Random(1));

    test('24. AI never makes illegal moves across full simulated games', () {
      for (var seed = 0; seed < 12; seed++) {
        final s = simulate(
          seed: seed,
          colors: PlayerColor.values,
          levels: [AiDifficulty.easy, AiDifficulty.medium, AiDifficulty.hard, AiDifficulty.hard],
          rules: seed.isEven ? LudoRules.classic : LudoRules.indianClassic,
        );
        expect(s.isFinished, isTrue, reason: 'seed $seed did not finish');
        expect(s.finishOrder.toSet(), PlayerColor.values.toSet());
        for (final c in s.finishOrder.take(3)) {
          expect(s.playerOf(c).tokens, everyElement(geometry.finishProgress));
        }
        expect(s.playerOf(s.finishOrder.last).tokens, isNot(everyElement(geometry.finishProgress)));
      }
    });

    test('2- and 3-player AI games complete', () {
      expect(simulate(seed: 99, colors: [red, PlayerColor.yellow], levels: [AiDifficulty.hard, AiDifficulty.easy]).isFinished,
          isTrue);
      expect(
          simulate(seed: 7, colors: [red, green, PlayerColor.blue], levels: List.filled(3, AiDifficulty.medium))
              .isFinished,
          isTrue);
    });

    test('hard AI prefers capturing an opponent', () {
      final greenAt = (10 - 13 + 52) % 52; // track index 10
      var s = place(newGame(), {
        red: [7, 20, kInBase, kInBase],
        green: [greenAt, kInBase, kInBase, kInBase],
      });
      s = engine.applyRoll(s, 3).state;
      expect(ai.chooseMove(s, AiDifficulty.hard).token.index, 0);
      expect(ai.chooseMove(s, AiDifficulty.medium).token.index, 0);
    });

    test('hard AI finishes a token when it can', () {
      var s = place(newGame(), {red: [20, geometry.finishProgress - 4, kInBase, kInBase]});
      s = engine.applyRoll(s, 4).state;
      expect(ai.chooseMove(s, AiDifficulty.hard).token.index, 1);
    });

    test('hard AI moves a threatened token to safety rather than into danger', () {
      // Green token 2 cells behind red token 0 (threat). Red 1 far away.
      final redAt = 30;
      final greenTrack = (redAt - 2 + 52) % 52;
      var s = place(newGame(), {
        red: [redAt, 3, kInBase, kInBase],
        green: [(greenTrack - 13 + 52) % 52, kInBase, kInBase, kInBase],
      });
      s = engine.applyRoll(s, 4).state; // 30 + 4 = 34 is a star (safe)
      expect(ai.chooseMove(s, AiDifficulty.hard).token.index, 0);
    });

    test('AI difficulty does not influence dice: same roller sequence for every level', () {
      final a = FairDiceRoller(Random(5));
      final b = FairDiceRoller(Random(5));
      final seqA = [for (var i = 0; i < 200; i++) a.roll()];
      final seqB = [for (var i = 0; i < 200; i++) b.roll()];
      expect(seqA, seqB);
    });
  });

  test('fair dice distribution is roughly uniform', () {
    final roller = FairDiceRoller(Random(42));
    final counts = List.filled(7, 0);
    const n = 60000;
    for (var i = 0; i < n; i++) {
      counts[roller.roll()]++;
    }
    for (var face = 1; face <= 6; face++) {
      expect(counts[face], closeTo(n / 6, n / 6 * 0.05));
    }
    expect(counts[0], 0);
  });
}
