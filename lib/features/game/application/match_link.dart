import 'package:flutter/foundation.dart';

import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';

/// Why the authority refused an action.
enum RejectReason { unknownPlayer, notYourTurn, staleVersion, wrongPhase, illegalMove, matchFinished }

/// Checks a player's request against the authoritative [state]. Returns null
/// when the action may be executed. Pure function: used by the Wi-Fi host and
/// unit tests.
RejectReason? validateAction({
  required GameState state,
  required PlayerColor? sender,
  required bool isRoll,
  required int expectedVersion,
  int? tokenIndex,
}) {
  if (sender == null) return RejectReason.unknownPlayer;
  if (state.isFinished) return RejectReason.matchFinished;
  if (state.currentPlayer.color != sender) return RejectReason.notYourTurn;
  if (expectedVersion != state.version) return RejectReason.staleVersion;
  if (isRoll) {
    if (state.phase != GamePhase.waitingForRoll) return RejectReason.wrongPhase;
    return null;
  }
  if (state.phase != GamePhase.selectingToken) return RejectReason.wrongPhase;
  if (tokenIndex == null || !state.legalMoves.any((m) => m.token == TokenRef(sender, tokenIndex))) {
    return RejectReason.illegalMove;
  }
  return null;
}

/// Something that arrived from another device for the game controller.
sealed class RemoteEvent {
  const RemoteEvent();
}

/// Authority rolled [value] for the current player at [versionBefore].
class RemoteRoll extends RemoteEvent {
  const RemoteRoll(this.versionBefore, this.value);
  final int versionBefore;
  final int value;
}

/// Authority moved [token] at [versionBefore].
class RemoteMove extends RemoteEvent {
  const RemoteMove(this.versionBefore, this.token);
  final int versionBefore;
  final TokenRef token;
}

/// Full authoritative snapshot (join, reconnect, rejected action, desync).
class RemoteSync extends RemoteEvent {
  const RemoteSync(this.state);
  final GameState state;
}

/// Host only: a remote player asks to roll / move.
class RemoteRequest extends RemoteEvent {
  const RemoteRequest({
    required this.actionId,
    required this.sender,
    required this.isRoll,
    required this.expectedVersion,
    this.tokenIndex,
  });
  final String actionId;
  final PlayerColor sender;
  final bool isRoll;
  final int expectedVersion;
  final int? tokenIndex;
}

/// Host only: a seat connected or dropped; re-evaluate who drives the turn.
class SeatsChanged extends RemoteEvent {
  const SeatsChanged();
}

/// Connection between a match on this device and the other devices.
///
/// The authority (Wi-Fi host) rolls every die and validates every move; it
/// publishes each result before animating it. Other devices only send
/// requests and replay the authority's results with the same rules engine.
abstract class MatchLink {
  bool get isAuthority;

  /// Account id of the player on this device (matches [PlayerSeat.playerId]).
  String get localPlayerId;

  /// Remote events in arrival order. Single subscription, buffered.
  Stream<RemoteEvent> get events;

  /// Authority: whether a remote human seat is connected. A disconnected
  /// seat is played by a bot until its owner reconnects.
  bool isSeatActive(PlayerColor color);

  /// Called after every committed engine transition on this device.
  void stateCommitted(GameState state);

  void publishRoll(int versionBefore, PlayerColor color, int value);
  void publishMove(int versionBefore, TokenRef token);
  void reject(String actionId, PlayerColor sender, RejectReason reason, GameState state);

  void requestRoll(int expectedVersion);
  void requestMove(int expectedVersion, int tokenIndex);
  void requestSync();

  void sendEmote(String text);

  /// Emotes from other players: (colour, text).
  Stream<(PlayerColor, String)> get emotes;

  /// Human-readable connection problem, or null when all is well.
  ValueListenable<String?> get problem;

  /// Fires once when the match was ended by the host or the host vanished.
  Stream<String> get ended;

  /// Leaving the match screen.
  void leaveMatch();
}
