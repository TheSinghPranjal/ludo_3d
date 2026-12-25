import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/game/domain/board_geometry/board_geometry.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/domain/rules/rules_engine.dart';

import 'test_helpers.dart';

const red = PlayerColor.red;
const green = PlayerColor.green;
const yellow = PlayerColor.yellow;
const blue = PlayerColor.blue;

void main() {
  final finish = geometry.finishProgress; // 56

  test('1. all tokens begin in their bases', () {
    final s = newGame();
    for (final p in s.players) {
      expect(p.tokens, everyElement(kInBase));
    }
    expect(s.phase, GamePhase.waitingForRoll);
    expect(s.currentPlayer.color, red);
  });

  test('2. a non-six cannot release a token', () {
    for (var d = 1; d <= 5; d++) {
      final r = engine.applyRoll(newGame(), d);
      expect(r.legalMoves, isEmpty);
      expect(r.turnPassed, isTrue);
      expect(r.state.currentPlayer.color, green);
    }
  });

  test('3. a six releases a token onto its start cell', () {
    final r = engine.applyRoll(newGame(), 6);
    expect(r.legalMoves.length, 4);
    expect(r.legalMoves.every((m) => m.isRelease && m.to == 0), isTrue);
    final m = engine.applyMove(r.state, const TokenRef(red, 2));
    expect(m.state.playerOf(red).tokens, [kInBase, kInBase, 0, kInBase]);
    expect(m.path, [0]);
  });

  test('3b. any roll releases when sixRequiredToRelease is off', () {
    final s = newGame(rules: LudoRules.classic.copyWith(sixRequiredToRelease: false));
    final r = engine.applyRoll(s, 3);
    expect(r.legalMoves.length, 4);
  });

  test('4. a six grants an extra roll when enabled, not when disabled', () {
    final on = rollAndMove(newGame(), 6, 0);
    expect(on.extraTurn, isTrue);
    expect(on.state.currentPlayer.color, red);
    final off = rollAndMove(newGame(rules: LudoRules.classic.copyWith(extraRollOnSix: false)), 6, 0);
    expect(off.extraTurn, isFalse);
    expect(off.state.currentPlayer.color, green);
  });

  test('5. all legal tokens are identified', () {
    final s = place(newGame(), {red: [kInBase, 10, 54, finish]});
    final moves = engine.applyRoll(s, 2).legalMoves;
    expect(moves.map((m) => m.token.index).toSet(), {1, 2});
    final six = engine.applyRoll(s, 6).legalMoves;
    expect(six.map((m) => m.token.index).toSet(), {0, 1}); // 54+6 overshoots
  });

  test('6. an illegal token cannot be selected', () {
    final s = place(newGame(), {red: [kInBase, 10, kInBase, kInBase]});
    final r = engine.applyRoll(s, 3);
    expect(() => engine.applyMove(r.state, const TokenRef(red, 0)), throwsA(isA<IllegalActionException>()));
    expect(() => engine.applyMove(r.state, const TokenRef(green, 0)), throwsA(isA<IllegalActionException>()));
  });

  test('7/8. a token advances exactly the rolled number of cells, one cell per step', () {
    final s = place(newGame(), {red: [5, kInBase, kInBase, kInBase]});
    final m = rollAndMove(s, 4, 0);
    expect(m.state.playerOf(red).tokens[0], 9);
    expect(m.path, [6, 7, 8, 9]);
  });

  test('9/10. each colour follows its own direction and wraps the track', () {
    final s = place(newGame(), {green: [37, kInBase, kInBase, kInBase]}, current: green);
    final m = rollAndMove(s, 5, 0);
    final cells = [for (final p in m.path) geometry.cellForProgress(green, p)];
    expect(cells.map((c) => c.index).toList(), [51, 0, 1, 2, 3]);
  });

  test('11/12. home-lane entry is correct and only into own lane', () {
    final s = place(newGame(), {yellow: [48, kInBase, kInBase, kInBase]}, current: yellow);
    final m = rollAndMove(s, 5, 0);
    final cells = [for (final p in m.path) geometry.cellForProgress(yellow, p)];
    expect(cells[0], CellId.track((26 + 49) % 52));
    expect(cells[1], CellId.track((26 + 50) % 52));
    expect(cells[2], const CellId.lane(yellow, 0));
    expect(cells[4], const CellId.lane(yellow, 2));
  });

  test('13. safe squares prevent capture', () {
    // Green token on track index 8 (a star). Red token lands there.
    final greenProgress = (8 - 13 + 52) % 52; // 47
    final s = place(newGame(), {red: [5, kInBase, kInBase, kInBase], green: [greenProgress, kInBase, kInBase, kInBase]});
    final m = rollAndMove(s, 3, 0);
    expect(m.captured, isEmpty);
    expect(m.state.playerOf(green).tokens[0], greenProgress);
  });

  test('14/15. enemy tokens on normal squares are captured and return to base', () {
    final greenProgress = (10 - 13 + 52) % 52; // track 10
    final s = place(newGame(), {
      red: [7, kInBase, kInBase, kInBase],
      green: [greenProgress, greenProgress, kInBase, kInBase],
    });
    final m = rollAndMove(s, 3, 0);
    expect(m.captured, [const TokenRef(green, 0), const TokenRef(green, 1)]);
    expect(m.state.playerOf(green).tokens, everyElement(kInBase));
    expect(m.extraTurn, isTrue);
    expect(m.state.playerOf(red).captures, 2);
  });

  test('16. friendly stacking follows the rule set', () {
    final base = {red: [3, 5, kInBase, kInBase]};
    final allowed = engine.applyRoll(place(newGame(), base), 2).legalMoves;
    expect(allowed.map((m) => m.token.index), contains(0));
    final noStack = place(newGame(rules: LudoRules.classic.copyWith(friendlyStacking: false)), base);
    final denied = engine.applyRoll(noStack, 2).legalMoves;
    expect(denied.map((m) => m.token.index), isNot(contains(0)));
  });

  test('17. blockades cannot be passed, landed on or captured when enabled', () {
    final greenAt = (10 - 13 + 52) % 52;
    final tokens = {
      red: [7, kInBase, kInBase, kInBase],
      green: [greenAt, greenAt, kInBase, kInBase],
    };
    final withBlockade = place(newGame(rules: LudoRules.indianClassic), tokens);
    expect(engine.applyRoll(withBlockade, 3).legalMoves, isEmpty); // land
    expect(engine.applyRoll(withBlockade, 5).legalMoves, isEmpty); // pass
    final withoutBlockade = place(newGame(), tokens);
    expect(engine.applyRoll(withoutBlockade, 5).legalMoves, isNotEmpty);
  });

  test('17b. enemy tokens may coexist on safe squares', () {
    final greenProgress = (8 - 13 + 52) % 52;
    final s = place(newGame(), {red: [5, kInBase, kInBase, kInBase], green: [greenProgress, kInBase, kInBase, kInBase]});
    final m = rollAndMove(s, 3, 0);
    expect(m.state.playerOf(red).tokens[0], 8);
    expect(m.state.playerOf(green).tokens[0], greenProgress);
  });

  test('18. exact-number finishing', () {
    final s = place(newGame(), {red: [finish - 3, kInBase, kInBase, kInBase]});
    for (final d in [1, 2, 3]) {
      expect(engine.applyRoll(s, d).legalMoves, isNotEmpty, reason: 'roll $d');
    }
    for (final d in [4, 5]) {
      expect(engine.applyRoll(s, d).legalMoves, isEmpty, reason: 'roll $d');
    }
    final loose = place(newGame(rules: LudoRules.classic.copyWith(exactFinish: false)), {red: [finish - 3, kInBase, kInBase, kInBase]});
    expect(engine.applyRoll(loose, 5).legalMoves.single.to, finish);
  });

  test('19. finished tokens cannot move again', () {
    final s = place(newGame(), {red: [finish, 2, kInBase, kInBase]});
    final moves = engine.applyRoll(s, 1).legalMoves;
    expect(moves.map((m) => m.token.index), [1]);
  });

  test('20. a player wins only after all four tokens finish', () {
    final s = place(newGame(colors: [red, yellow]), {red: [finish, finish, finish - 2, finish - 1]});
    final m1 = rollAndMove(s, 1, 3);
    expect(m1.place, isNull);
    expect(m1.finishedToken, isTrue);
    expect(m1.state.phase, GamePhase.waitingForRoll);
    final m2 = rollAndMove(m1.state, 2, 2);
    expect(m2.place, 1);
    expect(m2.state.finishOrder, [red, yellow], reason: 'two players: the other one is last');
    expect(m2.state.phase, GamePhase.gameFinished);
    expect(() => engine.applyRoll(m2.state, 3), throwsA(isA<IllegalActionException>()));
  });

  test('20b. four players: play goes on until three are home, the fourth is last', () {
    const green = PlayerColor.green, blue = PlayerColor.blue;
    final almost = [finish, finish, finish, finish - 6];
    var s = place(newGame(), {red: almost, green: almost, yellow: almost, blue: [3, kInBase, kInBase, kInBase]});
    final first = rollAndMove(s, 6, 3);
    expect(first.place, 1);
    expect(first.extraTurn, isFalse, reason: 'no bonus roll once everything is home');
    expect(first.state.isFinished, isFalse);
    expect(first.state.winner, red);
    s = first.state;
    expect(s.currentPlayer.color, green);
    s = engine.applyRoll(s, 1).state;
    s = engine.applyMove(s, s.legalMoves.first.token).state;
    s = engine.applyRoll(s, 1).state; // yellow
    s = engine.applyMove(s, s.legalMoves.first.token).state;
    s = rollAndMove(s, 1, 0).state; // blue
    expect(s.currentPlayer.color, green, reason: 'red is skipped');
    s = GameState.fromJson(s.toJson());
    expect(s.finishOrder, [red], reason: 'places survive save and resume');

    s = place(s, {green: almost, yellow: almost});
    final second = rollAndMove(s, 6, 3);
    expect(second.place, 2);
    expect(second.state.isFinished, isFalse);
    final third = rollAndMove(second.state, 6, 3);
    expect(third.place, 3);
    expect(third.state.isFinished, isTrue);
    expect(third.state.finishOrder, [red, green, yellow, blue]);
    expect(engine.standings(third.state).map((p) => p.color), [red, green, yellow, blue]);
  });

  test('21. no legal move passes the turn automatically', () {
    final r = engine.applyRoll(newGame(colors: [red, yellow]), 4);
    expect(r.turnPassed, isTrue);
    expect(r.state.currentPlayer.color, yellow);
    expect(r.state.phase, GamePhase.waitingForRoll);
  });

  test('21b. a six with no legal move still grants another roll', () {
    final s = place(newGame(), {red: [finish, finish, finish, finish - 3]});
    final r = engine.applyRoll(s, 6);
    expect(r.extraRollWithoutMove, isTrue);
    expect(r.state.currentPlayer.color, red);
  });

  test('22. extra roll after capture and after finishing', () {
    final s = place(newGame(), {red: [finish - 2, kInBase, kInBase, kInBase]});
    expect(rollAndMove(s, 2, 0).extraTurn, isTrue);
    final noBonus = place(newGame(rules: LudoRules.classic.copyWith(extraRollOnFinish: false)),
        {red: [finish - 2, kInBase, kInBase, kInBase]});
    expect(rollAndMove(noBonus, 2, 0).extraTurn, isFalse);
  });

  test('23. three consecutive sixes forfeit the turn when enabled', () {
    var s = place(newGame(), {red: [5, kInBase, kInBase, kInBase]});
    s = rollAndMove(s, 6, 0).state;
    s = rollAndMove(s, 6, 0).state;
    expect(s.consecutiveSixes, 2);
    final third = engine.applyRoll(s, 6);
    expect(third.forfeitedThreeSixes, isTrue);
    expect(third.state.currentPlayer.color, green);
    expect(third.state.consecutiveSixes, 0);

    var t = place(newGame(rules: LudoRules.classic.copyWith(threeSixesForfeit: false)), {red: [5, kInBase, kInBase, kInBase]});
    t = rollAndMove(t, 6, 0).state;
    t = rollAndMove(t, 6, 0).state;
    expect(engine.applyRoll(t, 6).forfeitedThreeSixes, isFalse);
  });

  test('rolling is rejected while a token must be selected', () {
    final r = engine.applyRoll(newGame(), 6);
    expect(() => engine.applyRoll(r.state, 2), throwsA(isA<IllegalActionException>()));
  });

  test('2-player and 3-player games rotate only through seated colours', () {
    var s = newGame(colors: [red, yellow]);
    s = engine.applyRoll(s, 1).state;
    expect(s.currentPlayer.color, yellow);
    s = engine.applyRoll(s, 1).state;
    expect(s.currentPlayer.color, red);
    var t = newGame(colors: [blue, red, green]);
    expect(t.players.map((p) => p.color), [red, green, blue]);
    t = engine.applyRoll(engine.applyRoll(t, 1).state, 1).state;
    expect(t.currentPlayer.color, blue);
  });

  test('state survives a JSON round trip', () {
    final s = rollAndMove(newGame(), 6, 1).state;
    final back = GameState.fromJson(s.toJson());
    expect(back.toJson(), s.toJson());
  });
}
