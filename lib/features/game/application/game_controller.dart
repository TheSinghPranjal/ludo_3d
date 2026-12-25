import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../core/audio/audio_service.dart';
import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';
import '../domain/rules/dice_roller.dart';
import '../domain/rules/rules_engine.dart';
import '../domain/rules/turn_state_machine.dart';
import '../rendering/animation/tween_runner.dart';
import '../rendering/ludo_board_renderer.dart';
import 'ai/ai_player.dart';
import 'match_config.dart';
import 'match_link.dart';

/// Short message shown over the board.
class GameBanner {
  const GameBanner(this.text, {this.color});
  final String text;
  final PlayerColor? color;
}

enum _Driver { human, ai, remote }

/// Orchestrates one match: asks the rules engine for every decision,
/// commits the resulting state immediately, then asks the renderer to
/// visualise it. Input is locked while anything animates.
///
/// With a [MatchLink] (Wi-Fi play) only the authority rolls dice and decides
/// moves; other devices send requests and replay the authority's results.
class GameController extends ChangeNotifier {
  GameController({
    required this.config,
    required this.engine,
    required this.renderer,
    required this.audio,
    DiceRoller? dice,
    AiPlayer? ai,
    this.animation = const AnimationConfig(),
    this.autoMoveSingleOption = true,
    this.passPlayPrivacy = true,
    GameState? resumeFrom,
    this.onStateCommitted,
    this.link,
    this.turnSeconds = 30,
    this.clockTick = const Duration(seconds: 1),
  })  : dice = dice ?? FairDiceRoller(),
        ai = ai ?? AiPlayer(engine),
        _state = resumeFrom ?? engine.newGame(config.seats, config.rules) {
    _linkSub = link?.events.listen(_onRemote);
  }

  final MatchConfig config;
  final RulesEngine engine;
  final LudoBoardRenderer renderer;
  final AudioService audio;
  final DiceRoller dice;
  final AiPlayer ai;
  final AnimationConfig animation;
  final bool autoMoveSingleOption;
  final bool passPlayPrivacy;

  /// Called after every committed engine transition (used for save/resume).
  final void Function(GameState state)? onStateCommitted;

  /// Wi-Fi match connection; null for a match played on this device only.
  final MatchLink? link;
  StreamSubscription<RemoteEvent>? _linkSub;

  /// Time a human has for one roll and the move that follows. When it runs
  /// out the game rolls and moves for them.
  final int turnSeconds;

  /// Length of one clock second (shortened by tests).
  final Duration clockTick;
  Timer? _clock;
  int? _clockVersion;
  int? _secondsLeft;
  bool _timedOut = false;

  /// Seconds left for the current human player; null when no clock runs.
  int? get secondsLeft => _secondsLeft;

  /// Freezes the turn clock while a local match is paused.
  bool clockPaused = false;
  final List<RemoteEvent> _queue = [];

  /// True while waiting for input or a remote event (nothing animating).
  bool _idle = false;
  bool _awaitingSync = false;
  bool _finishFired = false;

  bool get _authority => link == null || link!.isAuthority;

  GameState _state;
  GameState get state => _state;

  final TurnStateMachine machine = TurnStateMachine();
  GamePhase get phase => machine.phase;

  bool _inputLocked = true;
  bool get inputLocked => _inputLocked;

  bool _disposed = false;
  bool _started = false;

  int? _lastDice;
  int? get lastDice => _lastDice;

  GameBanner? _banner;
  GameBanner? get banner => _banner;
  Timer? _bannerTimer;

  /// Pass & Play privacy: waiting for the next human to take the device.
  PlayerColor? _awaitingHandover;
  PlayerColor? get awaitingHandover => _awaitingHandover;
  PlayerColor? _lastHumanColor;

  final StreamController<PlayerColor> _finished = StreamController.broadcast();
  Stream<PlayerColor> get onFinished => _finished.stream;

  final StreamController<PlayerColor> _placed = StreamController.broadcast();

  /// A player got every token home while others still play on.
  Stream<PlayerColor> get onPlaced => _placed.stream;

