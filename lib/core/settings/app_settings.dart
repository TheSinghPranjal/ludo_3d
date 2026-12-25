import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/game/domain/rules/ludo_rules.dart';
import '../../features/game/rendering/ludo_board_renderer.dart';

/// Persisted user preferences.
class AppSettings {
  const AppSettings({
    this.musicVolume = 0.5,
    this.sfxVolume = 0.85,
    this.vibration = true,
    this.quality = GraphicsQuality.medium,
    this.animationSpeed = 1.0,
    this.cameraZoom = 1.0,
    this.rulesPreset = RulesPreset.classic,
    this.customRules = LudoRules.classic,
    this.language = 'en',
    this.playerName = 'Player',
    this.characterId = 'panda',
    this.boardThemeId = 'garden',
    this.diceSkinId = 'classic',
    this.passPlayPrivacy = false,
    this.autoMoveSingleOption = true,
    this.analyticsOptIn = false,
    this.themeMode = ThemeMode.system,
  });

  final double musicVolume;
  final double sfxVolume;
  final bool vibration;
  final GraphicsQuality quality;
  final double animationSpeed;
  final double cameraZoom;
  final RulesPreset rulesPreset;
  final LudoRules customRules;
  final String language;
  final String playerName;
  final String characterId;
  final String boardThemeId;
  final String diceSkinId;
  /// Show a "pass the device" screen between Pass & Play turns.
  final bool passPlayPrivacy;

  /// Automatically play the move when only one token can move.
  final bool autoMoveSingleOption;
  final bool analyticsOptIn;

  /// Light, dark, or follow the phone.
  final ThemeMode themeMode;

  LudoRules get rules => LudoRules.forPreset(rulesPreset, custom: customRules);

  AppSettings copyWith({
    double? musicVolume,
    double? sfxVolume,
    bool? vibration,
    GraphicsQuality? quality,
    double? animationSpeed,
    double? cameraZoom,
    RulesPreset? rulesPreset,
    LudoRules? customRules,
    String? language,
    String? playerName,
    String? characterId,
    String? boardThemeId,
    String? diceSkinId,
    bool? passPlayPrivacy,
    bool? autoMoveSingleOption,
    bool? analyticsOptIn,
    ThemeMode? themeMode,
  }) =>
      AppSettings(
        musicVolume: musicVolume ?? this.musicVolume,
        sfxVolume: sfxVolume ?? this.sfxVolume,
        vibration: vibration ?? this.vibration,
        quality: quality ?? this.quality,
        animationSpeed: animationSpeed ?? this.animationSpeed,
        cameraZoom: cameraZoom ?? this.cameraZoom,
        rulesPreset: rulesPreset ?? this.rulesPreset,
        customRules: customRules ?? this.customRules,
        language: language ?? this.language,
        playerName: playerName ?? this.playerName,
        characterId: characterId ?? this.characterId,
        boardThemeId: boardThemeId ?? this.boardThemeId,
        diceSkinId: diceSkinId ?? this.diceSkinId,
        passPlayPrivacy: passPlayPrivacy ?? this.passPlayPrivacy,
        autoMoveSingleOption: autoMoveSingleOption ?? this.autoMoveSingleOption,
        analyticsOptIn: analyticsOptIn ?? this.analyticsOptIn,
        themeMode: themeMode ?? this.themeMode,
      );

  Map<String, dynamic> toJson() => {
        'musicVolume': musicVolume,
        'sfxVolume': sfxVolume,
        'vibration': vibration,
        'quality': quality.name,
        'animationSpeed': animationSpeed,
        'cameraZoom': cameraZoom,
        'rulesPreset': rulesPreset.name,
        'customRules': customRules.toJson(),
        'language': language,
        'playerName': playerName,
        'characterId': characterId,
        'boardThemeId': boardThemeId,
        'diceSkinId': diceSkinId,
        'passPlayHandover': passPlayPrivacy,
        'autoMoveSingleOption': autoMoveSingleOption,
        'analyticsOptIn': analyticsOptIn,
        'themeMode': themeMode.name,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    T pick<T>(String k, T fallback) => j[k] is T ? j[k] as T : fallback;
    return AppSettings(
      musicVolume: pick<num>('musicVolume', d.musicVolume).toDouble(),
      sfxVolume: pick<num>('sfxVolume', d.sfxVolume).toDouble(),
      vibration: pick('vibration', d.vibration),
      quality: GraphicsQuality.values.asNameMap()[j['quality']] ?? d.quality,
      animationSpeed: pick<num>('animationSpeed', d.animationSpeed).toDouble(),
      cameraZoom: pick<num>('cameraZoom', d.cameraZoom).toDouble(),
      rulesPreset: RulesPreset.values.asNameMap()[j['rulesPreset']] ?? d.rulesPreset,
      customRules: j['customRules'] is Map
          ? LudoRules.fromJson(Map<String, dynamic>.from(j['customRules'] as Map))
          : d.customRules,
      language: pick('language', d.language),
      playerName: pick('playerName', d.playerName),
      characterId: pick('characterId', d.characterId),
      boardThemeId: pick('boardThemeId', d.boardThemeId),
      diceSkinId: pick('diceSkinId', d.diceSkinId),
      // Saved under a new key: the old 'passPlayPrivacy' was on by default and
      // stored for everyone, so it does not reflect a choice.
      passPlayPrivacy: pick('passPlayHandover', d.passPlayPrivacy),
      autoMoveSingleOption: pick('autoMoveSingleOption', d.autoMoveSingleOption),
      analyticsOptIn: pick('analyticsOptIn', d.analyticsOptIn),
      themeMode: ThemeMode.values.asNameMap()[j['themeMode']] ?? d.themeMode,
    );
  }
}

