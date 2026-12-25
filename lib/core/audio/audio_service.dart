import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/app_settings.dart';

enum Sfx {
  diceRoll('dice_roll.wav'),
  diceLand('dice_land.wav'),
  pawnJump('pawn_jump.wav'),
  pawnLand('pawn_land.wav'),
  six('six_rolled.wav'),
  capture('capture.wav'),
  home('token_home.wav'),
  turn('turn_change.wav'),
  click('button_click.wav'),
  victory('victory.wav'),
  defeat('defeat.wav');

  const Sfx(this.file);
  final String file;
}

/// Sound effects + music. Each effect has a small round-robin pool and a
/// minimum retrigger interval so rapid events never pile up into noise.
class AudioService {
  AudioService({this.enabled = true});

  /// Disabled in tests / when the audio plugin is unavailable.
  bool enabled;
  double sfxVolume = 0.85;
  double musicVolume = 0.5;
  bool vibration = true;

  final Map<Sfx, List<AudioPlayer>> _pools = {};
  final Map<Sfx, int> _next = {};
  final Map<Sfx, DateTime> _lastPlayed = {};
  AudioPlayer? _music;
  bool _musicWanted = false;
  bool _startingMusic = false;

  static const _minInterval = Duration(milliseconds: 55);

  void applySettings(AppSettings s) {
    sfxVolume = s.sfxVolume;
    musicVolume = s.musicVolume;
    vibration = s.vibration;
    _music?.setVolume(musicVolume * 0.6).catchError((_) {});
    if (musicVolume <= 0.01) {
      _music?.pause().catchError((_) {});
    } else if (_musicWanted) {
      startMusic();
    }
  }

  Future<void> play(Sfx sfx) async {
    if (!enabled || sfxVolume <= 0.01) return;
    final now = DateTime.now();
    final last = _lastPlayed[sfx];
    if (last != null && now.difference(last) < _minInterval) return;
    _lastPlayed[sfx] = now;
    try {
      final pool = _pools.putIfAbsent(
          sfx, () => [for (var i = 0; i < 3; i++) AudioPlayer()..setReleaseMode(ReleaseMode.stop)]);
      final i = (_next[sfx] ?? 0) % pool.length;
      _next[sfx] = i + 1;
      final p = pool[i];
      await p.stop();
      await p.setVolume(sfxVolume);
      await p.play(AssetSource('audio/${sfx.file}'), mode: PlayerMode.lowLatency);
    } catch (e) {
      if (kDebugMode) debugPrint('audio: $e');
    }
  }

  Future<void> startMusic() async {
    _musicWanted = true;
    // Dragging the volume slider calls this many times in a row.
    if (!enabled || musicVolume <= 0.01 || _startingMusic) return;
    _startingMusic = true;
    try {
      _music ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      await _music!.setVolume(musicVolume * 0.6);
      if (_music!.state != PlayerState.playing) {
        await _music!.play(AssetSource('audio/music_garden.wav'));
      }
      // Settings may have changed while the player was starting.
      await _music!.setVolume(musicVolume * 0.6);
      if (!_musicWanted) {
        await _music!.stop();
      } else if (musicVolume <= 0.01) {
        await _music!.pause();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('music: $e');
    } finally {
      _startingMusic = false;
    }
  }

  Future<void> pauseMusic() async {
    try {
      await _music?.pause();
    } catch (_) {}
  }

  Future<void> resumeMusic() async {
    if (_musicWanted) await startMusic();
  }

  Future<void> stopMusic() async {
    _musicWanted = false;
    try {
      await _music?.stop();
    } catch (_) {}
  }

  /// Haptic feedback for important interactions (respects settings).
  void haptic({bool heavy = false}) {
    if (!enabled || !vibration) return;
    if (heavy) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  Future<void> dispose() async {
    for (final pool in _pools.values) {
      for (final p in pool) {
        await p.dispose();
      }
    }
    await _music?.dispose();
  }
}

/// Turned off in tests, where no audio plugin exists.
final audioEnabledProvider = Provider<bool>((_) => true);

final audioServiceProvider = Provider<AudioService>((ref) {
  final audio = AudioService(enabled: ref.read(audioEnabledProvider));
  audio.applySettings(ref.read(settingsProvider));
  ref.listen(settingsProvider, (_, next) => audio.applySettings(next));
  ref.onDispose(audio.dispose);
  return audio;
});
