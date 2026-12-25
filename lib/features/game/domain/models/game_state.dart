import '../board_geometry/board_geometry.dart';
import '../rules/ludo_rules.dart';
import 'player_color.dart';

/// Lifecycle phases. The rules engine itself only ever produces
/// [waitingForRoll], [selectingToken] and [gameFinished]; the other phases are
/// presentation phases driven by the game controller while it animates.
enum GamePhase {
  waitingForPlayers,
  waitingForRoll,
  rollingDice,
  displayingDiceResult,
  selectingToken,
  movingToken,
  resolvingCapture,
  checkingHome,
  switchingTurn,
  gameFinished,
}

enum AiDifficulty { easy, medium, hard }

enum SeatController { human, ai, remote }

/// Static description of a seat in a match.
class PlayerSeat {
  const PlayerSeat({
    required this.color,
    required this.name,
    required this.controller,
    this.characterId = 'panda',
    this.difficulty = AiDifficulty.medium,
    this.playerId,
  });

  final PlayerColor color;
  final String name;
  final SeatController controller;
  final String characterId;
  final AiDifficulty difficulty;

  /// Player id in a Wi-Fi match (null for local seats).
  final String? playerId;

  bool get isAi => controller == SeatController.ai;
  bool get isHuman => controller == SeatController.human;

  Map<String, dynamic> toJson() => {
        'color': color.name,
        'name': name,
        'controller': controller.name,
        'characterId': characterId,
        'difficulty': difficulty.name,
        'playerId': playerId,
      };

  factory PlayerSeat.fromJson(Map<String, dynamic> j) => PlayerSeat(
        color: PlayerColor.values.byName(j['color'] as String),
        name: j['name'] as String,
        controller: SeatController.values.byName(j['controller'] as String),
        characterId: j['characterId'] as String? ?? 'panda',
        difficulty: AiDifficulty.values.byName(j['difficulty'] as String? ?? 'medium'),
        playerId: j['playerId'] as String?,
      );
}

/// Dynamic per-player state.
class PlayerState {
  const PlayerState({required this.seat, required this.tokens, this.captures = 0, this.sixes = 0});

  final PlayerSeat seat;

  /// Progress of each token (see [kInBase] convention).
  final List<int> tokens;
  final int captures;
  final int sixes;

  PlayerColor get color => seat.color;

  int finishedCount(int finishProgress) => tokens.where((p) => p == finishProgress).length;

  PlayerState copyWith({List<int>? tokens, int? captures, int? sixes}) => PlayerState(
        seat: seat,
        tokens: List.unmodifiable(tokens ?? this.tokens),
        captures: captures ?? this.captures,
        sixes: sixes ?? this.sixes,
      );

  Map<String, dynamic> toJson() =>
      {'seat': seat.toJson(), 'tokens': tokens, 'captures': captures, 'sixes': sixes};

  factory PlayerState.fromJson(Map<String, dynamic> j) => PlayerState(
        seat: PlayerSeat.fromJson(Map<String, dynamic>.from(j['seat'] as Map)),
        tokens: List.unmodifiable((j['tokens'] as List).cast<int>()),
        captures: j['captures'] as int? ?? 0,
        sixes: j['sixes'] as int? ?? 0,
      );
}

/// Identifies a single token.
class TokenRef {
  const TokenRef(this.color, this.index);
  final PlayerColor color;
  final int index;

  @override
  bool operator ==(Object other) => other is TokenRef && other.color == color && other.index == index;

  @override
  int get hashCode => Object.hash(color, index);

  @override
  String toString() => '${color.name}#$index';
}

/// A legal move for the current dice value.
class Move {
  const Move({required this.token, required this.from, required this.to});
  final TokenRef token;
  final int from;
  final int to;

  bool get isRelease => from == kInBase;

  @override
  bool operator ==(Object other) => other is Move && other.token == token && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(token, from, to);

  @override
  String toString() => 'Move($token $from→$to)';

  Map<String, dynamic> toJson() => {'color': token.color.name, 'index': token.index, 'from': from, 'to': to};

  factory Move.fromJson(Map<String, dynamic> j) => Move(
        token: TokenRef(PlayerColor.values.byName(j['color'] as String), j['index'] as int),
        from: j['from'] as int,
        to: j['to'] as int,
      );
}

/// History entry.
class MoveRecord {
  const MoveRecord({required this.turn, required this.color, required this.dice, this.move, this.captured = const []});
  final int turn;
  final PlayerColor color;
  final int dice;
  final Move? move;
  final List<TokenRef> captured;

  Map<String, dynamic> toJson() => {
        'turn': turn,
        'color': color.name,
        'dice': dice,
        'move': move?.toJson(),
        'captured': [for (final c in captured) '${c.color.name}:${c.index}'],
      };

