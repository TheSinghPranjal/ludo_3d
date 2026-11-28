import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';
import '../../game/domain/rules/ludo_rules.dart';
import '../../game/rendering/ludo_board_renderer.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);

    Widget card(List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: children))),
        );

    Widget slider(String label, double value, ValueChanged<double> onChanged) => ListTile(
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Slider(value: value, onChanged: onChanged, label: '${(value * 100).round()}%', divisions: 20),
        );

    final rules = s.rules;
    return MenuScaffold(
      title: 'Settings',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionLabel('Sound'),
          card([
            slider('Music volume', s.musicVolume, (v) => n.update((x) => x.copyWith(musicVolume: v))),
            slider('Sound effects', s.sfxVolume, (v) => n.update((x) => x.copyWith(sfxVolume: v))),
            SwitchListTile(
              title: const Text('Vibration', style: TextStyle(fontWeight: FontWeight.w800)),
              value: s.vibration,
              onChanged: (v) => n.update((x) => x.copyWith(vibration: v)),
            ),
          ]),
          const SectionLabel('Graphics & animation'),
          card([
            ListTile(
              title: const Text('Graphics quality', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Low keeps the board readable with fewer decorations and simpler models.'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<GraphicsQuality>(
                segments: const [
                  ButtonSegment(value: GraphicsQuality.low, label: Text('Low')),
                  ButtonSegment(value: GraphicsQuality.medium, label: Text('Medium')),
                  ButtonSegment(value: GraphicsQuality.high, label: Text('High')),
                ],
                selected: {s.quality},
                onSelectionChanged: (v) => n.update((x) => x.copyWith(quality: v.first)),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(title: const Text('Animation speed', style: TextStyle(fontWeight: FontWeight.w800))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 0.7, label: Text('Relaxed')),
                  ButtonSegment(value: 1.0, label: Text('Normal')),
                  ButtonSegment(value: 1.6, label: Text('Fast')),
                ],
                selected: {s.animationSpeed},
                onSelectionChanged: (v) => n.update((x) => x.copyWith(animationSpeed: v.first)),
              ),
            ),
            ListTile(
              title: const Text('Default camera zoom', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Slider(
                min: 0.85,
                max: 1.6,
                divisions: 15,
                value: s.cameraZoom,
                label: '${s.cameraZoom.toStringAsFixed(2)}×',
                onChanged: (v) => n.update((x) => x.copyWith(cameraZoom: v)),
              ),
            ),
            SwitchListTile(
              title: const Text('Auto-move when only one move', style: TextStyle(fontWeight: FontWeight.w800)),
              value: s.autoMoveSingleOption,
              onChanged: (v) => n.update((x) => x.copyWith(autoMoveSingleOption: v)),
            ),
          ]),
          const SectionLabel('Rules'),
          card([
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SegmentedButton<RulesPreset>(
                segments: const [
                  ButtonSegment(value: RulesPreset.classic, label: Text('Classic')),
                  ButtonSegment(value: RulesPreset.indianClassic, label: Text('Indian')),
                  ButtonSegment(value: RulesPreset.custom, label: Text('Custom')),
                ],
                selected: {s.rulesPreset},
                onSelectionChanged: (v) => n.update((x) => x.copyWith(rulesPreset: v.first)),
              ),
            ),
            if (s.rulesPreset == RulesPreset.custom)
              ..._customRuleToggles(s.customRules, (r) => n.update((x) => x.copyWith(customRules: r)))
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in rules.describe())
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text('• $line', style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.inkSoft)),
                      ),
                  ],
                ),
              ),
          ]),
          const SectionLabel('Pass & Play'),
          card([
            SwitchListTile(
              title: const Text('Privacy screen between turns', style: TextStyle(fontWeight: FontWeight.w800)),
              value: s.passPlayPrivacy,
              onChanged: (v) => n.update((x) => x.copyWith(passPlayPrivacy: v)),
            ),
          ]),
          const SectionLabel('Language, privacy & account'),
          card([
            const ListTile(
              title: Text('Language', style: TextStyle(fontWeight: FontWeight.w800)),
              trailing: Text('English', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('More languages will be added with localisation files.'),
            ),
            SwitchListTile(
              title: const Text('Share anonymous gameplay analytics', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Off by default. Nothing is sent until an analytics backend is configured.'),
              value: s.analyticsOptIn,
              onChanged: (v) => n.update((x) => x.copyWith(analyticsOptIn: v)),
            ),
            const ListTile(
              title: Text('Account', style: TextStyle(fontWeight: FontWeight.w800)),
              trailing: Text('Guest', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('No account needed. Wi-Fi Play uses your name and character from Profile.'),
            ),
          ]),
        ],
      ),
    );
  }

  List<Widget> _customRuleToggles(LudoRules r, ValueChanged<LudoRules> set) {
    Widget t(String label, bool v, LudoRules Function(bool) f) => SwitchListTile(
          dense: true,
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          value: v,
          onChanged: (x) => set(f(x)),
        );
    return [
      t('Six required to release', r.sixRequiredToRelease, (v) => r.copyWith(sixRequiredToRelease: v)),
      t('Extra roll after six', r.extraRollOnSix, (v) => r.copyWith(extraRollOnSix: v)),
      t('Extra roll after capture', r.extraRollOnCapture, (v) => r.copyWith(extraRollOnCapture: v)),
      t('Extra roll on reaching home', r.extraRollOnFinish, (v) => r.copyWith(extraRollOnFinish: v)),
      t('Three sixes forfeit turn', r.threeSixesForfeit, (v) => r.copyWith(threeSixesForfeit: v)),
      t('Safe squares', r.safeSquaresEnabled, (v) => r.copyWith(safeSquaresEnabled: v)),
      t('Exact roll to finish', r.exactFinish, (v) => r.copyWith(exactFinish: v)),
      t('Own tokens may share a square', r.friendlyStacking, (v) => r.copyWith(friendlyStacking: v)),
      t('Blockades', r.blockades, (v) => r.copyWith(blockades: v)),
    ];
  }
}
