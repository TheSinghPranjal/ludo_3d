import '../board_geometry/board_geometry.dart';
import '../models/game_state.dart';
import '../models/player_color.dart';
import 'ludo_rules.dart';

/// Thrown when an action is not allowed in the current state.
class IllegalActionException implements Exception {
  IllegalActionException(this.message);
  final String message;

  @override
  String toString() => 'IllegalActionException: $message';
}

/// Outcome of applying a dice roll.
class RollResult {
  const RollResult({
    required this.state,
    required this.dice,
    required this.legalMoves,
    this.forfeitedThreeSixes = false,
    this.turnPassed = false,
    this.extraRollWithoutMove = false,
  });

  final GameState state;
  final int dice;
  final List<Move> legalMoves;

  /// Third six in a row – turn forfeited.
  final bool forfeitedThreeSixes;

  /// No legal move and the turn moved to the next player.
  final bool turnPassed;

  /// No legal move but a six grants another roll.
  final bool extraRollWithoutMove;
}

/// Outcome of applying a move.
class MoveResult {
  const MoveResult({
    required this.state,
    required this.move,
    required this.dice,
    required this.path,
    required this.captured,
    required this.finishedToken,
    required this.extraTurn,
    this.place,
  });

  final GameState state;
  final Move move;
  final int dice;

  /// Progress values stepped on, in order. One entry per visual hop.
  final List<int> path;

  /// Opponent tokens sent back to base.
  final List<TokenRef> captured;
  final bool finishedToken;
  final bool extraTurn;

  /// 1 for the winner, 2 for second… when this move brought the player's last
  /// token home; otherwise null.
  final int? place;
}

/// Pure, deterministic Ludo rules. No Flutter, no rendering, no randomness.
class RulesEngine {
  RulesEngine(this.geometry);

  final BoardGeometry geometry;

  int get finish => geometry.finishProgress;

  /// Creates a new match. Seats are ordered by the board's clockwise seat order.
  GameState newGame(List<PlayerSeat> seats, LudoRules rules, {int firstPlayer = 0}) {
    if (seats.length < 2 || seats.length > geometry.seats.length) {
      throw ArgumentError('Player count must be 2..${geometry.seats.length}');
    }
    final colors = seats.map((s) => s.color).toSet();
    if (colors.length != seats.length) throw ArgumentError('Duplicate seat colours');
    final ordered = [...seats]..sort((a, b) => geometry.seats.indexOf(a.color).compareTo(geometry.seats.indexOf(b.color)));
    return GameState(
      rules: rules,
      players: List.unmodifiable([
        for (final s in ordered)
          PlayerState(seat: s, tokens: List.unmodifiable(List.filled(geometry.tokensPerPlayer, kInBase))),
      ]),
      currentPlayerIndex: firstPlayer % ordered.length,
      phase: GamePhase.waitingForRoll,
    );
  }

  // ---------------------------------------------------------------------------
  // Occupancy helpers

  /// Track index → tokens on it (shared circuit only).
  Map<int, List<TokenRef>> trackOccupancy(GameState s) {
    final map = <int, List<TokenRef>>{};
    for (final p in s.players) {
      for (var i = 0; i < p.tokens.length; i++) {
        final prog = p.tokens[i];
        if (prog >= 0 && prog <= geometry.lastTrackProgress) {
          final idx = (geometry.startIndex(p.color) + prog) % geometry.trackLength;
          (map[idx] ??= []).add(TokenRef(p.color, i));
        }
      }
    }
    return map;
  }

  int trackIndexOf(PlayerColor color, int progress) =>
      (geometry.startIndex(color) + progress) % geometry.trackLength;

  bool _isEnemyBlockade(List<TokenRef>? occupants, PlayerColor mover) {
    if (occupants == null) return false;
    final counts = <PlayerColor, int>{};
    for (final t in occupants) {
      if (t.color != mover) counts[t.color] = (counts[t.color] ?? 0) + 1;
    }
    return counts.values.any((c) => c >= 2);
  }

  bool isSafeTrackIndex(GameState s, int trackIndex) =>
      s.rules.safeSquaresEnabled && geometry.safeTrackIndices.contains(trackIndex);

  // ---------------------------------------------------------------------------
  // Legal moves

