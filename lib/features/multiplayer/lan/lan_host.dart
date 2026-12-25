import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../characters/domain/character_catalog.dart';
import '../../game/application/match_config.dart';
import '../../game/application/match_link.dart';
import '../../game/domain/models/game_state.dart';
import '../../game/domain/models/player_color.dart';
import '../../game/domain/rules/ludo_rules.dart';
import '../../game/domain/rules/rules_engine.dart';
import 'lan_discovery.dart';
import 'lan_protocol.dart';

String _newId(Random r) => List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();

class _Member {
  _Member({
    required this.playerId,
    required this.token,
    required this.name,
    required this.characterId,
    this.isHost = false,
  });

  final String playerId;
  final String token;
  String name;
  String characterId;
  final bool isHost;
  bool ready = false;
  WebSocket? socket;
  bool get connected => isHost || socket != null;

  /// False once a bot has taken over a dropped player's seat.
  bool seatActive = true;
  Timer? takeover;

  LobbyMember toLobby() => LobbyMember(
        playerId: playerId,
        name: name,
        characterId: characterId,
        ready: isHost || ready,
        connected: connected,
        isHost: isHost,
      );
}

/// The authoritative Wi-Fi host. Runs a WebSocket server on this phone, keeps
/// the lobby, and while a match runs relays the host's [GameController]
/// results to every client. Clients never send dice values.
class LanHost extends ChangeNotifier {
  LanHost._({
    required String hostName,
    required String characterId,
    required LudoRules rules,
    required this.themeId,
    Random? random,
  })  : _random = random ?? Random.secure(),
        _rules = rules {
    _host = _Member(
      playerId: _newId(_random),
      token: _newId(_random),
      name: hostName,
      characterId: characterId,
      isHost: true,
    );
    _members.add(_host);
  }

  /// Opens a room on the first free port from [LanConfig.basePort].
  static Future<LanHost> open({
    required String hostName,
    required String characterId,
    required LudoRules rules,
    String themeId = 'garden',
    bool announce = true,
    InternetAddress? bindAddress,
    int basePort = LanConfig.basePort,
  }) async {
    final host = LanHost._(hostName: hostName, characterId: characterId, rules: rules, themeId: themeId);
    Object? lastError;
    for (var i = 0; i < LanConfig.portAttempts; i++) {
      try {
        host._server = await HttpServer.bind(bindAddress ?? InternetAddress.anyIPv4, basePort + i);
        break;
      } on SocketException catch (e) {
        lastError = e;
      }
    }
    if (host._server == null) {
      throw StateError('Could not open a port for the room ($lastError)');
    }
    host._server!.listen(host._onRequest, onError: (_) {});
    host.addresses = await localIpv4Addresses();
    if (announce) {
      host._beacon = RoomBeacon(
        port: host.port,
        describe: () => {'room': host.roomName, 'players': host._members.length, 'open': host.isOpen},
      );
      await host._beacon!.start();
    }
    return host;
  }

  final Random _random;
  HttpServer? _server;
  RoomBeacon? _beacon;
  late final _Member _host;
  final List<_Member> _members = [];
  final Set<WebSocket> _pending = {};
  bool _closed = false;

  LudoRules _rules;
  String themeId;
  bool _fillWithBots = false;
  AiDifficulty _botDifficulty = AiDifficulty.medium;
  HostMatchLink? _match;

  List<String> addresses = const [];
  int get port => _server!.port;
  String get hostPlayerId => _host.playerId;
  String get roomName => "${_host.name}'s room";
  bool get isOpen => _match == null && _members.length < LanConfig.maxPlayers;
  bool get inMatch => _match != null;

  LobbySnapshot get lobby => LobbySnapshot(
        roomName: roomName,
        members: [for (final m in _members) m.toLobby()],
        fillWithBots: _fillWithBots,
        botDifficulty: _botDifficulty,
        rules: _rules,
        themeId: themeId,
        inMatch: _match != null,
      );

  void setFillWithBots(bool v) {
    _fillWithBots = v;
    _lobbyChanged();
  }

  void setBotDifficulty(AiDifficulty d) {
    _botDifficulty = d;
    _lobbyChanged();
  }

  void setRules(LudoRules r) {
    _rules = r;
    _lobbyChanged();
  }

