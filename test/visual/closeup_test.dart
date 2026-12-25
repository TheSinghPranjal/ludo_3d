import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/characters/domain/character_catalog.dart';
import 'package:ludo_3d/features/characters/rendering/character_builder.dart';
import 'package:ludo_3d/features/game/rendering/engine/camera.dart';
import 'package:ludo_3d/features/game/rendering/engine/rasterizer.dart';
import 'package:ludo_3d/features/game/rendering/engine/scene.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  testWidgets('closeup', (tester) async {
    await tester.runAsync(() async {
      final scene = Scene();
      final m = CharacterBuilder.build(CharacterCatalog.byId(Platform.environment['CHAR'] ?? 'bear'), 0xFF2F9B4F, Detail.high);
      final body = SceneNode(mesh: m.body, position: Vector3(0, kPedestalHeight, 0));
      if (Platform.environment['NOEYES'] == null) body.add(SceneNode(mesh: m.eyes, position: Vector3(0, m.eyeY, 0)));
      scene.root.add(SceneNode(mesh: m.pedestal)..add(body));
      final cam = OrbitCamera(target: Vector3(0, 0.45, 0), elevation: 0.35, distance: 2.2, fovY: 0.6);
      final r = Rasterizer();
      final rec = ui.PictureRecorder();
      r.render(ui.Canvas(rec), const ui.Size(600, 600), scene, cam);
      final img = await rec.endRecording().toImage(600, 600);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      (File('build/snapshots/closeup.png')..createSync(recursive: true)).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
