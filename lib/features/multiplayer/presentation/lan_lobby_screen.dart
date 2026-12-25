import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/tone.dart';
import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../game/domain/board_geometry/classic_board.dart';
import '../../game/domain/models/game_state.dart';
import '../../game/domain/rules/ludo_rules.dart';
import '../../game/domain/rules/rules_engine.dart';
import '../../game/presentation/game_screen.dart';
import '../lan/lan_client.dart';
import '../lan/lan_host.dart';
import '../lan/lan_protocol.dart';

/// The Wi-Fi room before (and between) matches. Exactly one of [host] or
/// [client] is set. Leaving this screen closes the room / leaves it.
class LanLobbyScreen extends StatefulWidget {
  const LanLobbyScreen({super.key, this.host, this.client}) : assert((host == null) != (client == null));

  static const routeName = 'lan-lobby';

  static Route<void> route({LanHost? host, LanClient? client}) => MaterialPageRoute(
        settings: const RouteSettings(name: routeName),
        builder: (_) => LanLobbyScreen(host: host, client: client),
      );

  final LanHost? host;
  final LanClient? client;

  @override
  State<LanLobbyScreen> createState() => _LanLobbyScreenState();
}

class _LanLobbyScreenState extends State<LanLobbyScreen> {
  StreamSubscription<LanMatchStart>? _startSub;
  final _engine = RulesEngine(ClassicBoardGeometry());
  bool _closedHandled = false;

