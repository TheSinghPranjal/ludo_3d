import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/core/audio/audio_service.dart';
import 'package:ludo_3d/features/game/application/ai/ai_player.dart';
import 'package:ludo_3d/features/game/application/game_controller.dart';
import 'package:ludo_3d/features/game/application/match_config.dart';
import 'package:ludo_3d/features/game/application/match_link.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/dice_roller.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/domain/rules/rules_engine.dart';
import 'package:ludo_3d/features/multiplayer/lan/lan_client.dart';
import 'package:ludo_3d/features/multiplayer/lan/lan_host.dart';
import 'package:ludo_3d/features/multiplayer/lan/lan_protocol.dart';

import '../integration/game_controller_test.dart' show FakeRenderer, fast;
import '../unit/test_helpers.dart';

/// Real WebSockets on 127.0.0.1: one host phone, guest phones as clients.
Future<LanHost> openHost() => LanHost.open(
      hostName: 'Host',
      characterId: 'panda',
      rules: LudoRules.classic,
      announce: false,
      bindAddress: InternetAddress.loopbackIPv4,
      basePort: 47000 + Random().nextInt(2000),
    );

Future<LanClient> join(LanHost host, String name) async {
  final c = LanClient(name: name, characterId: 'fox');
  await c.connect(HostAddress('127.0.0.1', host.port));
  return c;
}

Future<void> until(bool Function() done, {Duration timeout = const Duration(seconds: 60)}) async {
  final end = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(end)) throw TimeoutException('condition not met');
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

GameController controllerFor(MatchConfig config, GameState state, MatchLink link,
        {DiceRoller? dice, int turnSeconds = 30, Duration clockTick = const Duration(seconds: 1)}) =>
    GameController(
      config: config,
      engine: RulesEngine(geometry),
      renderer: FakeRenderer(),
      audio: AudioService(enabled: false),
      dice: dice,
      ai: AiPlayer(RulesEngine(geometry), random: Random(3)),
      animation: fast,
      autoMoveSingleOption: true,
      resumeFrom: state,
      link: link,
      turnSeconds: turnSeconds,
      clockTick: clockTick,
    );

/// Plays like an impatient human on every device: roll and pick the first
/// legal piece whenever input is enabled.
Timer autoplay(List<GameController> cs) => Timer.periodic(const Duration(milliseconds: 1), (_) {
      for (final c in cs) {
        if (c.canRoll) c.requestRoll();
        if (c.canSelect) c.selectToken(c.state.legalMoves.last.token);
      }
    });

