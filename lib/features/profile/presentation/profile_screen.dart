import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';
import '../../characters/domain/character_catalog.dart';
import '../../customization/presentation/customize_screen.dart';
import '../../game/rendering/preview_scene.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final stats = ref.watch(statsProvider);

    Widget stat(String label, String value) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(children: [
                Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.leaf)),
                Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
              ]),
            ),
          ),
        );

    return MenuScaffold(
      title: 'Profile',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(height: 200, child: Preview3D.character(characterId: s.characterId)),
          Center(
            child: Text('Favourite: ${CharacterCatalog.byId(s.characterId).name}',
                style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.inkSoft)),
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: s.playerName,
            maxLength: 16,
            decoration: const InputDecoration(labelText: 'Player name', border: OutlineInputBorder()),
            onChanged: (v) {
              if (v.trim().isNotEmpty) ref.read(settingsProvider.notifier).update((x) => x.copyWith(playerName: v.trim()));
            },
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CustomizeScreen())),
            icon: const Icon(Icons.pets_rounded),
            label: const Text('Change character'),
          ),
          const SectionLabel('Statistics (this device)'),
          Row(children: [stat('Games', '${stats.games}'), const SizedBox(width: 8), stat('Wins', '${stats.wins}')]),
          const SizedBox(height: 8),
          Row(children: [
            stat('Win rate', '${(stats.winRate * 100).round()}%'),
            const SizedBox(width: 8),
            stat('Captures', '${stats.captures}'),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            stat('Sixes', '${stats.sixes}'),
            const SizedBox(width: 8),
            stat('Tokens home', '${stats.tokensHome}'),
          ]),
        ],
      ),
    );
  }
}
