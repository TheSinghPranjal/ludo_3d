import 'package:flutter/widgets.dart';

import '../../customization/domain/board_themes.dart';
import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';
import '../domain/rules/rules_engine.dart';
import 'animation/tween_runner.dart';

enum GraphicsQuality { low, medium, high }

/// Everything a renderer needs to build a match scene.
class RenderSetup {
  const RenderSetup({
    required this.seats,
    required this.theme,
    required this.diceSkin,
    this.quality = GraphicsQuality.medium,
    this.viewColor = PlayerColor.red,
    this.animation = const AnimationConfig(),
  });

  final List<PlayerSeat> seats;
  final BoardTheme theme;
  final DiceSkin diceSkin;
  final GraphicsQuality quality;

  /// Seat whose yard is placed at the bottom-left of the screen.
  final PlayerColor viewColor;
  final AnimationConfig animation;
}

/// Hop/land events emitted while a move animates (for sound and haptics).
enum MoveFx { hop, land, capture, home }

/// The game talks to the 3D view only through this interface, so the custom
/// canvas renderer can be swapped for another engine (e.g. a native
/// three.js/Filament/Unity view) without touching rules or game flow.
///
/// Renderers never decide game state: they only visualise states and results
/// produced by [RulesEngine].
abstract class LudoBoardRenderer implements Listenable {
  Future<void> load(RenderSetup setup);

  /// Snap (or smoothly settle) every token to its logical position.
  void syncState(GameState state, {bool animate = false});

  /// Moves the dice into [color]'s yard.
  Future<void> moveDiceTo(PlayerColor color);

  /// Tumbles the dice and lands it showing exactly [value].
  Future<void> rollDice(int value, PlayerColor color);

  /// Animates a committed move cell by cell, captures and home entry.
  Future<void> animateMove(MoveResult result, {void Function(MoveFx fx)? onFx});

  void setSelectableTokens(Set<TokenRef> tokens);

  Future<void> celebrateSix(PlayerColor color);

  /// Cheers for a player who got every token home while the match goes on.
  Future<void> celebratePlace(PlayerColor color);

  Future<void> playVictory(PlayerColor color);

  /// Picking (screen coordinates in logical pixels).
  TokenRef? pickToken(Offset position);
  bool hitDice(Offset position);

  /// Pinch zoom factor (clamped by the renderer).
  double get zoom;
  set zoom(double value);

  /// Space covered by HUD panels, so the board is fitted between them.
  void setViewportInsets(EdgeInsets insets);

  /// Builds the widget that displays this renderer.
  Widget buildView({Key? key, ValueChanged<Offset>? onTap});

  void dispose();
}
