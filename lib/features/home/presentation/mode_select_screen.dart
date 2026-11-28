import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../game/application/match_config.dart';
import '../../game/presentation/match_setup_screen.dart';
import '../../multiplayer/presentation/lan_screen.dart';

class ModeSelectScreen extends StatelessWidget {
  const ModeSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return MenuScaffold(
      title: 'Choose mode',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ModeCard(
            title: 'Play with Computer',
            subtitle: '1–3 AI opponents · Easy, Medium, Hard · works offline',
            icon: Icons.smart_toy_rounded,
            tint: const Color(0xFFCFE6C2),
            onTap: () => push(const MatchSetupScreen(mode: MatchMode.vsComputer)),
          ),
          _ModeCard(
            title: 'Pass & Play',
            subtitle: '2–4 friends on one device · optional privacy screen',
            icon: Icons.groups_rounded,
            tint: const Color(0xFFF7E6B5),
            onTap: () => push(const MatchSetupScreen(mode: MatchMode.passAndPlay)),
          ),
          _ModeCard(
            title: 'Wi-Fi Play',
            subtitle: '2–4 phones on the same Wi-Fi or hotspot · no internet needed',
            icon: Icons.wifi_rounded,
            tint: const Color(0xFFC9DAF5),
            onTap: () => push(const LanScreen()),
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.title, required this.subtitle, required this.icon, required this.tint, required this.onTap});
  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ChunkyCard(
        onTap: onTap,
        semanticLabel: title,
        child: Row(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(18)),
              child: Icon(icon, size: 36, color: AppColors.ink),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
