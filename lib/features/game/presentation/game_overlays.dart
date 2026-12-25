import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/audio/audio_service.dart';
import '../../customization/domain/board_themes.dart';
import '../domain/models/game_state.dart';
import '../domain/rules/ludo_rules.dart';
import '../rendering/preview_scene.dart';

class LoadingOverlay extends StatelessWidget {
  const LoadingOverlay({super.key, required this.theme});
  final BoardTheme theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Color(theme.uiAccent),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 140, height: 140, child: Preview3D.dice(diceSkin: DiceSkin.classic)),
          const SizedBox(height: 12),
          Text('Building ${theme.name}…',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        ],
      ),
    );
  }
}

/// Pass & Play privacy screen between human turns.
class HandoverOverlay extends StatelessWidget {
  const HandoverOverlay({super.key, required this.player, required this.onReady});
  final PlayerState player;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) {
    final color = Color(player.color.argb);
    return Material(
      color: color.withValues(alpha: 0.96),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                    width: 180,
                    height: 180,
                    child: Preview3D.character(characterId: player.seat.characterId, teamColor: player.color.argb)),
                const SizedBox(height: 12),
                Text('Pass the device to', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 18)),
                Text(player.seat.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
                const SizedBox(height: 24),
                SizedBox(
                  width: 240,
                  child: BigButton(label: "I'M READY", onPressed: onReady, color: AppColors.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class VictoryOverlay extends StatelessWidget {
  const VictoryOverlay({
    super.key,
    required this.state,
    required this.standings,
    required this.finish,
    required this.onHome,
    required this.onAgain,
    this.homeLabel = 'HOME',
  });

  final GameState state;
  final List<PlayerState> standings;
  final int finish;
  final VoidCallback onHome;
  /// Null hides the button (Wi-Fi matches restart from the room).
  final VoidCallback? onAgain;
  final String homeLabel;

  @override
  Widget build(BuildContext context) {
    final winner = state.playerOf(state.winner!);
    final humanWon = winner.seat.isHuman;
    final title = humanWon ? '${winner.seat.name} wins!' : '${winner.seat.name} wins';
    Color rowInk(int i) => i == 0 ? AppColors.ink : toneInk(AppColors.ink);
    final turns = state.history.isEmpty ? 0 : state.history.last.turn;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(opacity: t.clamp(0, 1), child: Transform.scale(scale: 0.8 + 0.2 * t, child: child)),
      child: Container(
        color: const Color(0xAA16261B),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.sun, fontWeight: FontWeight.w900, fontSize: 36)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 150,
                    width: 150,
                    child: Preview3D.character(characterId: winner.seat.characterId, teamColor: winner.color.argb),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < standings.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      constraints: const BoxConstraints(maxWidth: 420),
                      decoration: BoxDecoration(
                        color: i == 0 ? AppColors.sun : toneSurface(Colors.white),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Text(['1st', '2nd', '3rd', '4th'][i], style: TextStyle(fontWeight: FontWeight.w900, color: rowInk(i))),
                          const SizedBox(width: 10),
                          CharacterAvatar(
                              characterId: standings[i].seat.characterId, color: Color(standings[i].color.argb), size: 32),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(standings[i].seat.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontWeight: FontWeight.w800, color: rowInk(i)))),
                          Text('${standings[i].finishedCount(finish)}/4 home · ${standings[i].captures} caps',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: rowInk(i))),
                        ],
                      ),
                    ),
                  Text('Finished in $turns turns',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Row(
                      children: [
                        Expanded(child: BigButton(label: homeLabel, onPressed: onHome, color: AppColors.ink)),
                        if (onAgain != null) ...[
                          const SizedBox(width: 12),
                          Expanded(child: BigButton(label: 'AGAIN', onPressed: onAgain)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum GameMenuResult { resume, restart, quit }

/// [quitLabel] set means a Wi-Fi match: no restart, the game keeps running.
Future<GameMenuResult?> showGameMenu(BuildContext context, {required LudoRules rules, String? quitLabel}) {
  return showModalBottomSheet<GameMenuResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(quitLabel == null ? 'Paused' : 'Menu', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            const SoundControls(),
            const SizedBox(height: 12),
            Text('Rules in this match', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            for (final line in rules.describe())
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('• $line', style: TextStyle(color: toneInk(AppColors.inkSoft), fontWeight: FontWeight.w600)),
              ),
            const SizedBox(height: 14),
            BigButton(label: 'RESUME', onPressed: () => Navigator.pop(context, GameMenuResult.resume)),
            const SizedBox(height: 10),
            Row(
              children: [
                if (quitLabel == null) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, GameMenuResult.restart),
                      child: const Text('Restart'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, GameMenuResult.quit),
                    child: Text(quitLabel ?? 'Save & quit'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Music, sound effect and vibration controls for the pause menu. Changes
/// apply at once and are saved with the other settings.
class SoundControls extends ConsumerStatefulWidget {
  const SoundControls({super.key});

  @override
  ConsumerState<SoundControls> createState() => _SoundControlsState();
}

class _SoundControlsState extends ConsumerState<SoundControls> {
  static const _defaults = AppSettings();

  // Volumes to go back to when unmuting.
  double _music = _defaults.musicVolume;
  double _sfx = _defaults.sfxVolume;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    if (s.musicVolume > 0) _music = s.musicVolume;
    if (s.sfxVolume > 0) _sfx = s.sfxVolume;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 14, 6),
      decoration: BoxDecoration(color: toneSurface(Colors.white), borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          _VolumeRow(
            label: 'Music',
            on: Icons.music_note_rounded,
            off: Icons.music_off_rounded,
            value: s.musicVolume,
            onToggle: () => n.update((x) => x.copyWith(musicVolume: x.musicVolume > 0 ? 0 : _music)),
            onChanged: (v) => n.update((x) => x.copyWith(musicVolume: v)),
          ),
          _VolumeRow(
            label: 'Sound effects',
            on: Icons.volume_up_rounded,
            off: Icons.volume_off_rounded,
            value: s.sfxVolume,
            onToggle: () => n.update((x) => x.copyWith(sfxVolume: x.sfxVolume > 0 ? 0 : _sfx)),
            onChanged: (v) => n.update((x) => x.copyWith(sfxVolume: v)),
            // Lets the player hear the level they picked.
            onChangeEnd: (_) => ref.read(audioServiceProvider).play(Sfx.click),
          ),
          Row(
            children: [
              SizedBox(width: 48, child: Icon(Icons.vibration_rounded, color: toneInk(AppColors.leaf))),
              const SizedBox(width: 6),
              const Expanded(child: Text('Vibration', style: TextStyle(fontWeight: FontWeight.w800))),
              Switch(
                value: s.vibration,
                activeTrackColor: AppColors.leaf,
                onChanged: (v) => n.update((x) => x.copyWith(vibration: v)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VolumeRow extends StatelessWidget {
  const _VolumeRow({
    required this.label,
    required this.on,
    required this.off,
    required this.value,
    required this.onToggle,
    required this.onChanged,
    this.onChangeEnd,
  });
  final String label;
  final IconData on;
  final IconData off;
  final double value;
  final VoidCallback onToggle;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final muted = value <= 0;
    const bold = TextStyle(fontWeight: FontWeight.w800);
    return Row(
      children: [
        IconButton(
          tooltip: muted ? 'Turn on ${label.toLowerCase()}' : 'Turn off ${label.toLowerCase()}',
          onPressed: onToggle,
          icon: Icon(muted ? off : on, color: toneInk(muted ? AppColors.inkSoft : AppColors.leaf)),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: bold)),
                  Text(muted ? 'Off' : '${(value * 100).round()}%', style: bold),
                ],
              ),
              SizedBox(
                height: 34,
                child: SliderTheme(
                  data: const SliderThemeData(
                    trackHeight: 8,
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    tickMarkShape: RoundSliderTickMarkShape(tickMarkRadius: 0),
                  ),
                  child: Slider(
                    value: value.clamp(0.0, 1.0),
                    divisions: 20,
                    activeColor: AppColors.leaf,
                    inactiveColor: const Color(0xFFD9E2D2),
                    semanticFormatterCallback: (v) => '$label ${(v * 100).round()} percent',
                    onChanged: onChanged,
                    onChangeEnd: onChangeEnd,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
