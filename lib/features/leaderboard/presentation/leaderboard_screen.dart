import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';

/// Records kept on this device.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final stats = ref.watch(statsProvider);
    return MenuScaffold(
      title: 'Leaderboard',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionLabel('On this device'),
          Card(
            child: ListTile(
              leading: CharacterAvatar(characterId: s.characterId, color: AppColors.leaf, size: 44),
              title: Text(s.playerName, style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text('${stats.games} games · ${stats.captures} captures'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${stats.wins}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.leaf)),
                  const Text('wins', style: TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Wins from Wi-Fi matches count too. Records stay on this phone.',
                style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.inkSoft),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