  void setTheme(String id) {
    themeId = id;
    _lobbyChanged();
  }

  // ---------------------------------------------------------------------------
  // Connections

  Future<void> _onRequest(HttpRequest req) async {
    if (_closed) {
      req.response.statusCode = HttpStatus.serviceUnavailable;
      await req.response.close();
      return;
    }
    if (!WebSocketTransformer.isUpgradeRequest(req)) {
      req.response
        ..statusCode = HttpStatus.ok
        ..write('Hoppy Ludo 3D');
      await req.response.close();
      return;
    }
    if (_pending.length >= LanConfig.maxPending) {
      req.response.statusCode = HttpStatus.serviceUnavailable;
      await req.response.close();
      return;
    }
    final WebSocket ws;
    try {
      ws = await WebSocketTransformer.upgrade(req);
    } catch (_) {
      return;
    }
    if (_closed) {
      unawaited(ws.close());
      return;
    }
    ws.pingInterval = LanConfig.pingInterval;
    _pending.add(ws);
    // A connection that never says hello must not hold a slot.
    final helloTimeout = Timer(LanConfig.helloTimeout, () {
      if (_pending.contains(ws)) unawaited(ws.close());
    });
    _Member? member;
    ws.listen(
      (raw) {
        final msg = decodeMessage(raw);
        if (msg == null) return;
        if (member == null) {
          member = _onHello(ws, msg);
          if (member != null) {
            _pending.remove(ws);
            helloTimeout.cancel();
          }
        } else if (identical(member!.socket, ws)) {
          _onMessage(member!, msg);
        }
      },
      onDone: () {
        helloTimeout.cancel();
        _pending.remove(ws);
        final m = member;
        if (m != null && identical(m.socket, ws)) _onDropped(m, left: false);
      },
      onError: (_) {},
      cancelOnError: true,
    );
  }

  void _sendTo(WebSocket? ws, String type, [Map<String, dynamic> body = const {}]) {
    if (ws == null) return;
    try {
      ws.add(encodeMessage(type, body));
    } catch (_) {}
  }

  void _broadcast(String type, [Map<String, dynamic> body = const {}, _Member? except]) {
    final frame = encodeMessage(type, body);
    for (final m in _members) {
      if (m == except || m.socket == null) continue;
      try {
        m.socket!.add(frame);
      } catch (_) {}
    }
  }

  void _refuse(WebSocket ws, String message) {
    _sendTo(ws, 'error', {'message': message});
    Future<void>.delayed(const Duration(milliseconds: 200), () => ws.close());
  }

  _Member? _onHello(WebSocket ws, Map<String, dynamic> msg) {
    if (msg['t'] != 'hello') return null;
    if (msg['proto'] != LanConfig.protocol) {
      _refuse(ws, 'This room uses a different app version. Update both phones.');
      return null;
    }
    final name = _cleanName(msg['name']);
    final rawCharacter = msg['characterId'];
    final characterId = CharacterCatalog.byId(rawCharacter is String ? rawCharacter : '').id;

    // Rejoin with the secret token issued on first join.
    final id = msg['playerId'];
    final token = msg['token'];
    if (id is String && token is String) {
      for (final m in _members) {
        if (!m.isHost && m.playerId == id && m.token == token) {
          final old = m.socket;
          m.socket = ws;
          if (old != null) unawaited(old.close());
          m.takeover?.cancel();
          final wasActive = m.seatActive;
          m.seatActive = true;
          _sendTo(ws, 'welcome', {'playerId': m.playerId, 'token': m.token});
          _sendTo(ws, 'lobby', {'lobby': lobby.toJson()});
          final match = _match;
          if (match != null) {
            _sendTo(ws, 'resume', {'config': match.config.toJson(), 'state': match.state.toJson()});
            match._seatChanged(wasActive ? null : '${m.name} is back');
          }
          _lobbyChanged();
          return m;
        }
      }
    }

    if (_match != null) {
      _refuse(ws, 'That match has already started.');
      return null;
    }
    if (_members.length >= LanConfig.maxPlayers) {
      _refuse(ws, 'The room is full (4 players).');
      return null;
    }
    final m = _Member(playerId: _newId(_random), token: _newId(_random), name: name, characterId: characterId)
      ..socket = ws;
    _members.add(m);
    _sendTo(ws, 'welcome', {'playerId': m.playerId, 'token': m.token});
    _lobbyChanged();
    return m;
  }

