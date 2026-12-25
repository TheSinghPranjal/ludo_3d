import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

import '../../customization/domain/board_themes.dart';
import 'engine/mesh.dart';

/// A real six-sided die: rounded cube with modelled pips.
/// Opposite faces sum to 7; see [_faceRotations] for placement.
class DiceBuilder {
  static Mesh build(DiceSkin skin, {double size = 1}) {
    final m = MeshBuilder();
    final h = size / 2;
    m.box(size, size, size, skin.body, radius: size * 0.17, bottom: true);

    // Pips are flat discs just above the face. They must win the painter's
    // depth sort against the face's large triangles, hence the high priority;
    // discs share the face normal, so hidden faces still cull completely.
    const pipR = 0.09;
    const pipPriority = 10;
    final rim = _darken(skin.pip, 0.72);
    const o = 0.235; // pip offset from face centre; pips stay on the flat part
    final layouts = <int, List<(double, double)>>{
      1: [(0, 0)],
      2: [(-o, -o), (o, o)],
      3: [(-o, -o), (0, 0), (o, o)],
      4: [(-o, -o), (o, -o), (-o, o), (o, o)],
      5: [(-o, -o), (o, -o), (0, 0), (-o, o), (o, o)],
      6: [(-o, -o), (-o, 0), (-o, o), (o, -o), (o, 0), (o, o)],
    };
    final faces = _faceRotations;
    faces.forEach((value, rot) {
      for (final (u, v) in layouts[value]!) {
        final local = rot.clone()..translateByDouble(u * size, h * 1.004, v * size, 1);
        m.withTransform(local, () {
          m.withPriority(pipPriority, () {
            m.disc(pipR * (value == 1 ? 1.35 : 1) * size, skin.pip, rimColor: rim, segments: 18);
          });
        });
      }
    });
    return m.build();
  }

  static int _darken(int argb, double f) {
    int ch(int shift) => (((argb >> shift) & 0xFF) * f).round();
    return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  /// Rotation taking the local +Y face to each value's face. The mesh, the
  /// face normals and [faceUp] are all derived from this single table.
  static final Map<int, Matrix4> _faceRotations = {
    1: Matrix4.identity(),
    6: Matrix4.rotationX(math.pi),
    2: Matrix4.rotationX(math.pi / 2),
    5: Matrix4.rotationX(-math.pi / 2),
    3: Matrix4.rotationZ(-math.pi / 2),
    4: Matrix4.rotationZ(math.pi / 2),
  };

  static final Map<int, Vector3> _faceNormals = {
    for (final e in _faceRotations.entries) e.key: e.value.transformed3(Vector3(0, 1, 0)),
  };

  static final Map<int, Quaternion> _faceUpCache = {};

  /// Orientation that shows [value] on top (before any yaw). Derived through
  /// the same matrix path the renderer uses, so it can never disagree with
  /// [topValue].
  static Quaternion faceUp(int value) {
    if (value < 1 || value > 6) throw ArgumentError.value(value, 'value');
    return _faceUpCache.putIfAbsent(value, () {
      final candidates = [
        Quaternion.identity(),
        Quaternion.axisAngle(Vector3(1, 0, 0), math.pi / 2),
        Quaternion.axisAngle(Vector3(1, 0, 0), -math.pi / 2),
        Quaternion.axisAngle(Vector3(1, 0, 0), math.pi),
        Quaternion.axisAngle(Vector3(0, 0, 1), math.pi / 2),
        Quaternion.axisAngle(Vector3(0, 0, 1), -math.pi / 2),
      ];
      return candidates.firstWhere((q) => topValue(q) == value);
    });
  }

  /// Which face value points up for a given orientation, using
  /// `Matrix4.compose` exactly like the scene graph does.
  static int topValue(Quaternion q) {
    final m = Matrix4.compose(Vector3.zero(), q, Vector3.all(1));
    var best = 1;
    var bestY = -2.0;
    _faceNormals.forEach((v, n) {
      final r = m.transformed3(n.clone());
      if (r.y > bestY) {
        bestY = r.y;
        best = v;
      }
    });
    return best;
  }
}
