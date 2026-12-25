import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'lan_protocol.dart';

/// A room seen on the local network.
class DiscoveredRoom {
  const DiscoveredRoom({
    required this.address,
    required this.roomName,
    required this.players,
    required this.open,
    required this.lastSeen,
  });
  final HostAddress address;
  final String roomName;
  final int players;
  final bool open;
  final DateTime lastSeen;
}

/// Host side: announces the room with a UDP broadcast once a second.
///
/// Broadcast is best effort. Some networks block it, and iOS only allows it
/// with Apple's multicast entitlement, so players can always type the IP.
class RoomBeacon {
  RoomBeacon({required this.port, required this.describe});
  final int port;
  final Map<String, dynamic> Function() describe;

  RawDatagramSocket? _socket;
  Timer? _timer;
  List<InternetAddress> _targets = const [];

  Future<void> start() async {
    try {
      final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      s.broadcastEnabled = true;
      _socket = s;
    } catch (_) {
      return; // no broadcast on this platform; manual IP still works
    }
    final ips = await localIpv4Addresses();
    _targets = {
      InternetAddress('255.255.255.255'),
      for (final ip in ips) InternetAddress('${ip.substring(0, ip.lastIndexOf('.'))}.255'),
    }.toList();
    _send();
    _timer = Timer.periodic(LanConfig.beaconInterval, (_) => _send());
  }

  void _send() {
    final s = _socket;
    if (s == null) return;
    final bytes = utf8.encode(jsonEncode({
      'app': LanConfig.appTag,
      'proto': LanConfig.protocol,
      'port': port,
      ...describe(),
    }));
    for (final t in _targets) {
      try {
        s.send(bytes, t, LanConfig.discoveryPort);
      } catch (_) {}
    }
  }

  void stop() {
    _timer?.cancel();
    _socket?.close();
    _socket = null;
  }
}

/// Join side: listens for room beacons.
class RoomScanner extends ChangeNotifier {
  RawDatagramSocket? _socket;
  Timer? _sweep;
  final Map<HostAddress, DiscoveredRoom> _rooms = {};
  bool _available = true;
  bool _disposed = false;

  /// False when this device could not listen for broadcasts.
  bool get available => _available;

  List<DiscoveredRoom> get rooms => _rooms.values.toList()..sort((a, b) => a.roomName.compareTo(b.roomName));

  Future<void> start() async {
    try {
      final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, LanConfig.discoveryPort, reuseAddress: true);
      if (_disposed) {
        s.close();
        return;
      }
      _socket = s;
      s.listen((event) {
        if (event != RawSocketEvent.read) return;
        final d = s.receive();
        if (d != null) _onPacket(d);
      });
    } catch (_) {
      _available = false;
      _notify();
      return;
    }
    _sweep = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      final before = _rooms.length;
      _rooms.removeWhere((_, r) => now.difference(r.lastSeen) > LanConfig.roomExpiry);
      if (_rooms.length != before) _notify();
    });
  }

  void _onPacket(Datagram d) {
    try {
      final j = jsonDecode(utf8.decode(d.data));
      if (j is! Map || j['app'] != LanConfig.appTag || j['proto'] != LanConfig.protocol) return;
      final port = j['port'];
      if (port is! int || port <= 0 || port > 65535) return;
      final address = HostAddress(d.address.address, port);
      if (!_rooms.containsKey(address) && _rooms.length >= LanConfig.maxRooms) return;
      final name = (j['room'] as String?) ?? 'Room';
      _rooms[address] = DiscoveredRoom(
        address: address,
        roomName: name.length > LanConfig.maxRoomName ? name.substring(0, LanConfig.maxRoomName) : name,
        players: (j['players'] as int?) ?? 1,
        open: (j['open'] as bool?) ?? true,
        lastSeen: DateTime.now(),
      );
      _notify();
    } catch (_) {}
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sweep?.cancel();
    _socket?.close();
    super.dispose();
  }
}