  static String _cleanName(Object? raw) {
    final s = (raw is String ? raw : '').replaceAll(RegExp(r'[\x00-\x1F]'), '').trim();
    if (s.isEmpty) return 'Player';
    return s.length > 16 ? s.substring(0, 16) : s;
  }

  void _onMessage(_Member m, Map<String, dynamic> msg) {
    switch (msg['t']) {
      case 'ready':
        if (_match == null) {
          m.ready = msg['ready'] == true;
          _lobbyChanged();
        }
      case 'action':
        _match?._onAction(m, msg);
      case 'sync':
        final match = _match;
        if (match != null) _sendTo(m.socket, 'sync', {'state': match.state.toJson()});
      case 'emote':
        _match?._onEmote(m, msg['text']);
      case 'leave':
        _onDropped(m, left: true);
        final ws = m.socket;
        m.socket = null;
        unawaited(ws?.close());
    }
  }

  void _onDropped(_Member m, {required bool left}) {
    if (_closed) return;
    m.socket = null;
    final match = _match;
    if (match == null || !match._seatOf.containsKey(m.playerId)) {
      _members.remove(m);
      _lobbyChanged();
      return;
    }
    // Keep the seat; a bot plays it until the player comes back.
    m.takeover?.cancel();
    if (left) {
      m.seatActive = false;
      match._seatChanged('${m.name} left — a bot plays for them');
    } else {
      match._seatChanged('${m.name} lost connection…');
      m.takeover = Timer(LanConfig.botTakeoverAfter, () {
        if (m.socket == null && _match == match) {
          m.seatActive = false;
          match._seatChanged('${m.name} is away — a bot plays for them');
        }
      });
    }
    _lobbyChanged();
  }

  void _lobbyChanged() {
    if (_closed) return;
    _broadcast('lobby', {'lobby': lobby.toJson()});
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Match

  /// Builds seats from the lobby and tells every client to start.
  HostMatchLink startMatch(RulesEngine engine) {
    if (_match != null) throw StateError('A match is already running');
    final humans = _members.where((m) => m.connected).toList();
    final n = _fillWithBots ? LanConfig.maxPlayers : humans.length;
    if (n < 2) throw StateError('At least two players are needed');
    final colors = MatchConfig.colorsFor(n);
    final usedChars = humans.map((m) => m.characterId).toSet();
    final botChars = CharacterCatalog.all.map((c) => c.id).where((id) => !usedChars.contains(id)).toList();
    final seats = <PlayerSeat>[
      for (var i = 0; i < humans.length; i++)
        PlayerSeat(
          color: colors[i],
          name: humans[i].name,
          controller: SeatController.human,
          characterId: humans[i].characterId,
          playerId: humans[i].playerId,
        ),
      for (var i = humans.length; i < n; i++)
        PlayerSeat(
          color: colors[i],
          name: '${CharacterCatalog.byId(botChars[i - humans.length]).name} Bot',
          controller: SeatController.ai,
          characterId: botChars[i - humans.length],
          difficulty: _botDifficulty,
        ),
    ];
    for (final m in _members) {
      m.seatActive = true;
      m.takeover?.cancel();
    }
    final config = MatchConfig(mode: MatchMode.wifi, seats: seats, rules: _rules, themeId: themeId);
    final state = engine.newGame(seats, _rules);
    final link = HostMatchLink._(this, config, state, {
      for (final s in seats)
        if (s.playerId != null) s.playerId!: s.color,
    });
    _match = link;
    _broadcast('start', {'config': config.toJson(), 'state': state.toJson()});
    _lobbyChanged();
    return link;
  }

  /// Back to the lobby (match finished or host quit it).
  void endMatch({String reason = 'The host ended the match'}) {
    final match = _match;
    if (match == null) return;
    _match = null;
    _broadcast('ended', {'reason': reason});
    match._close();
    _members.removeWhere((m) => !m.connected);
    for (final m in _members) {
      m.ready = false;
      m.seatActive = true;
      m.takeover?.cancel();
    }
    _lobbyChanged();
  }

  Future<void> close() async {
    if (_closed) return;
    _broadcast('closed', {'reason': 'The host closed the room'});
    _closed = true;
    _match?._close();
    _match = null;
    _beacon?.stop();
    for (final m in _members) {
      m.takeover?.cancel();
      await m.socket?.close();
    }
    for (final ws in _pending.toList()) {
      await ws.close();
    }
    await _server?.close(force: true);
    dispose();
  }
}

/// Host side of a running match.
class HostMatchLink implements MatchLink {
  HostMatchLink._(this._host, this.config, this.state, this._seatOf);