/// Lifetime statistics shown on the profile screen.
class PlayerStats {
  const PlayerStats({this.games = 0, this.wins = 0, this.captures = 0, this.sixes = 0, this.tokensHome = 0});
  final int games;
  final int wins;
  final int captures;
  final int sixes;
  final int tokensHome;

  double get winRate => games == 0 ? 0 : wins / games;

  PlayerStats add({bool won = false, int captures = 0, int sixes = 0, int tokensHome = 0}) => PlayerStats(
        games: games + 1,
        wins: wins + (won ? 1 : 0),
        captures: this.captures + captures,
        sixes: this.sixes + sixes,
        tokensHome: this.tokensHome + tokensHome,
      );

  Map<String, dynamic> toJson() =>
      {'games': games, 'wins': wins, 'captures': captures, 'sixes': sixes, 'tokensHome': tokensHome};

  factory PlayerStats.fromJson(Map<String, dynamic> j) {
    int count(String k) => j[k] is num ? (j[k] as num).toInt() : 0;
    return PlayerStats(
        games: count('games'),
        wins: count('wins'),
        captures: count('captures'),
        sixes: count('sixes'),
        tokensHome: count('tokensHome'),
      );
  }
}

/// Thin persistence layer over SharedPreferences.
class LocalStore {
  LocalStore(this._prefs);
  final SharedPreferences? _prefs;

  static const _settingsKey = 'settings.v1';
  static const _statsKey = 'stats.v1';
  static const _savedMatchKey = 'savedMatch.v1';

  Map<String, dynamic>? _readJson(String key) {
    final raw = _prefs?.getString(key);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  AppSettings loadSettings() {
    final j = _readJson(_settingsKey);
    return j == null ? const AppSettings() : AppSettings.fromJson(j);
  }

  Future<void> saveSettings(AppSettings s) async => _prefs?.setString(_settingsKey, jsonEncode(s.toJson()));

  PlayerStats loadStats() {
    final j = _readJson(_statsKey);
    return j == null ? const PlayerStats() : PlayerStats.fromJson(j);
  }

  Future<void> saveStats(PlayerStats s) async => _prefs?.setString(_statsKey, jsonEncode(s.toJson()));

  Map<String, dynamic>? loadSavedMatch() => _readJson(_savedMatchKey);

  Future<void> saveMatch(Map<String, dynamic> json) async => _prefs?.setString(_savedMatchKey, jsonEncode(json));

  Future<void> clearSavedMatch() async => _prefs?.remove(_savedMatchKey);
}

/// Overridden in main() with the real store.
final localStoreProvider = Provider<LocalStore>((ref) => LocalStore(null));

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier(this._store) : super(_store.loadSettings());
  final LocalStore _store;

  void update(AppSettings Function(AppSettings s) change) {
    state = change(state);
    _store.saveSettings(state);
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) => SettingsNotifier(ref.watch(localStoreProvider)));

class StatsNotifier extends StateNotifier<PlayerStats> {
  StatsNotifier(this._store) : super(_store.loadStats());
  final LocalStore _store;

  void record({required bool won, int captures = 0, int sixes = 0, int tokensHome = 0}) {
    state = state.add(won: won, captures: captures, sixes: sixes, tokensHome: tokensHome);
    _store.saveStats(state);
  }
}

final statsProvider =
    StateNotifierProvider<StatsNotifier, PlayerStats>((ref) => StatsNotifier(ref.watch(localStoreProvider)));