  static String placeLabel(int place) => const ['1st', '2nd', '3rd', '4th'][place - 1];

  PlayerState get current => _state.currentPlayer;
  bool get isLocalHumanTurn => !_state.isFinished && _driverFor(current.seat) == _Driver.human;

  /// The player on this device (first human seat when playing locally).
  PlayerColor? get localColor {
    final l = link;
    for (final p in _state.players) {
      if (l != null ? p.seat.playerId == l.localPlayerId : p.seat.isHuman) return p.color;
    }
    return null;
  }

  _Driver _driverFor(PlayerSeat seat) {
    final l = link;
    if (l == null) return seat.isAi ? _Driver.ai : _Driver.human;
    if (seat.isAi) return l.isAuthority ? _Driver.ai : _Driver.remote;
    if (seat.playerId == l.localPlayerId) return _Driver.human;
    // A dropped player's seat is played by a bot on the host.
    if (l.isAuthority && !l.isSeatActive(seat.color)) return _Driver.ai;
    return _Driver.remote;
  }

  /// Player seat that waits for another device right now.
  bool get waitingForRemote => !_state.isFinished && _driverFor(current.seat) == _Driver.remote;

  /// Whether the roll control should be enabled.
  bool get canRoll =>
      !_inputLocked && isLocalHumanTurn && phase == GamePhase.waitingForRoll && _awaitingHandover == null;

  bool get canSelect => !_inputLocked && isLocalHumanTurn && phase == GamePhase.selectingToken;

  // ---------------------------------------------------------------------------

  Future<void> start() async {
    if (_started) return;
    _started = true;
    renderer.syncState(_state);
    if (_state.isFinished) {
      machine.reset(GamePhase.gameFinished);
      _finished.add(_state.winner!);
      return;
    }
    machine.reset(GamePhase.waitingForPlayers);
    machine.transition(GamePhase.waitingForRoll);
    if (_state.phase == GamePhase.selectingToken) {
      // Resumed in the middle of a selection.
      machine
        ..transition(GamePhase.rollingDice)
        ..transition(GamePhase.displayingDiceResult)
        ..transition(GamePhase.selectingToken);
      _lastDice = _state.diceValue;
      await renderer.moveDiceTo(current.color);
      await _offerSelection();
      return;
    }
    await _beginTurn(announce: false);
  }

  void _commit(GameState s) {
    _state = s;
    link?.stateCommitted(s);
    onStateCommitted?.call(s);
  }

  // ---------------------------------------------------------------------------
  // Remote events (Wi-Fi). Processed one at a time, only while idle, so they
  // never interrupt an animation.

  void _onRemote(RemoteEvent e) {
    _queue.add(e);
    _pump();
  }

  void _settle() {
    _idle = true;
    _pump();
  }

  void _pump() {
    if (!_idle || _disposed || _queue.isEmpty) return;
    _idle = false;
    unawaited(_handleRemote(_queue.removeAt(0)));
  }

  Future<void> _handleRemote(RemoteEvent e) async {
    switch (e) {
      case RemoteSync():
        return _resync(e.state);
      case SeatsChanged():
        return _reevaluate();
      case RemoteRoll():
        if (_awaitingSync) return _settle();
        if (e.versionBefore != _state.version ||
            _state.phase != GamePhase.waitingForRoll ||
            phase != GamePhase.waitingForRoll) {
          return _desync();
        }
        return _presentRoll(e.value);
      case RemoteMove():
        if (_awaitingSync) return _settle();
        if (e.versionBefore != _state.version ||
            phase != GamePhase.selectingToken ||
            !_state.legalMoves.any((m) => m.token == e.token)) {
          return _desync();
        }
        return _move(e.token, publish: false);
      case RemoteRequest():
        if (!_authority || _state.isFinished) return _settle();
        final reason = validateAction(
          state: _state,
          sender: e.sender,
          isRoll: e.isRoll,
          expectedVersion: e.expectedVersion,
          tokenIndex: e.tokenIndex,
        );
        final drivenRemotely = _driverFor(current.seat) == _Driver.remote;
        if (reason != null || !drivenRemotely) {
          link!.reject(e.actionId, e.sender, reason ?? RejectReason.notYourTurn, _state);
          return _settle();
        }
        if (e.isRoll) return _roll();
        return _move(TokenRef(e.sender, e.tokenIndex!));
    }
  }