void main() {
  test('lobby: join, ready gating, room full, late join refused', () async {
    final host = await openHost();
    addTearDown(host.close);
    expect(host.lobby.canStart, isFalse, reason: 'host alone');

    final a = await join(host, 'Asha');
    final b = await join(host, 'Ben');
    await until(() => a.lobby?.members.length == 3 && b.lobby?.members.length == 3);
    expect(host.lobby.members.map((m) => m.name), ['Host', 'Asha', 'Ben']);
    expect(host.lobby.canStart, isFalse, reason: 'guests not ready');

    a.setReady(true);
    b.setReady(true);
    await until(() => host.lobby.canStart);

    final c = await join(host, 'Chen');
    await until(() => host.lobby.members.length == 4);
    expect(host.lobby.canStart, isFalse, reason: 'Chen not ready');
    await expectLater(join(host, 'Dev'), throwsA(isA<LanJoinError>()));

    c.setReady(true);
    await until(() => host.lobby.canStart);
    host.startMatch(RulesEngine(geometry));
    expect(host.isOpen, isFalse);

    // Someone leaving the lobby frees the seat (after the match ends).
    await c.leave();
    host.endMatch();
    await until(() => host.lobby.members.length == 3);

    for (final x in [a, b]) {
      x.dispose();
    }
  });

  test('host plays for a Wi-Fi guest who runs out of time', () async {
    final host = await openHost();
    addTearDown(host.close);
    final guest = await join(host, 'Asha');
    final started = guest.starts.first;
    guest.setReady(true);
    await until(() => host.lobby.canStart);
    final hostLink = host.startMatch(RulesEngine(geometry));
    final start = await started;
    const tick = Duration(milliseconds: 20);
    final hostC = controllerFor(hostLink.config, hostLink.state, hostLink,
        dice: ScriptedDiceRoller([2, 6, 3]), turnSeconds: 5, clockTick: tick);
    final guestC = controllerFor(start.config, start.state, start.link, turnSeconds: 5, clockTick: tick);
    unawaited(hostC.start());
    unawaited(guestC.start());
    // Nobody touches anything: host rolls 2, guest is given a 6 and a release.
    final color = guestC.localColor!;
    bool released(GameController c) => c.state.playerOf(color).tokens.any((t) => t >= 0);
    await until(() => released(hostC) && released(guestC), timeout: const Duration(seconds: 10));
    await until(() => hostC.state.version == guestC.state.version, timeout: const Duration(seconds: 10));
    hostC.dispose();
    guestC.dispose();
    guest.dispose();
  });

  test('full match over Wi-Fi: every device ends with the identical game', () async {
    final host = await openHost();
    addTearDown(host.close);
    host.setFillWithBots(true);
    final guests = [await join(host, 'Asha'), await join(host, 'Ben')];
    final starts = <LanMatchStart>[];
    for (final g in guests) {
      g.starts.listen(starts.add);
      g.setReady(true);
    }
    await until(() => host.lobby.canStart);

    final hostLink = host.startMatch(RulesEngine(geometry));
    await until(() => starts.length == 2);
    expect(hostLink.config.seats.map((s) => s.controller),
        [SeatController.human, SeatController.human, SeatController.human, SeatController.ai]);

    final hostC = controllerFor(hostLink.config, hostLink.state, hostLink, dice: FairDiceRoller(Random(21)));
    final guestCs = [for (final s in starts) controllerFor(s.config, s.state, s.link)];
    final all = [hostC, ...guestCs];
    // Each device controls only its own seat.
    expect({for (final c in all) c.localColor}.length, 3);

    final finished = <GameController>{};
    for (final c in all) {
      c.onFinished.listen((_) => finished.add(c));
    }
    final driver = autoplay(all);
    addTearDown(driver.cancel);
    for (final c in all) {
      unawaited(c.start());
    }
    await until(() => finished.length == 3, timeout: const Duration(seconds: 90));

    final ref = hostC.state;
    expect(ref.isFinished, isTrue);
    for (final c in guestCs) {
      expect(c.state.version, ref.version);
      expect(c.state.finishOrder, ref.finishOrder);
      expect(c.state.finishOrder.length, 4);
      expect([for (final p in c.state.players) p.tokens], [for (final p in ref.players) p.tokens]);
      expect([for (final h in c.state.history) '${h.color.name}${h.dice}${h.move?.token}'],
          [for (final h in ref.history) '${h.color.name}${h.dice}${h.move?.token}']);
    }
    // Guests never rolled their own dice: every value shown came from the host.
    for (final c in guestCs) {
      expect((c.renderer as FakeRenderer).diceShown, [for (final h in ref.history) h.dice]);
    }
    for (final c in all) {
      c.dispose();
    }
    for (final g in guests) {
      g.dispose();
    }
  });

  test('guest drops mid-match: bot covers, guest reconnects and resyncs', () async {
    final host = await openHost();
    addTearDown(host.close);
    final guest = await join(host, 'Asha');
    final starts = <LanMatchStart>[];
    guest.starts.listen(starts.add);
    guest.setReady(true);
    await until(() => host.lobby.canStart);
    final hostLink = host.startMatch(RulesEngine(geometry));
    await until(() => starts.length == 1);

    final hostC = controllerFor(hostLink.config, hostLink.state, hostLink, dice: FairDiceRoller(Random(5)));
    final guestC = controllerFor(starts.single.config, starts.single.state, starts.single.link);
    final finished = <GameController>{};
    for (final c in [hostC, guestC]) {
      c.onFinished.listen((_) => finished.add(c));
    }
    // Only the host plays for now; the guest is "away".
    final hostDriver = autoplay([hostC]);
    addTearDown(hostDriver.cancel);
    unawaited(hostC.start());
    unawaited(guestC.start());
    // The guest is idle, so the match stops at their first turn.
    await until(() => hostC.waitingForRemote);

    guest.debugDropConnection(stayAway: const Duration(seconds: 10));
    await until(() => guest.status == LanClientStatus.reconnecting);
    // While the guest is gone a bot plays their seat, so the game moves on.
    final v = hostC.state.version;
    await until(() => !hostLink.isSeatActive(guestC.localColor!), timeout: const Duration(seconds: 20));
    await until(() => hostC.state.version > v + 10, timeout: const Duration(seconds: 20));

    // Reconnect happens automatically; then the guest plays again.
    await until(() => guest.status == LanClientStatus.connected, timeout: const Duration(seconds: 20));
    await until(() => hostLink.isSeatActive(guestC.localColor!));
    final guestDriver = autoplay([guestC]);
    addTearDown(guestDriver.cancel);
    await until(() => finished.length == 2, timeout: const Duration(seconds: 90));

    expect(guestC.state.version, hostC.state.version);
    expect([for (final p in guestC.state.players) p.tokens], [for (final p in hostC.state.players) p.tokens]);
    hostC.dispose();
    guestC.dispose();
    guest.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('host rejects out-of-turn and stale requests; guest resyncs', () async {
    final host = await openHost();
    addTearDown(host.close);
    final guest = await join(host, 'Asha');
    final starts = <LanMatchStart>[];
    guest.starts.listen(starts.add);
    guest.setReady(true);
    await until(() => host.lobby.canStart);
    final hostLink = host.startMatch(RulesEngine(geometry));
    await until(() => starts.length == 1);
    final hostC = controllerFor(hostLink.config, hostLink.state, hostLink);
    final guestC = controllerFor(starts.single.config, starts.single.state, starts.single.link);
    unawaited(hostC.start());
    unawaited(guestC.start());

    // Host (red) moves first; the guest tries to roll anyway.
    await until(() => hostC.canRoll);
    expect(hostC.current.seat.playerId, host.hostPlayerId);
    starts.single.link.requestRoll(hostC.state.version);
    starts.single.link.requestRoll(hostC.state.version - 1);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(hostC.state.version, 0, reason: 'nothing executed for the guest');
    expect(guestC.state.version, 0);
    expect(hostC.canRoll, isTrue, reason: 'host input unaffected');

    hostC.dispose();
    guestC.dispose();
    guest.dispose();
  });

  test('validateAction', () {
    final s = newGame(colors: [PlayerColor.red, PlayerColor.yellow]);
    RejectReason? check(PlayerColor? who, {bool roll = true, int? v, int? idx, GameState? st}) => validateAction(
        state: st ?? s, sender: who, isRoll: roll, expectedVersion: v ?? (st ?? s).version, tokenIndex: idx);

    expect(check(null), RejectReason.unknownPlayer);
    expect(check(PlayerColor.yellow), RejectReason.notYourTurn);
    expect(check(PlayerColor.red, v: 7), RejectReason.staleVersion);
    expect(check(PlayerColor.red), isNull);
    expect(check(PlayerColor.red, roll: false, idx: 0), RejectReason.wrongPhase);

    final rolled = engine.applyRoll(s, 6).state;
    expect(check(PlayerColor.red, st: rolled), RejectReason.wrongPhase);
    expect(check(PlayerColor.red, st: rolled, roll: false, idx: 0), isNull);
    expect(check(PlayerColor.red, st: rolled, roll: false, idx: 9), RejectReason.illegalMove);
    expect(check(PlayerColor.red, st: rolled, roll: false), RejectReason.illegalMove);

    final over = rolled.copyWith(finishOrder: [PlayerColor.red], phase: GamePhase.gameFinished);
    expect(check(PlayerColor.red, st: over), RejectReason.matchFinished);
  });

  test('malformed hellos do not crash the host or take a seat', () async {
    final host = await openHost();
    addTearDown(host.close);
    final ws = await WebSocket.connect('ws://127.0.0.1:${host.port}/play');
    ws
      ..add('not json')
      ..add('[1,2]')
      ..add('{"t":"action","kind":"roll"}');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(host.lobby.members, hasLength(1));
    // Wrong field types fall back to defaults.
    ws.add('{"t":"hello","proto":${LanConfig.protocol},"name":7,"characterId":{"a":1}}');
    await until(() => host.lobby.members.length == 2, timeout: const Duration(seconds: 5));
    expect(host.lobby.members.last.name, 'Player');
    await ws.close();
  });

  test('silent connections are limited and players can still join after they go', () async {
    final host = await openHost();
    addTearDown(host.close);
    final uri = 'ws://127.0.0.1:${host.port}/play';
    final idle = [for (var i = 0; i < LanConfig.maxPending; i++) await WebSocket.connect(uri)];
    await expectLater(WebSocket.connect(uri), throwsA(isA<WebSocketException>()));
    for (final ws in idle) {
      await ws.close();
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final guest = await join(host, 'Asha');
    await until(() => host.lobby.members.length == 2, timeout: const Duration(seconds: 5));
    await guest.leave();
  });

  test('HostAddress parsing', () {
    expect(HostAddress.tryParse('192.168.1.23'), const HostAddress('192.168.1.23', 4040));
    expect(HostAddress.tryParse(' ws://10.0.0.5:4042/play '), const HostAddress('10.0.0.5', 4042));
    expect(HostAddress.tryParse('192.168.1'), isNull);
    expect(HostAddress.tryParse('300.1.1.1'), isNull);
    expect(HostAddress.tryParse('1.2.3.4:99999'), isNull);
    expect(HostAddress.tryParse(''), isNull);
  });
}
