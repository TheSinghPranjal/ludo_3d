import 'dart:convert';
import 'dart:io';

import '../../game/domain/models/game_state.dart';
import '../../game/domain/rules/ludo_rules.dart';

/// Wi-Fi / hotspot play: one phone hosts, the others connect over the local
/// network with a WebSocket. JSON text frames, field `t` is the type.
abstract final class LanConfig {
  static const protocol = 2;
  static const appTag = 'hoppy-ludo-3d';
  static const basePort = 4040;
  static const portAttempts = 10;
  static const discoveryPort = 4041;
  static const beaconInterval = Duration(seconds: 1);
  static const roomExpiry = Duration(seconds: 4);
  static const pingInterval = Duration(seconds: 3);
  static const connectTimeout = Duration(seconds: 6);

  /// A disconnected player keeps the seat; a bot plays for them after this.
  static const botTakeoverAfter = Duration(seconds: 8);
  static const reconnectWindow = Duration(seconds: 40);
  static const maxPlayers = 4;

  /// Limits for untrusted peers on the same network.
  static const maxPending = 16;
  static const helloTimeout = Duration(seconds: 10);
  static const maxRooms = 32;
  static const maxRoomName = 40;
  static const maxEmote = 40;
}

String encodeMessage(String type, [Map<String, dynamic> body = const {}]) =>
    jsonEncode({'t': type, ...body});

Map<String, dynamic>? decodeMessage(Object? raw) {
  if (raw is! String || raw.length > 512 * 1024) return null;
  try {
    final v = jsonDecode(raw);
    if (v is Map && v['t'] is String) return Map<String, dynamic>.from(v);
  } catch (_) {}
  return null;
}

/// A player in the Wi-Fi lobby.
class LobbyMember {
  const LobbyMember({
    required this.playerId,
    required this.name,
    required this.characterId,
    this.ready = false,
    this.connected = true,
    this.isHost = false,
  });

  final String playerId;
  final String name;
  final String characterId;
  final bool ready;
  final bool connected;
  final bool isHost;

  Map<String, dynamic> toJson() => {
        'playerId': playerId,
        'name': name,
        'characterId': characterId,
        'ready': ready,
        'connected': connected,
        'host': isHost,
      };

  factory LobbyMember.fromJson(Map<String, dynamic> j) => LobbyMember(
        playerId: j['playerId'] as String,
        name: j['name'] as String? ?? 'Player',
        characterId: j['characterId'] as String? ?? 'panda',
        ready: j['ready'] as bool? ?? false,
        connected: j['connected'] as bool? ?? true,
        isHost: j['host'] as bool? ?? false,
      );
}

/// What every device shows in the lobby.
class LobbySnapshot {
  const LobbySnapshot({
    required this.roomName,
    required this.members,
    required this.fillWithBots,
    required this.botDifficulty,
    required this.rules,
    required this.themeId,
    required this.inMatch,
  });

  final String roomName;
  final List<LobbyMember> members;
  final bool fillWithBots;
  final AiDifficulty botDifficulty;
  final LudoRules rules;
  final String themeId;
  final bool inMatch;

  /// Seats in the next match (members plus bots when enabled).
  int get seatCount => fillWithBots ? LanConfig.maxPlayers : members.length;

  bool get canStart =>
      !inMatch && seatCount >= 2 && members.where((m) => !m.isHost).every((m) => m.ready && m.connected);

  Map<String, dynamic> toJson() => {
        'roomName': roomName,
        'members': [for (final m in members) m.toJson()],
        'fillWithBots': fillWithBots,
        'botDifficulty': botDifficulty.name,
        'rules': rules.toJson(),
        'themeId': themeId,
        'inMatch': inMatch,
      };

  factory LobbySnapshot.fromJson(Map<String, dynamic> j) => LobbySnapshot(
        roomName: j['roomName'] as String? ?? 'Room',
        members: [
          for (final m in j['members'] as List? ?? const []) LobbyMember.fromJson(Map<String, dynamic>.from(m as Map)),
        ],
        fillWithBots: j['fillWithBots'] as bool? ?? false,
        botDifficulty: AiDifficulty.values.asNameMap()[j['botDifficulty']] ?? AiDifficulty.medium,
        rules: LudoRules.fromJson(Map<String, dynamic>.from(j['rules'] as Map)),
        themeId: j['themeId'] as String? ?? 'garden',
        inMatch: j['inMatch'] as bool? ?? false,
      );
}

/// Host address typed by a player: `192.168.1.20`, `192.168.1.20:4041`.
class HostAddress {
  const HostAddress(this.host, this.port);
  final String host;
  final int port;

  String get display => port == LanConfig.basePort ? host : '$host:$port';
  Uri get uri => Uri(scheme: 'ws', host: host, port: port, path: '/play');

  static HostAddress? tryParse(String raw) {
    var v = raw.trim().toLowerCase();
    if (v.isEmpty) return null;
    for (final p in const ['ws://', 'http://']) {
      if (v.startsWith(p)) v = v.substring(p.length);
    }
    v = v.split('/').first;
    var port = LanConfig.basePort;
    final colon = v.lastIndexOf(':');
    if (colon > 0) {
      final p = int.tryParse(v.substring(colon + 1));
      if (p == null || p <= 0 || p > 65535) return null;
      port = p;
      v = v.substring(0, colon);
    }
    final parts = v.split('.');
    if (parts.length != 4) return null;
    for (final part in parts) {
      final n = int.tryParse(part);
      if (n == null || n < 0 || n > 255) return null;
    }
    return HostAddress(v, port);
  }

  @override
  bool operator ==(Object other) => other is HostAddress && other.host == host && other.port == port;
  @override
  int get hashCode => Object.hash(host, port);
}

/// Local IPv4 addresses, most likely Wi-Fi/hotspot first.
Future<List<String>> localIpv4Addresses() async {
  final out = <String>[];
  try {
    final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLinkLocal: false);
    for (final i in interfaces) {
      for (final a in i.addresses) {
        if (!a.isLoopback) out.add(a.address);
      }
    }
  } catch (_) {
    // Some platforms refuse interface listing; players can still type the IP.
  }
  int score(String ip) => ip.startsWith('192.168.')
      ? 3
      : ip.startsWith('10.')
          ? 2
          : ip.startsWith('172.')
              ? 1
              : 0;
  out.sort((a, b) {
    final s = score(b).compareTo(score(a));
    return s != 0 ? s : a.compareTo(b);
  });
  return out;
}
