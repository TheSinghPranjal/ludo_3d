import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';
import '../../customization/presentation/customize_screen.dart';
import '../../game/application/match_config.dart';
import '../../game/domain/models/game_state.dart';
import '../../game/presentation/game_screen.dart';
import '../../game/presentation/match_setup_screen.dart';
import '../../game/rendering/preview_scene.dart';
import '../../leaderboard/presentation/leaderboard_screen.dart';
import '../../multiplayer/presentation/lan_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import 'mode_select_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Map<String, dynamic>? _saved;

  @override
  void initState() {
    super.initState();
    _refreshSaved();
  }

  void _refreshSaved() => setState(() => _saved = ref.read(localStoreProvider).loadSavedMatch());

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _refreshSaved();
  }

  void _resume() {
    final saved = _saved;
    if (saved == null) return;
    try {
      final config = MatchConfig.fromJson(Map<String, dynamic>.from(saved['config'] as Map));
      final state = GameState.fromJson(Map<String, dynamic>.from(saved['state'] as Map));
      _push(GameScreen(config: config, resumeState: state));
    } catch (_) {
      ref.read(localStoreProvider).clearSavedMatch();
      _refreshSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final stats = ref.watch(statsProvider);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth > 700;
          final preview = Container(
            decoration: BoxDecoration(
              color: AppColors.meadowDeep,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.ink, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(child: Preview3D.character(characterId: settings.characterId)),
                Positioned(
                  left: 12,
                  bottom: 10,
                  child: Text('Drag to spin', style: TextStyle(color: AppColors.inkSoft.withValues(alpha: 0.8))),
                ),
              ],
            ),
          );
          final menu = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_saved != null) ...[
                ChunkyCard(
                  onTap: _resume,
                  color: AppColors.sun,
                  semanticLabel: 'Resume saved match',
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  child: const Row(children: [
                    Icon(Icons.play_circle_fill_rounded, size: 30),
                    SizedBox(width: 10),
                    Expanded(child: Text('Resume match', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17))),
                    Icon(Icons.chevron_right_rounded),
                  ]),
                ),
                const SizedBox(height: 12),
              ],
              BigButton(label: 'PLAY', icon: Icons.play_arrow_rounded, onPressed: () => _push(const ModeSelectScreen())),
              const SizedBox(height: 14),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 2.5,
                children: [
                  _Tile('Wi-Fi Play', Icons.wifi_rounded, () => _push(const LanScreen())),
                  _Tile('Pass & Play', Icons.groups_rounded,
                      () => _push(const MatchSetupScreen(mode: MatchMode.passAndPlay))),
                  _Tile('Characters', Icons.pets_rounded, () => _push(const CustomizeScreen(initialTab: 0))),
                  _Tile('Boards & Dice', Icons.grid_view_rounded, () => _push(const CustomizeScreen(initialTab: 1))),
                ],
              ),
            ],
          );
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => _push(const ProfileScreen()),
                      borderRadius: BorderRadius.circular(30),
                      child: CharacterAvatar(characterId: settings.characterId, color: AppColors.leaf, size: 50),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(settings.playerName, style: Theme.of(context).textTheme.titleLarge),
                          Text('${stats.wins} wins · ${stats.games} games',
                              style: const TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'Settings',
                      onPressed: () => _push(const SettingsScreen()),
                      icon: const Icon(Icons.settings_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: wide
                      ? Row(children: [
                          Expanded(child: preview),
                          const SizedBox(width: 16),
                          Expanded(child: SingleChildScrollView(child: menu)),
                        ])
                      : Column(children: [
                          Expanded(child: preview),
                          const SizedBox(height: 16),
                          menu,
                        ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    _NavItem('Wi-Fi', Icons.wifi_rounded, () => _push(const LanScreen())),
                    _NavItem('Leaderboard', Icons.emoji_events_rounded, () => _push(const LeaderboardScreen())),
                    _NavItem('Profile', Icons.person_rounded, () => _push(const ProfileScreen())),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChunkyCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        semanticLabel: label,
        child: Row(children: [
          Icon(icon, color: AppColors.leaf),
          const SizedBox(width: 8),
          Expanded(
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1.1))),
        ]),
      );
}

class _NavItem extends StatelessWidget {
  const _NavItem(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: AppColors.ink),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ]),
          ),
        ),
      );
}