  final LanHost _host;
  final MatchConfig config;
  final Map<String, PlayerColor> _seatOf;

  /// Latest committed authoritative state (sent to rejoining players).
  GameState state;

  final _events = StreamController<RemoteEvent>();
  final _emotes = StreamController<(PlayerColor, String)>.broadcast();
  final _ended = StreamController<String>.broadcast();
  final _problem = ValueNotifier<String?>(null);
  final _seen = <String>{};
  final _seenOrder = <String>[];
  Timer? _problemTimer;
  bool _open = true;

  @override
  bool get isAuthority => true;
  @override
  String get localPlayerId => _host.hostPlayerId;
  @override
  Stream<RemoteEvent> get events => _events.stream;
  @override
  Stream<(PlayerColor, String)> get emotes => _emotes.stream;
  @override
  Stream<String> get ended => _ended.stream;
  @override
  ValueListenable<String?> get problem => _problem;

  _Member? _memberFor(PlayerColor c) {
    for (final m in _host._members) {
      if (_seatOf[m.playerId] == c) return m;
    }
    return null;
  }

  @override
  bool isSeatActive(PlayerColor color) {
    final m = _memberFor(color);
    return m != null && (m.isHost || m.seatActive);
  }

  @override
  void stateCommitted(GameState s) => state = s;

  @override
  void publishRoll(int versionBefore, PlayerColor color, int value) =>
      _host._broadcast('roll', {'v': versionBefore, 'color': color.name, 'value': value});

  @override
  void publishMove(int versionBefore, TokenRef token) =>
      _host._broadcast('move', {'v': versionBefore, 'color': token.color.name, 'index': token.index});

  @override
  void reject(String actionId, PlayerColor sender, RejectReason reason, GameState state) {
    final m = _memberFor(sender);
    _host._sendTo(m?.socket, 'reject', {'actionId': actionId, 'reason': reason.name, 'state': state.toJson()});
  }

  void _onAction(_Member m, Map<String, dynamic> msg) {
    if (!_open) return;
    final actionId = msg['actionId'];
    final v = msg['v'];
    final kind = msg['kind'];
    if (actionId is! String || actionId.length > 64 || v is! int || (kind != 'roll' && kind != 'move')) return;
    if (!_seen.add(actionId)) return; // duplicate: never executes twice
    _seenOrder.add(actionId);
    if (_seenOrder.length > 500) _seen.remove(_seenOrder.removeAt(0));
    final color = _seatOf[m.playerId];
    if (color == null) return;
    final index = msg['index'];
    _events.add(RemoteRequest(
      actionId: actionId,
      sender: color,
      isRoll: kind == 'roll',
      expectedVersion: v,
      tokenIndex: index is int ? index : null,
    ));
  }

  void _onEmote(_Member m, Object? text) {
    final color = _seatOf[m.playerId];
    if (color == null || text is! String || text.isEmpty || text.length > 40) return;
    _host._broadcast('emote', {'color': color.name, 'text': text}, m);
    _emotes.add((color, text));
  }

  void _seatChanged(String? notice) {
    if (!_open) return;
    _events.add(const SeatsChanged());
    _problemTimer?.cancel();
    _problem.value = notice;
    if (notice != null) {
      _problemTimer = Timer(const Duration(seconds: 4), () => _problem.value = null);
    }
  }

  @override
  void requestRoll(int expectedVersion) {}
  @override
  void requestMove(int expectedVersion, int tokenIndex) {}
  @override
  void requestSync() {}

  @override
  void sendEmote(String text) {
    final c = _seatOf[_host.hostPlayerId];
    if (c != null) _host._broadcast('emote', {'color': c.name, 'text': text});
  }

  @override
  void leaveMatch() => _host.endMatch();

  void _close() {
    if (!_open) return;
    _open = false;
    _problemTimer?.cancel();
    _events.close();
    _emotes.close();
    _ended.close();
  }
}
