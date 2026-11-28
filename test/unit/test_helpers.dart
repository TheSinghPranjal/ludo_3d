import 'package:ludo_3d/features/game/domain/board_geometry/classic_board.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/domain/rules/rules_engine.dart';

final geometry = ClassicBoardGeometry();
final engine = RulesEngine(geometry);

List<PlayerSeat> seats(List<PlayerColor> colors, {SeatController controller = SeatController.human}) => [
      for (final c in colors) PlayerSeat(color: c, name: c.label, controller: controller),
    ];

GameState newGame({
  List<PlayerColor> colors = PlayerColor.values,
  LudoRules rules = LudoRules.classic,
  SeatController controller = SeatController.human,
}) =>
    engine.newGame(seats(colors, controller: controller), rules);

/// Places tokens explicitly. Unlisted colours keep their tokens.
GameState place(GameState s, Map<PlayerColor, List<int>> tokens, {PlayerColor? current}) {
  final players = [
    for (final p in s.players) tokens.containsKey(p.color) ? p.copyWith(tokens: tokens[p.color]) : p,
  ];
  final idx = current == null ? s.currentPlayerIndex : players.indexWhere((p) => p.color == current);
  return s.copyWith(players: players, currentPlayerIndex: idx);
}

/// Rolls [dice] and, if exactly one token is named, moves it.
MoveResult rollAndMove(GameState s, int dice, int tokenIndex) {
  final r = engine.applyRoll(s, dice);
  return engine.applyMove(r.state, TokenRef(s.currentPlayer.color, tokenIndex));
}
