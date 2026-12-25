import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../game/application/match_config.dart';
import '../../game/application/match_link.dart';
import '../../game/domain/models/game_state.dart';
import '../../game/domain/models/player_color.dart';
import 'lan_protocol.dart';

enum LanClientStatus { connecting, connected, reconnecting, closed }

/// A match the host started; the UI opens the game screen with it.
class LanMatchStart {
  const LanMatchStart(this.config, this.state, this.link);
  final MatchConfig config;
  final GameState state;
  final ClientMatchLink link;
}

/// Joins a Wi-Fi room. Survives short drops: it reconnects with the secret
/// token the host issued and asks for the latest state.
class LanClient extends ChangeNotifier {
  LanClient({required this.name, required this.characterId});

  final String name;
  final String characterId;

  HostAddress? _address;
  HostAddress? get address => _address;
  WebSocket? _socket;
  String? _playerId;
  String? _token;
  String? get playerId => _playerId;

  LanClientStatus _status = LanClientStatus.connecting;
  LanClientStatus get status => _status;
  String? _closedReason;
  String? get closedReason => _closedReason;

  LobbySnapshot? _lobby;
  LobbySnapshot? get lobby => _lobby;

  ClientMatchLink? _match;
  final _starts = StreamController<LanMatchStart>.broadcast();
  Stream<LanMatchStart> get starts => _starts.stream;

  Completer<void>? _welcome;
  bool _leaving = false;
  bool _disposed = false;
  final _random = Random.secure();

  /// Connects and joins. Throws a [LanJoinError] with a readable message.
  Future<void> connect(HostAddress address) async {
    _address = address;
    _status = LanClientStatus.connecting;
    _notify();
    await _open(address);
  }

  Future<void> _open(HostAddress address) async {
    final WebSocket ws;
    try {
      ws = await WebSocket.connect(address.uri.toString()).timeout(LanConfig.connectTimeout);
    } on TimeoutException {
      throw const LanJoinError('No answer from that address. Check both phones are on the same Wi-Fi or hotspot.');
    } catch (_) {
      throw const LanJoinError('Could not reach a room there. Check the address and that the host is still in the lobby.');
    }
    if (_disposed) {
      unawaited(ws.close());
      return;
    }
    ws.pingInterval = LanConfig.pingInterval;
    _socket = ws;
    final welcome = _welcome = Completer<void>();
    ws.listen(
      (raw) => _onFrame(ws, raw),
      onDone: () => _onDone(ws),
      onError: (_) {},
      cancelOnError: true,
    );
    _send('hello', {
      'proto': LanConfig.protocol,
      'name': name,
      'characterId': characterId,
      'playerId': _playerId,
      'token': _token,
    });
    try {
      await welcome.future.timeout(LanConfig.connectTimeout);
    } on TimeoutException {
      unawaited(ws.close());
      throw const LanJoinError('The room did not answer. Try again.');
    }
  }

  void _send(String type, [Map<String, dynamic> body = const {}]) {
    try {
      _socket?.add(encodeMessage(type, body));
    } catch (_) {}
  }

  String _newActionId() => List.generate(20, (_) => _random.nextInt(16).toRadixString(16)).join();

  void _onFrame(WebSocket ws, Object? raw) {
    if (!identical(ws, _socket)) return;
    final msg = decodeMessage(raw);
    if (msg == null) return;
    try {
      _handle(msg);
    } catch (_) {
      // A malformed frame must not take the app down; ask for a fresh copy.
      if (_match != null) _send('sync');
    }
  }

  void _handle(Map<String, dynamic> msg) {
    switch (msg['t']) {
      case 'welcome':
        _playerId = msg['playerId'] as String;
        _token = msg['token'] as String;
        _status = LanClientStatus.connected;
        _match?._setProblem(null);
        _welcome?.complete();
        _welcome = null;
        _notify();
      case 'error':
        final text = msg['message'] as String? ?? 'The room refused to connect.';
        final w = _welcome;
        _welcome = null;
        if (w != null && !w.isCompleted) w.completeError(LanJoinError(text));
      case 'lobby':
        _lobby = LobbySnapshot.fromJson(Map<String, dynamic>.from(msg['lobby'] as Map));
        _notify();
      case 'start' || 'resume':
        final config = MatchConfig.fromJson(Map<String, dynamic>.from(msg['config'] as Map));
        final state = GameState.fromJson(Map<String, dynamic>.from(msg['state'] as Map));
        final current = _match;
        if (msg['t'] == 'resume' && current != null && current._open) {
          current._events.add(RemoteSync(state));
        } else {
          current?._end('A new match started');
          final link = ClientMatchLink._(this);
          _match = link;
          _starts.add(LanMatchStart(config, state, link));
        }
      case 'roll':
        final value = msg['value'] as int;
        if (value < 1 || value > 6) throw const FormatException('dice value');
        _match?._events.add(RemoteRoll(msg['v'] as int, value));
      case 'move':
        _match?._events.add(RemoteMove(
          msg['v'] as int,
          TokenRef(PlayerColor.values.byName(msg['color'] as String), msg['index'] as int),
        ));
      case 'sync' || 'reject':
        _match?._events.add(RemoteSync(GameState.fromJson(Map<String, dynamic>.from(msg['state'] as Map))));
      case 'emote':
        final c = PlayerColor.values.asNameMap()[msg['color']];
        final text = msg['text'];
        if (c != null && text is String && text.length <= LanConfig.maxEmote) _match?._emotes.add((c, text));
      case 'ended':
        _match?._end(msg['reason'] as String? ?? 'The host ended the match');
        _match = null;
      case 'closed':
        _close(msg['reason'] as String? ?? 'The host closed the room');
    }
  }

