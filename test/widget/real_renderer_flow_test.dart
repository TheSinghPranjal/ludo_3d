import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/core/audio/audio_service.dart';
import 'package:ludo_3d/features/customization/domain/board_themes.dart';
import 'package:ludo_3d/features/game/application/game_controller.dart';
import 'package:ludo_3d/features/game/application/match_config.dart';
import 'package:ludo_3d/features/game/domain/board_geometry/classic_board.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/dice_roller.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/domain/rules/rules_engine.dart';
import 'package:ludo_3d/features/game/rendering/canvas_ludo_renderer.dart';
import 'package:ludo_3d/features/game/rendering/ludo_board_renderer.dart';

void main() {
  testWidgets('real renderer: six → highlights → tap token on screen → token moves', (tester) async {
    final geometry = ClassicBoardGeometry();
    final engine = RulesEngine(geometry);
    final renderer = CanvasLudoRenderer(geometry: geometry);
    const seats = [
      PlayerSeat(color: PlayerColor.red, name: 'Me', controller: SeatController.human),
      PlayerSeat(color: PlayerColor.yellow, name: 'Bot', controller: SeatController.ai),
    ];
    final c = GameController(
      config: const MatchConfig(mode: MatchMode.vsComputer, seats: seats, rules: LudoRules.classic),
      engine: engine,
      renderer: renderer,
      audio: AudioService(enabled: false),
      dice: ScriptedDiceRoller([6, 4, 2, 2]),
      autoMoveSingleOption: false,
    );
    await tester.pumpWidget(MaterialApp(home: renderer.buildView(onTap: c.onBoardTap)));
    renderer.load(const RenderSetup(seats: seats, theme: BoardThemes.garden, diceSkin: DiceSkin.classic));
    Future<void> frames(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await frames(10);
    expect(renderer.isLoaded, isTrue);
    c.start();
    await frames(60);
    expect(c.canRoll, isTrue);
    c.requestRoll();
    await frames(150);
    expect(c.lastDice, 6);
    expect(c.phase, GamePhase.selectingToken, reason: 'phase ${c.phase}');
    expect(c.canSelect, isTrue);
    expect(renderer.selectableTokens.length, 4);
    final pos = renderer.screenPositionOf(const TokenRef(PlayerColor.red, 1))!;
    await tester.tapAt(pos);
    await frames(120);
    expect(c.state.playerOf(PlayerColor.red).tokens[1], 0);
    c.dispose();
    renderer.dispose();
  });
}
