// Top-down render of the die showing each value → build/snapshots/dice_faces.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/customization/domain/board_themes.dart';
import 'package:ludo_3d/features/game/rendering/dice_builder.dart';
import 'package:ludo_3d/features/game/rendering/engine/camera.dart';
import 'package:ludo_3d/features/game/rendering/engine/rasterizer.dart';
import 'package:ludo_3d/features/game/rendering/engine/scene.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  testWidgets('dice faces', (tester) async {
    await tester.runAsync(() async {
      final scene = Scene();
      final mesh = DiceBuilder.build(DiceSkin.classic);
      for (var v = 1; v <= 6; v++) {
        scene.root.add(SceneNode(mesh: mesh, position: Vector3((v - 3.5) * 1.5, 0, 0), rotation: DiceBuilder.faceUp(v)));
      }
      final cam = OrbitCamera(elevation: 1.5707, distance: 14, fovY: 0.7);
      final r = Rasterizer();
      final rec = ui.PictureRecorder();
      r.render(ui.Canvas(rec), const ui.Size(900, 220), scene, cam);
      final img = await rec.endRecording().toImage(900, 220);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      (File('build/snapshots/dice_faces.png')..createSync(recursive: true)).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