  void _desync() {
    _awaitingSync = true;
    link?.requestSync();
    _settle();
  }

  Future<void> _resync(GameState s) async {
    _awaitingSync = false;
    _commit(s);
    _lastDice = s.diceValue;
    renderer.setSelectableTokens(const {});
    renderer.syncState(s);
    _notify();
    if (s.isFinished) {
      machine.reset(GamePhase.gameFinished);
      return _finish();
    }
    if (s.phase == GamePhase.selectingToken) {
      machine.reset(GamePhase.selectingToken);
      await renderer.moveDiceTo(current.color);
      if (_disposed) return;
      return _offerSelection();
    }
    machine.reset(GamePhase.waitingForRoll);
    return _beginTurn(announce: false);
  }

  Future<void> _reevaluate() async {
    if (_state.isFinished) return _settle();
    if (phase == GamePhase.waitingForRoll) return _beginTurn(announce: false);
    if (phase == GamePhase.selectingToken) return _offerSelection();
    return _settle();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _showBanner(String text, {PlayerColor? color, Duration duration = const Duration(milliseconds: 1500)}) {
    _banner = GameBanner(text, color: color);
    _bannerTimer?.cancel();
    _bannerTimer = Timer(duration, () {
      _banner = null;
      _notify();
    });
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Turn clock

  /// Starts a fresh countdown, unless one already runs for this very roll.
  void _startClock() {
    if (_clockVersion == _state.version && _secondsLeft != null) return;
    _stopClock();
    _clockVersion = _state.version;
    _secondsLeft = turnSeconds;
    _clock = Timer.periodic(clockTick, (_) => _tickClock());
  }

  void _stopClock() {
    _clock?.cancel();
    _clock = null;
    _clockVersion = null;
    _secondsLeft = null;
    _timedOut = false;
  }

  void _tickClock() {
    if (clockPaused || _disposed) return;
    _secondsLeft = _secondsLeft! - 1;
    if (_secondsLeft! > 0) return _notify();
    _clock?.cancel();
    _timedOut = true;
    _showBanner('Time up! Auto-playing for ${current.seat.name}', color: current.color);
    // Only the authority acts, for every seat; other devices replay it. If
    // something is animating, [_offerSelection] picks the timeout up.
    if (!_authority || !_idle) return;
    _idle = false;
    _inputLocked = true;
    renderer.setSelectableTokens(const {});
    _notify();
    unawaited(phase == GamePhase.waitingForRoll ? _roll() : _move(engine.timeoutMove(_state).token));
  }

  Future<void> _wait(Duration d) => Future<void>.delayed(d);

  Future<void> _beginTurn({bool announce = true}) async {
    if (_disposed) return;
    if (_state.isFinished) return _finish();
    final player = current;
    _inputLocked = true;
    renderer.setSelectableTokens(const {});
    _notify();
    await renderer.moveDiceTo(player.color);
    if (_disposed) return;
    if (announce) audio.play(Sfx.turn);

    switch (_driverFor(player.seat)) {
      case _Driver.ai:
        _stopClock();
        await _wait(animation.aiThink);
        if (_disposed) return;
        return _roll();
      case _Driver.remote:
        _startClock();
        _notify();
        return _settle();
      case _Driver.human:
        break;
    }

    final needsHandover = config.mode == MatchMode.passAndPlay &&
        passPlayPrivacy &&
        config.humanCount > 1 &&
        _lastHumanColor != null &&
        _lastHumanColor != player.color;
    _lastHumanColor = player.color;
    if (needsHandover) {
      _awaitingHandover = player.color;
      _stopClock(); // starts once the next player has the device
    } else if (_awaitingHandover == null) {
      _startClock();
    }
    _inputLocked = false;
    _notify();
    _settle();
  }

  /// Pass & Play: the next player confirmed they hold the device.
  void confirmHandover() {
    if (_awaitingHandover == null) return;
    _awaitingHandover = null;
    _startClock();
    _notify();
  }

  /// Human taps the dice / roll button.
  Future<void> requestRoll() async {
    if (!canRoll) return;
    if (!_authority) {
      // The host rolls; its result arrives as a RemoteRoll.
      _inputLocked = true;
      _notify();
      link!.requestRoll(_state.version);
      return;
    }
    _idle = false;
    await _roll();
  }

  /// Authority only: roll the die, tell the other devices, then show it.
  Future<void> _roll() async {
    if (_disposed || phase != GamePhase.waitingForRoll || _state.phase != GamePhase.waitingForRoll) return _settle();
    final value = dice.roll(); // same fair roller for every seat
    link?.publishRoll(_state.version, current.color, value);
    return _presentRoll(value);
  }

  Future<void> _presentRoll(int value) async {
    _inputLocked = true;
    machine.transition(GamePhase.rollingDice);
    _notify();

    final player = current;
    audio.play(Sfx.diceRoll);
    audio.haptic();
    await renderer.rollDice(value, player.color);
    if (_disposed) return;
    audio.play(Sfx.diceLand);
    machine.transition(GamePhase.displayingDiceResult);
    _lastDice = value;

    final result = engine.applyRoll(_state, value);
    _commit(result.state);
    _notify();

    if (value == 6 && !result.forfeitedThreeSixes) {
      audio.play(Sfx.six);
      audio.haptic(heavy: true);
      _showBanner('Six!', color: player.color);
      await renderer.celebrateSix(player.color);
    }

    if (result.forfeitedThreeSixes) {
      _showBanner('Three sixes! ${player.seat.name} loses the turn', color: player.color);
      await _wait(animation.scaled(900));
      machine
        ..transition(GamePhase.switchingTurn)
        ..transition(GamePhase.waitingForRoll);
      return _beginTurn();
    }

    if (result.legalMoves.isEmpty) {
      _showBanner(result.extraRollWithoutMove ? 'No moves — roll again' : 'No moves', color: player.color);
      await _wait(animation.scaled(750));
      if (result.extraRollWithoutMove) {
        machine.transition(GamePhase.waitingForRoll);
      } else {
        machine
          ..transition(GamePhase.switchingTurn)
          ..transition(GamePhase.waitingForRoll);
      }
      return _beginTurn(announce: !result.extraRollWithoutMove);
    }

    machine.transition(GamePhase.selectingToken);
    await _offerSelection();
  }

  Future<void> _offerSelection() async {
    final moves = _state.legalMoves;
    final driver = _driverFor(current.seat);
    if (driver == _Driver.ai) {
      _stopClock();
    } else if (_timedOut && _authority) {
      await _wait(animation.scaled(420));
      if (_disposed) return;
      return _move(engine.timeoutMove(_state).token);
    } else if (_secondsLeft == null) {
      _startClock(); // resumed or resynced in the middle of a turn
    }
    switch (driver) {
      case _Driver.ai:
        await _wait(animation.scaled(260));
        if (_disposed) return;
        final m = ai.chooseMove(_state, current.seat.difficulty);
        return _move(m.token);
      case _Driver.remote:
        _notify();
        return _settle();
      case _Driver.human:
        break;
    }
    final distinctTargets = moves.map((m) => '${m.from}->${m.to}').toSet();
    if (autoMoveSingleOption && (moves.length == 1 || distinctTargets.length == 1)) {
      await _wait(animation.scaled(250));
      if (_disposed) return;
      return _choose(moves.first.token);
    }
    renderer.setSelectableTokens({for (final m in moves) m.token});
    _inputLocked = false;
    _notify();
    _settle();
  }

  /// The local player chose [token]: move it, or ask the host to.
  Future<void> _choose(TokenRef token) async {
    if (_authority) {
      _idle = false;
      return _move(token);
    }
    _inputLocked = true;
    renderer.setSelectableTokens(const {});
    _notify();
    link!.requestMove(_state.version, token.index);
    _settle();
  }

  /// Human picked a token (from a board tap).
  Future<void> selectToken(TokenRef token) async {
    if (!canSelect) return;
    if (!_state.legalMoves.any((m) => m.token == token)) return;
    audio.play(Sfx.click);
    audio.haptic();
    await _choose(token);
  }

  /// Board tap → dice or token.
  void onBoardTap(Offset position) {
    if (canRoll && renderer.hitDice(position)) {
      requestRoll();
      return;
    }
    if (canSelect) {
      final t = renderer.pickToken(position);
      if (t != null) selectToken(t);
    }
  }

  Future<void> _move(TokenRef token, {bool publish = true}) async {
    if (_disposed || phase != GamePhase.selectingToken) return _settle();
    if (publish && _authority) link?.publishMove(_state.version, token);
    _inputLocked = true;
    machine.transition(GamePhase.movingToken);
    renderer.setSelectableTokens(const {});
    _notify();

    // Commit the authoritative result first; the animation only visualises it.
    final result = engine.applyMove(_state, token);
    _commit(result.state);

    await renderer.animateMove(result, onFx: (fx) {
      switch (fx) {
        case MoveFx.hop:
          audio.play(Sfx.pawnJump);
        case MoveFx.land:
          audio.play(Sfx.pawnLand);
        case MoveFx.capture:
          audio.play(Sfx.capture);
          audio.haptic(heavy: true);
        case MoveFx.home:
          audio.play(Sfx.home);
          audio.haptic(heavy: true);
      }
    });
    if (_disposed) return;

    if (result.captured.isNotEmpty) {
      machine.transition(GamePhase.resolvingCapture);
      _showBanner('${result.move.token.color.label} captured!', color: result.move.token.color);
    }
    machine.transition(GamePhase.checkingHome);
    if (result.finishedToken && result.place == null) {
      final name = result.state.playerOf(result.move.token.color).seat.name;
      _showBanner(
        result.extraTurn ? 'Token home! $name rolls again' : 'Token home!',
        color: result.move.token.color,
      );
    }

    if (result.state.isFinished) {
      machine.transition(GamePhase.gameFinished);
      _notify();
      return _finish();
    }
    if (result.place != null) {
      final color = result.move.token.color;
      final seat = result.state.playerOf(color).seat;
      _placed.add(color);
      audio.play(Sfx.victory);
      _showBanner(
        result.place == 1 ? '${seat.name} wins! Playing on for 2nd' : '${seat.name} finishes ${placeLabel(result.place!)}!',
        color: color,
        duration: const Duration(milliseconds: 3000),
      );
      await renderer.celebratePlace(color);
      if (_disposed) return;
    }
    if (result.extraTurn) {
      machine.transition(GamePhase.waitingForRoll);
      if (result.captured.isEmpty && !result.finishedToken) {
        _showBanner('Bonus roll!', color: result.move.token.color);
      }
      await _wait(animation.turnPause);
      return _beginTurn(announce: false);
    }
    machine
      ..transition(GamePhase.switchingTurn)
      ..transition(GamePhase.waitingForRoll);
    await _wait(animation.turnPause);
    return _beginTurn();
  }

  Future<void> _finish() async {
    _stopClock();
    _inputLocked = true;
    if (machine.phase != GamePhase.gameFinished) machine.reset(GamePhase.gameFinished);
    if (_finishFired) return;
    _finishFired = true;
    final winner = _state.winner!;
    final localWin = link != null ? winner == localColor : _state.playerOf(winner).seat.isHuman;
    audio.play(localWin || config.mode == MatchMode.passAndPlay ? Sfx.victory : Sfx.defeat);
    _notify();
    await renderer.playVictory(winner);
    if (_disposed) return;
    _finished.add(winner);
  }

  @override
  void dispose() {
    _disposed = true;
    _linkSub?.cancel();
    _bannerTimer?.cancel();
    _clock?.cancel();
    _finished.close();
    _placed.close();
    super.dispose();
  }
}
