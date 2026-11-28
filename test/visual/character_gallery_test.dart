// Close-up render of all 12 procedural characters → build/snapshots/characters.png
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/characters/domain/character_catalog.dart';
import 'package:ludo_3d/features/characters/rendering/character_builder.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/rendering/dice_builder.dart';
import 'package:ludo_3d/features/customization/domain/board_themes.dart';
import 'package:ludo_3d/features/game/rendering/engine/camera.dart';
import 'package:ludo_3d/features/game/rendering/engine/mesh.dart';
import 'package:ludo_3d/features/game/rendering/engine/rasterizer.dart';
import 'package:ludo_3d/features/game/rendering/engine/scene.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  testWidgets('character gallery', (tester) async {
    await tester.runAsync(() async {
      final scene = Scene();
      final floor = MeshBuilder()..box(8, 0.1, 6.5, 0xFFE8F0E0);
      scene.root.add(SceneNode(mesh: floor.build(), layer: RenderLayer.backdrop, position: Vector3(0, -0.05, 0.4)));
      final all = CharacterCatalog.all;
      for (var i = 0; i < all.length; i++) {
        final m = CharacterBuilder.build(all[i], PlayerColor.values[i % 4].argb, Detail.high);
        final node = SceneNode(mesh: m.pedestal, position: Vector3((i % 4) * 1.6 - 2.4, 0, (i ~/ 4) * 1.6 - 1.2));
        node.scale.setValues(1.5, 1.5, 1.5);
        node.add(SceneNode(mesh: m.body, position: Vector3(0, kPedestalHeight, 0))
          ..add(SceneNode(mesh: m.eyes, position: Vector3(0, m.eyeY, 0))));
        scene.root.add(node);
      }
      for (var v = 1; v <= 6; v++) {
        scene.root.add(SceneNode(
          mesh: DiceBuilder.build(DiceSkin.all[v - 1], size: 0.6),
          position: Vector3((v - 1) * 1.0 - 2.5, 0.3, 3.4),
          rotation: Quaternion.axisAngle(Vector3(0, 1, 0), 0.5) * DiceBuilder.faceUp(v),
        ));
      }
      final cam = OrbitCamera(target: Vector3(0, 0.4, 0.6), elevation: 0.55, distance: 10.5, fovY: 0.7);
      final r = Rasterizer();
      const size = ui.Size(800, 800);
      final rec = ui.PictureRecorder();
      r.render(ui.Canvas(rec), size, scene, cam);
      final img = await rec.endRecording().toImage(800, 800);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/snapshots/characters.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
      expect(math.max(1, r.lastTriangleCount), greaterThan(1000));
    });
  });
}
