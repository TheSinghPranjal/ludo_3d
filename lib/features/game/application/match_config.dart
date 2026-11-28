import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';
import '../domain/rules/ludo_rules.dart';

enum MatchMode { vsComputer, passAndPlay, wifi }

/// Everything needed to start a local match.
class MatchConfig {
  const MatchConfig({
    required this.mode,
    required this.seats,
    required this.rules,
    this.themeId = 'garden',
    this.diceSkinId = 'classic',
  });

  final MatchMode mode;
  final List<PlayerSeat> seats;
  final LudoRules rules;
  final String themeId;
  final String diceSkinId;

  /// Seat the camera is oriented toward (first local human).
  PlayerColor get viewColor =>
      seats.firstWhere((s) => s.isHuman, orElse: () => seats.first).color;

  int get humanCount => seats.where((s) => s.isHuman).length;

  /// Colours used for a given player count on the 4-seat board (2 players sit
  /// opposite each other).
  static List<PlayerColor> colorsFor(int players) => switch (players) {
        2 => const [PlayerColor.red, PlayerColor.yellow],
        3 => const [PlayerColor.red, PlayerColor.green, PlayerColor.yellow],
        _ => PlayerColor.values,
      };

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'seats': [for (final s in seats) s.toJson()],
        'rules': rules.toJson(),
        'themeId': themeId,
        'diceSkinId': diceSkinId,
      };

  factory MatchConfig.fromJson(Map<String, dynamic> j) => MatchConfig(
        mode: MatchMode.values.byName(j['mode'] as String),
        seats: [for (final s in j['seats'] as List) PlayerSeat.fromJson(Map<String, dynamic>.from(s as Map))],
        rules: LudoRules.fromJson(Map<String, dynamic>.from(j['rules'] as Map)),
        themeId: j['themeId'] as String? ?? 'garden',
        diceSkinId: j['diceSkinId'] as String? ?? 'classic',
      );
}
