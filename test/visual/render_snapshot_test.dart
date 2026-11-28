// Renders real frames of the 3D scene off-screen and writes PNGs to
// build/snapshots/ so the 3D output can be inspected without a device.
// Run: flutter test test/visual
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/customization/domain/board_themes.dart';
import 'package:ludo_3d/features/game/domain/board_geometry/classic_board.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/domain/rules/rules_engine.dart';
import 'package:ludo_3d/features/game/rendering/canvas_ludo_renderer.dart';
import 'package:ludo_3d/features/game/rendering/ludo_board_renderer.dart';

Future<void> snapshot(CanvasLudoRenderer r, String name, {Size size = const Size(390, 844), double dpr = 2}) async {
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  canvas.scale(dpr);
  r.paint(canvas, size);
  final img = await rec.endRecording().toImage((size.width * dpr).round(), (size.height * dpr).round());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  final f = File('build/snapshots/$name.png')..createSync(recursive: true);
  f.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  const chars = ['panda', 'fox', 'penguin', 'lion'];
  final themeIds = (Platform.environment['THEMES'] ?? 'garden').split(',');
  for (final themeId in themeIds) {
    testWidgets('render $themeId', (tester) async {
      await tester.runAsync(() async {
        final engine = RulesEngine(ClassicBoardGeometry());
        final seats = [
          for (var i = 0; i < 4; i++)
            PlayerSeat(
                color: PlayerColor.values[i],
                name: 'P$i',
                controller: SeatController.human,
                characterId: (Platform.environment['CHARS'] ?? chars.join(',')).split(',')[i % 4]),
        ];
        var s = engine.newGame(seats, LudoRules.classic);
        s = s.copyWith(players: [
          s.players[0].copyWith(tokens: [5, 5, -1, 20]),
          s.players[1].copyWith(tokens: [3, -1, -1, 56]),
          s.players[2].copyWith(tokens: [-1, 10, 52, -1]),
          s.players[3].copyWith(tokens: [-1, -1, 30, 31]),
        ]);
        final r = CanvasLudoRenderer();
        await r.load(RenderSetup(
            seats: seats,
            theme: BoardThemes.byId(themeId),
            diceSkin: DiceSkin.classic,
            quality: GraphicsQuality.high,
            viewColor: PlayerColor.red));
        r.setViewportInsets(const EdgeInsets.only(top: 130, bottom: 150));
        r.syncState(s);
        r.setSelectableTokens({const TokenRef(PlayerColor.red, 3)});
        r.tick(0.016);
        await snapshot(r, 'board_$themeId');
        r.zoom = 1.6;
        await snapshot(r, 'zoom_$themeId');
        r.dispose();
      });
    });
  }
}
