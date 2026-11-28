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

void main() {
  testWidgets('frame cost', (tester) async {
    await tester.runAsync(() async {
      final seats = [
        for (final c in PlayerColor.values) PlayerSeat(color: c, name: c.label, controller: SeatController.ai),
      ];
      final s = RulesEngine(ClassicBoardGeometry()).newGame(seats, LudoRules.classic);
      for (final q in GraphicsQuality.values) {
        final r = CanvasLudoRenderer();
        await r.load(RenderSetup(seats: seats, theme: BoardThemes.garden, diceSkin: DiceSkin.classic, quality: q));
        r.syncState(s);
        const size = Size(390, 844);
        final sw = Stopwatch();
        for (var i = 0; i < 31; i++) {
          if (i == 1) sw.start();
          r.tick(0.016);
          final rec = ui.PictureRecorder();
          r.paint(ui.Canvas(rec), size);
          rec.endRecording().dispose();
        }
        sw.stop();
        sw.reset();
        sw.start();
        final rec = ui.PictureRecorder();
        r.zoom = 1.2; // forces static re-record
        r.paint(ui.Canvas(rec), size);
        final staticMs = sw.elapsedMicroseconds / 1000;
        // ignore: avoid_print
        print('$q dynamicFrame=${(staticMs).toStringAsFixed(1)}ms(static rebuild) tris=${r.rasterizer.lastTriangleCount}');
        final sw2 = Stopwatch()..start();
        for (var i = 0; i < 30; i++) {
          r.tick(0.016);
          final rec2 = ui.PictureRecorder();
          r.paint(ui.Canvas(rec2), size);
          rec2.endRecording().dispose();
        }
        // ignore: avoid_print
        print('$q per-frame=${(sw2.elapsedMicroseconds / 30000).toStringAsFixed(2)}ms');
        r.dispose();
      }
    });
  });
}