  /// Destination progress for a token, or null when illegal.
  int? destinationFor(GameState s, PlayerColor color, int from, int dice) {
    if (dice < 1 || dice > 6) return null;
    if (from == finish) return null;
    final rules = s.rules;
    final occ = trackOccupancy(s);

    int to;
    if (from == kInBase) {
      if (rules.sixRequiredToRelease && dice != 6) return null;
      to = 0;
    } else {
      to = from + dice;
      if (to > finish) {
        if (rules.exactFinish) return null;
        to = finish;
      }
      // Blockades block passing over intermediate track cells.
      if (rules.blockades) {
        for (var p = from + 1; p < to && p <= geometry.lastTrackProgress; p++) {
          if (_isEnemyBlockade(occ[trackIndexOf(color, p)], color)) return null;
        }
      }
    }

    if (to <= geometry.lastTrackProgress) {
      final occupants = occ[trackIndexOf(color, to)] ?? const [];
      final own = occupants.where((t) => t.color == color).length;
      if (own > 0 && !rules.friendlyStacking) return null;
      if (rules.blockades && _isEnemyBlockade(occupants, color)) return null;
    }
    return to;
  }

  List<Move> legalMoves(GameState s, int dice, {PlayerColor? color}) {
    final player = color == null ? s.currentPlayer : s.playerOf(color);
    final moves = <Move>[];
    for (var i = 0; i < player.tokens.length; i++) {
      final from = player.tokens[i];
      final to = destinationFor(s, player.color, from, dice);
      if (to != null) moves.add(Move(token: TokenRef(player.color, i), from: from, to: to));
    }
    return moves;
  }

  // ---------------------------------------------------------------------------
  // Transitions

  /// Next seat clockwise that is still playing.
  int _nextIndex(GameState s) {
    var i = s.currentPlayerIndex;
    do {
      i = (i + 1) % s.players.length;
    } while (s.finishOrder.contains(s.players[i].color) && i != s.currentPlayerIndex);
    return i;
  }

  RollResult applyRoll(GameState s, int dice) {
    if (s.phase != GamePhase.waitingForRoll) {
      throw IllegalActionException('Cannot roll during ${s.phase.name}');
    }
    if (dice < 1 || dice > 6) throw IllegalActionException('Invalid dice value $dice');

    final player = s.currentPlayer;
    final sixes = dice == 6 ? s.consecutiveSixes + 1 : 0;
    final players = [...s.players];
    if (dice == 6) {
      players[s.currentPlayerIndex] = player.copyWith(sixes: player.sixes + 1);
    }
    final record = MoveRecord(turn: s.turnNumber, color: player.color, dice: dice);

    if (s.rules.threeSixesForfeit && sixes >= 3) {
      final next = s.copyWith(
        players: players,
        currentPlayerIndex: _nextIndex(s),
        phase: GamePhase.waitingForRoll,
        diceValue: () => dice,
        consecutiveSixes: 0,
        legalMoves: const [],
        history: [...s.history, record],
        turnNumber: s.turnNumber + 1,
        version: s.version + 1,
      );
      return RollResult(state: next, dice: dice, legalMoves: const [], forfeitedThreeSixes: true, turnPassed: true);
    }

    final withDice = s.copyWith(players: players, consecutiveSixes: sixes, diceValue: () => dice);
    final moves = legalMoves(withDice, dice);
    if (moves.isEmpty) {
      final bonus = dice == 6 && s.rules.extraRollOnSix;
      final next = withDice.copyWith(
        currentPlayerIndex: bonus ? s.currentPlayerIndex : _nextIndex(s),
        phase: GamePhase.waitingForRoll,
        consecutiveSixes: bonus ? sixes : 0,
        legalMoves: const [],
        history: [...s.history, record],
        turnNumber: bonus ? s.turnNumber : s.turnNumber + 1,
        version: s.version + 1,
      );
      return RollResult(
        state: next,
        dice: dice,
        legalMoves: const [],
        turnPassed: !bonus,
        extraRollWithoutMove: bonus,
      );
    }

    final next = withDice.copyWith(
      phase: GamePhase.selectingToken,
      legalMoves: moves,
      version: s.version + 1,
    );
    return RollResult(state: next, dice: dice, legalMoves: moves);
  }