  factory MoveRecord.fromJson(Map<String, dynamic> j) => MoveRecord(
        turn: j['turn'] as int,
        color: PlayerColor.values.byName(j['color'] as String),
        dice: j['dice'] as int,
        move: j['move'] == null ? null : Move.fromJson(Map<String, dynamic>.from(j['move'] as Map)),
        captured: [
          for (final s in (j['captured'] as List? ?? const []).cast<String>())
            TokenRef(PlayerColor.values.byName(s.split(':')[0]), int.parse(s.split(':')[1])),
        ],
      );
}

/// Immutable snapshot of a match.
class GameState {
  const GameState({
    required this.rules,
    required this.players,
    required this.currentPlayerIndex,
    required this.phase,
    this.diceValue,
    this.consecutiveSixes = 0,
    this.legalMoves = const [],
    this.history = const [],
    this.finishOrder = const [],
    this.turnNumber = 1,
    this.version = 0,
  });

  final LudoRules rules;
  final List<PlayerState> players;
  final int currentPlayerIndex;
  final GamePhase phase;
  final int? diceValue;
  final int consecutiveSixes;
  final List<Move> legalMoves;
  final List<MoveRecord> history;

  /// Players in the order they got every token home. The match goes on until
  /// only one player is left, who is then added as the last.
  final List<PlayerColor> finishOrder;

  /// First player home; set while the others still play for the next places.
  PlayerColor? get winner => finishOrder.firstOrNull;
  final int turnNumber;

  /// Monotonic version; bumped by every committed engine transition.
  final int version;

  PlayerState get currentPlayer => players[currentPlayerIndex];

  PlayerState playerOf(PlayerColor color) => players.firstWhere((p) => p.color == color);

  bool get isFinished => phase == GamePhase.gameFinished;

  GameState copyWith({
    List<PlayerState>? players,
    int? currentPlayerIndex,
    GamePhase? phase,
    int? Function()? diceValue,
    int? consecutiveSixes,
    List<Move>? legalMoves,
    List<MoveRecord>? history,
    List<PlayerColor>? finishOrder,
    int? turnNumber,
    int? version,
  }) =>
      GameState(
        rules: rules,
        players: List.unmodifiable(players ?? this.players),
        currentPlayerIndex: currentPlayerIndex ?? this.currentPlayerIndex,
        phase: phase ?? this.phase,
        diceValue: diceValue != null ? diceValue() : this.diceValue,
        consecutiveSixes: consecutiveSixes ?? this.consecutiveSixes,
        legalMoves: List.unmodifiable(legalMoves ?? this.legalMoves),
        history: List.unmodifiable(history ?? this.history),
        finishOrder: List.unmodifiable(finishOrder ?? this.finishOrder),
        turnNumber: turnNumber ?? this.turnNumber,
        version: version ?? this.version,
      );

  Map<String, dynamic> toJson() => {
        'rules': rules.toJson(),
        'players': [for (final p in players) p.toJson()],
        'currentPlayerIndex': currentPlayerIndex,
        'phase': phase.name,
        'diceValue': diceValue,
        'consecutiveSixes': consecutiveSixes,
        'legalMoves': [for (final m in legalMoves) m.toJson()],
        'history': [for (final h in history) h.toJson()],
        'finishOrder': [for (final c in finishOrder) c.name],
        'turnNumber': turnNumber,
        'version': version,
      };

  factory GameState.fromJson(Map<String, dynamic> j) => GameState(
        rules: LudoRules.fromJson(Map<String, dynamic>.from(j['rules'] as Map)),
        players: List.unmodifiable([
          for (final p in j['players'] as List) PlayerState.fromJson(Map<String, dynamic>.from(p as Map)),
        ]),
        currentPlayerIndex: j['currentPlayerIndex'] as int,
        phase: GamePhase.values.byName(j['phase'] as String),
        diceValue: j['diceValue'] as int?,
        consecutiveSixes: j['consecutiveSixes'] as int? ?? 0,
        legalMoves: List.unmodifiable([
          for (final m in j['legalMoves'] as List? ?? const []) Move.fromJson(Map<String, dynamic>.from(m as Map)),
        ]),
        history: List.unmodifiable([
          for (final h in j['history'] as List? ?? const [])
            MoveRecord.fromJson(Map<String, dynamic>.from(h as Map)),
        ]),
        finishOrder: List.unmodifiable([
          for (final c in j['finishOrder'] as List? ?? const []) PlayerColor.values.byName(c as String),
        ]),
        turnNumber: j['turnNumber'] as int? ?? 1,
        version: j['version'] as int? ?? 0,
      );
}
