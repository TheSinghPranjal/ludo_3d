import '../models/game_state.dart';

/// Guards presentation-phase transitions so the controller can never, e.g.,
/// start a roll while a token is still moving.
class TurnStateMachine {
  TurnStateMachine([this._phase = GamePhase.waitingForPlayers]);

  GamePhase _phase;
  GamePhase get phase => _phase;

  static const Map<GamePhase, Set<GamePhase>> allowed = {
    GamePhase.waitingForPlayers: {GamePhase.waitingForRoll, GamePhase.gameFinished},
    GamePhase.waitingForRoll: {GamePhase.rollingDice, GamePhase.gameFinished},
    GamePhase.rollingDice: {GamePhase.displayingDiceResult},
    GamePhase.displayingDiceResult: {GamePhase.selectingToken, GamePhase.switchingTurn, GamePhase.waitingForRoll},
    GamePhase.selectingToken: {GamePhase.movingToken},
    GamePhase.movingToken: {GamePhase.resolvingCapture, GamePhase.checkingHome},
    GamePhase.resolvingCapture: {GamePhase.checkingHome},
    GamePhase.checkingHome: {GamePhase.switchingTurn, GamePhase.waitingForRoll, GamePhase.gameFinished},
    GamePhase.switchingTurn: {GamePhase.waitingForRoll, GamePhase.gameFinished},
    GamePhase.gameFinished: {},
  };

  bool canTransition(GamePhase to) => allowed[_phase]!.contains(to);

  void transition(GamePhase to) {
    if (!canTransition(to)) {
      throw StateError('Invalid transition ${_phase.name} → ${to.name}');
    }
    _phase = to;
  }

  /// Re-synchronises with a committed engine state (e.g. after resume).
  void reset(GamePhase to) => _phase = to;
}