  MoveResult applyMove(GameState s, TokenRef token) {
    if (s.phase != GamePhase.selectingToken) {
      throw IllegalActionException('Cannot move during ${s.phase.name}');
    }
    if (token.color != s.currentPlayer.color) {
      throw IllegalActionException('Not ${token.color.name}\'s turn');
    }
    final move = s.legalMoves.where((m) => m.token == token).firstOrNull;
    if (move == null) throw IllegalActionException('Token $token has no legal move');
    final dice = s.diceValue!;

    final path = move.isRelease ? [0] : [for (var p = move.from + 1; p <= move.to; p++) p];

    final players = [...s.players];
    final moverIdx = s.currentPlayerIndex;
    final mover = players[moverIdx];
    final tokens = [...mover.tokens]..[token.index] = move.to;

    // Captures.
    final captured = <TokenRef>[];
    if (move.to <= geometry.lastTrackProgress) {
      final idx = trackIndexOf(mover.color, move.to);
      if (!isSafeTrackIndex(s, idx)) {
        final occ = trackOccupancy(s)[idx] ?? const [];
        final enemies = occ.where((t) => t.color != mover.color).toList();
        final blockedByBlockade =
            s.rules.blockades && s.rules.blockadeProtectsFromCapture && _isEnemyBlockade(enemies, mover.color);
        if (!blockedByBlockade) captured.addAll(enemies);
      }
    }
    for (var i = 0; i < players.length; i++) {
      final victims = captured.where((c) => c.color == players[i].color).toList();
      if (victims.isEmpty) continue;
      final t = [...players[i].tokens];
      for (final v in victims) {
        t[v.index] = kInBase;
      }
      players[i] = players[i].copyWith(tokens: t);
    }
    players[moverIdx] = mover.copyWith(tokens: tokens, captures: mover.captures + captured.length);

    final finished = move.to == finish;
    final won = tokens.every((p) => p == finish);
    final record = MoveRecord(turn: s.turnNumber, color: mover.color, dice: dice, move: move, captured: captured);

    if (won) {
      // The player leaves the turn order; bonus rolls would be useless. When
      // a single player remains, they take the last place and the match ends.
      final order = [...s.finishOrder, mover.color];
      final left = [for (final p in players) if (!order.contains(p.color)) p.color];
      final over = left.length <= 1;
      final after = s.copyWith(players: players, finishOrder: over ? [...order, ...left] : order);
      final next = after.copyWith(
        currentPlayerIndex: over ? moverIdx : _nextIndex(after),
        phase: over ? GamePhase.gameFinished : GamePhase.waitingForRoll,
        consecutiveSixes: 0,
        legalMoves: const [],
        history: [...s.history, record],
        turnNumber: over ? s.turnNumber : s.turnNumber + 1,
        version: s.version + 1,
      );
      return MoveResult(
        state: next,
        move: move,
        dice: dice,
        path: path,
        captured: captured,
        finishedToken: true,
        extraTurn: false,
        place: order.length,
      );
    }

    final extra = (dice == 6 && s.rules.extraRollOnSix) ||
        (captured.isNotEmpty && s.rules.extraRollOnCapture) ||
        (finished && s.rules.extraRollOnFinish);
    final next = s.copyWith(
      players: players,
      currentPlayerIndex: extra ? moverIdx : _nextIndex(s),
      phase: GamePhase.waitingForRoll,
      consecutiveSixes: extra && dice == 6 ? s.consecutiveSixes : 0,
      legalMoves: const [],
      history: [...s.history, record],
      turnNumber: extra ? s.turnNumber : s.turnNumber + 1,
      version: s.version + 1,
    );
    return MoveResult(
      state: next,
      move: move,
      dice: dice,
      path: path,
      captured: captured,
      finishedToken: finished,
      extraTurn: extra,
    );
  }

  /// The move played for someone who ran out of time: a capture if there is
  /// one, else a token reaching home, else one leaving base, else the first
  /// movable token.
  Move timeoutMove(GameState s) {
    final moves = s.legalMoves;
    return moves.where((m) => applyMove(s, m.token).captured.isNotEmpty).firstOrNull ??
        moves.where((m) => m.to == finish).firstOrNull ??
        moves.where((m) => m.isRelease).firstOrNull ??
        moves.first;
  }

  /// Players in finishing order; anyone still playing follows, ranked by
  /// finished tokens and then total progress.
  List<PlayerState> standings(GameState s) {
    int score(PlayerState p) => p.tokens.fold(0, (a, t) => a + (t < 0 ? 0 : t + 1));
    final list = [for (final p in s.players) if (!s.finishOrder.contains(p.color)) p];
    list.sort((a, b) {
      final f = b.finishedCount(finish).compareTo(a.finishedCount(finish));
      return f != 0 ? f : score(b).compareTo(score(a));
    });
    return [for (final c in s.finishOrder) s.playerOf(c), ...list];
  }
}
