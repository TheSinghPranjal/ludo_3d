import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/game/rendering/dice_builder.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  test('dice lands showing exactly the engine value, for any yaw', () {
    for (var v = 1; v <= 6; v++) {
      expect(DiceBuilder.topValue(DiceBuilder.faceUp(v)), v, reason: 'faceUp($v)');
      for (var k = 0; k < 8; k++) {
        final yaw = Quaternion.axisAngle(Vector3(0, 1, 0), k * math.pi / 4 + 0.1);
        expect(DiceBuilder.topValue(yaw * DiceBuilder.faceUp(v)), v, reason: 'yaw $k value $v');
      }
    }
  });
}