  Listenable get _source => widget.host ?? widget.client!;
  bool get _isHost => widget.host != null;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    if (client != null) {
      _startSub = client.starts.listen((start) {
        if (!mounted) return;
        _openMatch(GameScreen(config: start.config, resumeState: start.state, link: start.link));
      });
      client.addListener(_onClientChanged);
    }
  }

  void _openMatch(GameScreen screen) {
    final nav = Navigator.of(context);
    // Make sure the room is the top screen before opening a match.
    nav.popUntil(ModalRoute.withName(LanLobbyScreen.routeName));
    nav.push(MaterialPageRoute(builder: (_) => screen));
  }

  void _onClientChanged() {
    final client = widget.client!;
    if (client.status != LanClientStatus.closed || _closedHandled || !mounted) return;
    _closedHandled = true;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    nav.popUntil(ModalRoute.withName(LanLobbyScreen.routeName));
    nav.pop();
    final reason = client.closedReason;
    if (reason != null && reason != 'You left') messenger?.showSnackBar(SnackBar(content: Text(reason)));
  }

  @override
  void dispose() {
    _startSub?.cancel();
    widget.client?.removeListener(_onClientChanged);
    final host = widget.host;
    if (host != null) unawaited(host.close());
    final client = widget.client;
    if (client != null) {
      _closedHandled = true;
      client.dispose();
    }
    super.dispose();
  }

  void _start() {
    final host = widget.host!;
    try {
      final link = host.startMatch(_engine);
      _openMatch(GameScreen(config: link.config, resumeState: link.state, link: link));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _source,
      builder: (context, _) {
        final lobby = widget.host?.lobby ?? widget.client!.lobby;
        final myId = widget.host?.hostPlayerId ?? widget.client!.playerId;
        return MenuScaffold(
          title: _isHost ? 'Your room' : 'Room',
          bottom: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: lobby == null ? const SizedBox.shrink() : _bottomBar(lobby, myId),
          ),
          child: lobby == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _header(lobby),
                    SectionLabel('Players (${lobby.members.length}/${LanConfig.maxPlayers})'),
                    for (var i = 0; i < LanConfig.maxPlayers; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: i < lobby.members.length
                            ? _MemberRow(member: lobby.members[i], isMe: lobby.members[i].playerId == myId)
                            : _EmptySeat(bot: lobby.fillWithBots),
                      ),
                    if (_isHost) ..._hostSettings(lobby) else ..._guestSettings(lobby),
                  ],
                ),
        );
      },
    );
  }

  Widget _header(LobbySnapshot lobby) {
    final host = widget.host;
    if (host == null) {
      final client = widget.client!;
      final reconnecting = client.status == LanClientStatus.reconnecting;
      return _Banner(
        icon: reconnecting ? Icons.wifi_off_rounded : Icons.wifi_rounded,
        title: reconnecting ? 'Reconnecting…' : 'Connected to ${lobby.roomName}',
        body: lobby.inMatch
            ? 'A match is in progress. You\'ll join the next one.'
            : 'Tap READY when you are set. The host starts the match.',
      );
    }
    final addresses = host.addresses;
    final main = addresses.isEmpty
        ? null
        : (host.port == LanConfig.basePort ? addresses.first : '${addresses.first}:${host.port}');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: toneSurface(AppColors.meadowDeep), borderRadius: BorderRadius.circular(22)),
      child: Column(children: [
        const Text('Room open on this network', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 6),
        if (main != null)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: SelectableText(main,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 28, letterSpacing: 0.5)),
            ),
            IconButton(
              tooltip: 'Copy address',
              onPressed: () => Clipboard.setData(ClipboardData(text: main)),
              icon: const Icon(Icons.copy_rounded),
            ),
          ])
        else
          const Text('Connect to Wi-Fi or turn on your hotspot, then reopen the room.',
              textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
        if (addresses.length > 1)
          Text('Also: ${addresses.skip(1).join(' · ')}',
              textAlign: TextAlign.center,
              style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w600, fontSize: 12)),
        const SizedBox(height: 6),
        Text(
          'Friends open Wi-Fi Play and tap your room, or type this address.',
          textAlign: TextAlign.center,
          style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w700),
        ),
      ]),
    );
  }

  List<Widget> _hostSettings(LobbySnapshot lobby) {
    final host = widget.host!;
    final locked = lobby.inMatch;
    return [
      const SectionLabel('Match settings'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: lobby.fillWithBots,
        onChanged: locked ? null : host.setFillWithBots,
        title: const Text('Fill empty seats with computer', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      if (lobby.fillWithBots)
        SegmentedButton<AiDifficulty>(
          segments: const [
            ButtonSegment(value: AiDifficulty.easy, label: Text('Easy')),
            ButtonSegment(value: AiDifficulty.medium, label: Text('Medium')),
            ButtonSegment(value: AiDifficulty.hard, label: Text('Hard')),
          ],
          selected: {lobby.botDifficulty},
          onSelectionChanged: locked ? null : (v) => host.setBotDifficulty(v.first),
        ),
      const SizedBox(height: 12),
      SegmentedButton<RulesPreset>(
        segments: const [
          ButtonSegment(value: RulesPreset.classic, label: Text('Classic')),
          ButtonSegment(value: RulesPreset.indianClassic, label: Text('Indian')),
        ],
        selected: {lobby.rules.preset == RulesPreset.indianClassic ? RulesPreset.indianClassic : RulesPreset.classic},
        onSelectionChanged: locked ? null : (v) => host.setRules(LudoRules.forPreset(v.first)),
      ),
      const SizedBox(height: 8),
      ..._rulesText(lobby.rules),
    ];
  }

  List<Widget> _guestSettings(LobbySnapshot lobby) => [
        const SectionLabel('Rules'),
        ..._rulesText(lobby.rules),
        if (lobby.fillWithBots)
          Text('Empty seats: computer (${lobby.botDifficulty.name})',
              style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w600)),
      ];

  List<Widget> _rulesText(LudoRules rules) => [
        for (final line in rules.describe())
          Text('• $line', style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w600)),
      ];

  Widget _bottomBar(LobbySnapshot lobby, String? myId) {
    if (_isHost) {
      final waiting = lobby.members.where((m) => !m.isHost && !(m.ready && m.connected)).map((m) => m.name);
      final hint = lobby.inMatch
          ? 'Match in progress'
          : lobby.seatCount < 2
              ? 'Waiting for a friend to join (or fill seats with computer)'
              : waiting.isNotEmpty
                  ? 'Waiting for ${waiting.join(', ')} to be ready'
                  : null;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(hint,
                textAlign: TextAlign.center,
                style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w700)),
          ),
        BigButton(label: 'START MATCH', icon: Icons.play_arrow_rounded, onPressed: lobby.canStart ? _start : null),
      ]);
    }
    final me = lobby.members.where((m) => m.playerId == myId).firstOrNull;
    final ready = me?.ready ?? false;
    return BigButton(
      label: ready ? 'READY ✓  (tap to cancel)' : 'READY',
      color: ready ? AppColors.inkSoft : AppColors.leaf,
      onPressed: lobby.inMatch ? null : () => widget.client!.setReady(!ready),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: toneSurface(AppColors.meadowDeep), borderRadius: BorderRadius.circular(22)),
        child: Row(children: [
          Icon(icon, size: 30, color: toneInk(AppColors.leafDark)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 2),
              Text(body, style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      );
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.isMe});
  final LobbyMember member;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final tags = [if (member.isHost) 'Host', if (isMe) 'You'].join(' · ');
    final (String state, Color color) = !member.connected
        ? ('Reconnecting…', const Color(0xFFB3261E))
        : member.ready
            ? ('Ready', AppColors.leaf)
            : ('Not ready', AppColors.inkSoft);
    return ChunkyCard(
      semanticLabel: '${member.name}, $state',
      child: Row(children: [
        CharacterAvatar(characterId: member.characterId, color: AppColors.leaf, size: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(member.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            if (tags.isNotEmpty)
              Text(tags, style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w700, fontSize: 12)),
          ]),
        ),
        Text(state, style: TextStyle(fontWeight: FontWeight.w900, color: toneInk(color))),
      ]),
    );
  }
}

class _EmptySeat extends StatelessWidget {
  const _EmptySeat({required this.bot});
  final bool bot;

  @override
  Widget build(BuildContext context) => Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: toneRim(AppColors.line), width: 2),
        ),
        child: Row(children: [
          Icon(bot ? Icons.smart_toy_rounded : Icons.hourglass_empty_rounded, color: toneInk(AppColors.inkSoft)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(bot ? 'Computer player' : 'Waiting for a player…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}
