import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';
import '../../game/domain/rules/ludo_rules.dart';
import '../lan/lan_client.dart';
import '../lan/lan_discovery.dart';
import '../lan/lan_host.dart';
import '../lan/lan_protocol.dart';
import 'lan_lobby_screen.dart';

/// Wi-Fi Play: host a room on this phone or join one on the same network.
class LanScreen extends ConsumerStatefulWidget {
  const LanScreen({super.key});

  @override
  ConsumerState<LanScreen> createState() => _LanScreenState();
}

class _LanScreenState extends ConsumerState<LanScreen> {
  final _scanner = RoomScanner();
  final _address = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scanner.start();
  }

  @override
  void dispose() {
    _scanner.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _host() async {
    final s = ref.read(settingsProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final host = await LanHost.open(
        hostName: s.playerName,
        characterId: s.characterId,
        rules: LudoRules.forPreset(s.rulesPreset, custom: s.customRules),
        themeId: s.boardThemeId,
      );
      if (!mounted) {
        await host.close();
        return;
      }
      await Navigator.of(context).push(LanLobbyScreen.route(host: host));
    } catch (e) {
      setState(() => _error = 'Could not open a room on this phone: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(HostAddress address) async {
    final s = ref.read(settingsProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    final client = LanClient(name: s.playerName, characterId: s.characterId);
    try {
      await client.connect(address);
      if (!mounted) {
        client.dispose();
        return;
      }
      await Navigator.of(context).push(LanLobbyScreen.route(client: client));
    } on LanJoinError catch (e) {
      client.dispose();
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _joinTyped() {
    final a = HostAddress.tryParse(_address.text);
    if (a == null) {
      setState(() => _error = 'Type the address shown on the host phone, like 192.168.1.23');
      return;
    }
    _join(a);
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Wi-Fi Play',
      child: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _InfoCard(
              icon: Icons.wifi_rounded,
              text: 'Play together on the same Wi-Fi, or have everyone join the host phone\'s hotspot. '
                  'No internet or account needed. The host phone rolls every die.',
            ),
            const SizedBox(height: 14),
            BigButton(label: 'HOST A ROOM', icon: Icons.add_home_rounded, onPressed: _busy ? null : _host),
            const SectionLabel('Rooms nearby'),
            ListenableBuilder(
              listenable: _scanner,
              builder: (context, _) {
                final rooms = _scanner.rooms;
                if (rooms.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      if (_scanner.available)
                        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _scanner.available
                              ? 'Looking for rooms on this network… If none appear, type the host\'s address below.'
                              : 'This phone can\'t search the network. Type the host\'s address below.',
                          style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ]),
                  );
                }
                return Column(children: [
                  for (final r in rooms)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ChunkyCard(
                        semanticLabel: 'Join ${r.roomName}',
                        onTap: r.open && !_busy ? () => _join(r.address) : null,
                        child: Row(children: [
                          Icon(Icons.meeting_room_rounded, size: 30, color: toneInk(AppColors.leaf)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(r.roomName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                              Text('${r.players}/4 players · ${r.address.display}',
                                  style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w700)),
                            ]),
                          ),
                          Text(r.open ? 'JOIN' : 'PLAYING',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900, color: toneInk(r.open ? AppColors.leaf : AppColors.inkSoft))),
                        ]),
                      ),
                    ),
                ]);
              },
            ),
            const SectionLabel('Join by address'),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _address,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.:]'))],
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _joinTyped(),
                  decoration: InputDecoration(
                    labelText: 'Host address',
                    hintText: '192.168.1.23',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: toneSurface(Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: _busy ? null : _joinTyped,
                  style: FilledButton.styleFrom(backgroundColor: AppColors.leaf, foregroundColor: Colors.white),
                  child: const Text('JOIN', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ]),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _InfoCard(icon: Icons.error_outline_rounded, text: _error!, warning: true),
              ),
            const SectionLabel('Tips'),
            for (final t in const [
              'Using a hotspot? The phone sharing the hotspot should host.',
              'The first time, allow "Local Network" access when your phone asks.',
              'If someone drops out, they can rejoin from this screen and a bot covers their turns meanwhile.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $t', style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text, this.warning = false});
  final IconData icon;
  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: toneSurface(warning ? const Color(0xFFFFE3DF) : const Color(0xFFE3F0FB)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: toneInk(warning ? const Color(0xFFB3261E) : const Color(0xFF1F5FA8))),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontWeight: FontWeight.w700, color: toneInk(AppColors.ink)))),
        ]),
      );
}