  void _onDone(WebSocket ws) {
    if (!identical(ws, _socket)) return;
    _socket = null;
    final w = _welcome;
    _welcome = null;
    if (w != null && !w.isCompleted) {
      w.completeError(const LanJoinError('The room closed the connection.'));
      return;
    }
    if (_leaving || _status == LanClientStatus.closed) return;
    unawaited(_reconnect());
  }

  Future<void> _reconnect() async {
    final address = _address;
    if (address == null) return;
    _status = LanClientStatus.reconnecting;
    _match?._setProblem('Connection lost — reconnecting…');
    _notify();
    final deadline = DateTime.now().add(LanConfig.reconnectWindow);
    while (!_disposed && !_leaving && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (_disposed || _leaving || _status == LanClientStatus.closed) return;
      final offline = _offlineUntil;
      if (offline != null && DateTime.now().isBefore(offline)) continue;
      try {
        await _open(address);
        return; // welcome received; the host resends lobby + match state
      } catch (_) {}
    }
    _close('Lost connection to the host');
  }

  void _close(String reason) {
    _status = LanClientStatus.closed;
    _closedReason = reason;
    _match?._end(reason);
    _match = null;
    final ws = _socket;
    _socket = null;
    unawaited(ws?.close());
    _notify();
  }

  void setReady(bool ready) => _send('ready', {'ready': ready});

  /// Tests: drop the socket as if Wi-Fi blipped (no leave message) and stay
  /// offline for [stayAway] before reconnecting.
  @visibleForTesting
  void debugDropConnection({Duration stayAway = Duration.zero}) {
    _offlineUntil = DateTime.now().add(stayAway);
    unawaited(_socket?.close());
  }

  DateTime? _offlineUntil;

  Future<void> leave() async {
    _leaving = true;
    _send('leave');
    final ws = _socket;
    _socket = null;
    await ws?.close();
    _match?._end('You left');
    _match = null;
    _status = LanClientStatus.closed;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (!_leaving) unawaited(leave());
    _disposed = true;
    _starts.close();
    super.dispose();
  }
}

class LanJoinError implements Exception {
  const LanJoinError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Client side of a running match: sends requests, receives results.
class ClientMatchLink implements MatchLink {
  ClientMatchLink._(this._client);

  final LanClient _client;
  final _events = StreamController<RemoteEvent>();
  final _emotes = StreamController<(PlayerColor, String)>.broadcast();
  final _ended = StreamController<String>.broadcast();
  final _problem = ValueNotifier<String?>(null);
  bool _open = true;
  String? _endReason;

  /// Set when the match ended before the game screen subscribed.
  String? get endReason => _endReason;

  @override
  bool get isAuthority => false;
  @override
  String get localPlayerId => _client.playerId ?? '';
  @override
  Stream<RemoteEvent> get events => _events.stream;
  @override
  Stream<(PlayerColor, String)> get emotes => _emotes.stream;
  @override
  Stream<String> get ended => _ended.stream;
  @override
  ValueListenable<String?> get problem => _problem;

  void _setProblem(String? p) {
    if (_open) _problem.value = p;
  }

  @override
  bool isSeatActive(PlayerColor color) => true;
  @override
  void stateCommitted(GameState state) {}
  @override
  void publishRoll(int versionBefore, PlayerColor color, int value) {}
  @override
  void publishMove(int versionBefore, TokenRef token) {}
  @override
  void reject(String actionId, PlayerColor sender, RejectReason reason, GameState state) {}

  @override
  void requestRoll(int expectedVersion) =>
      _client._send('action', {'actionId': _client._newActionId(), 'kind': 'roll', 'v': expectedVersion});

  @override
  void requestMove(int expectedVersion, int tokenIndex) => _client._send(
      'action', {'actionId': _client._newActionId(), 'kind': 'move', 'v': expectedVersion, 'index': tokenIndex});

  @override
  void requestSync() => _client._send('sync');

  @override
  void sendEmote(String text) => _client._send('emote', {'text': text});

  @override
  void leaveMatch() {
    // Leaving the match screen as a guest leaves the room; the host's bot
    // takes over the seat.
    unawaited(_client.leave());
  }

  void _end(String reason) {
    if (!_open) return;
    _open = false;
    _endReason = reason;
    _ended.add(reason);
    _events.close();
    _emotes.close();
    _ended.close();
  }
}
