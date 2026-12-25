import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

import '../../customization/domain/board_themes.dart';
import 'engine/mesh.dart';
import 'engine/scene.dart';

/// Builds the miniature world around the board for a [BoardTheme]. All decor
/// stays outside the playable square so it never obstructs play or touch.
class EnvironmentBuilder {
  EnvironmentBuilder(this.theme, {this.density = 1.0, this.seed = 11});

  final BoardTheme theme;
  final double density;
  final int seed;

  /// Distance from origin beyond which decor may be placed (board half size
  /// is ~8.3 world units).
  static const double clearHalfSize = 9.4;

  static int _shade(int argb, double f) {
    int ch(int s) => (((argb >> s) & 0xFF) * f).round().clamp(0, 255);
    return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  ({List<SceneNode> statics, List<SceneNode> clouds}) build() {
    final rnd = math.Random(seed);
    final ground = MeshBuilder();
    // Tessellated shared-vertex ground with soft colour noise, so near-camera
    // triangles are never clipped and there are no coplanar overlaps.
    int lerpColor(int a, int b, double t) {
      int ch(int sh) => ((((a >> sh) & 0xFF) * (1 - t)) + (((b >> sh) & 0xFF) * t)).round();
      return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
    }

    final phase = rnd.nextDouble() * 10;
    ground.surfaceGrid(44, 4, -0.6, (x, z) {
      final n = 0.5 + 0.25 * math.sin(x * 0.21 + phase) * math.cos(z * 0.17 - phase) + 0.25 * math.sin((x + z) * 0.09);
      return lerpColor(theme.ground, theme.groundAlt, n.clamp(0.0, 1.0));
    });
    // Rolling hills on the horizon.
    for (var i = 0; i < 12; i++) {
      final a = i / 12 * 2 * math.pi + rnd.nextDouble() * 0.3;
      final d = 40 + rnd.nextDouble() * 12;
      final rx = 6 + rnd.nextDouble() * 5;
      ground.withTransform(trs(x: math.cos(a) * d, y: -0.6, z: math.sin(a) * d, ry: -a), () {
        ground.ellipsoid(rx, 2 + rnd.nextDouble() * 3, rx * 0.8, theme.kind == EnvironmentKind.desert ? theme.groundAlt : _shade(theme.ground, 0.92),
            segments: 14, rings: 6, thetaMax: math.pi / 2);
      });
    }

    final decor = MeshBuilder();
    final count = (34 * density).round();
    for (var i = 0; i < count; i++) {
      final p = _randomOutside(rnd, clearHalfSize + 0.6, 19);
      _placeDecor(decor, rnd, p.x, p.y, i);
    }
    // Big landmark trees off every corner, so any seat's view is framed.
    if (theme.kind == EnvironmentKind.garden || theme.kind == EnvironmentKind.jungle) {
      for (final (x, z) in const [(-11.4, -11.0), (11.4, -11.0), (11.4, 11.0), (-11.4, 11.0)]) {
        decor.withTransform(trs(x: x, y: -0.6, z: z, sx: 1.9, sy: 1.9, sz: 1.9), () => _roundTree(decor, rnd, 0xFF62B82A));
        for (final (dx, dz) in const [(1.7, 0.9), (-1.2, 1.4), (0.4, -1.6)]) {
          decor.withTransform(trs(x: x + dx, y: -0.55, z: z + dz), () => _bush(decor, 0xFF55AE2A));
          _placeSmall(decor, rnd, x + dx * 1.3, z + dz * 1.4);
        }
      }
    }
    // Small items closer to the board edge (flowers, pebbles).
    for (var i = 0; i < (70 * density).round(); i++) {
      final p = _randomOutside(rnd, clearHalfSize, 12.5);
      _placeSmall(decor, rnd, p.x, p.y);
    }
    if (theme.kind == EnvironmentKind.garden || theme.kind == EnvironmentKind.jungle) _fence(decor);

    final clouds = <SceneNode>[];
    final cloudColor = theme.kind == EnvironmentKind.candy ? 0xFFFFF2FA : 0xFFFFFFFF;
    for (var i = 0; i < (8 * density).ceil(); i++) {
      final cb = MeshBuilder();
      final puffs = 3 + rnd.nextInt(3);
      for (var j = 0; j < puffs; j++) {
        cb.withTransform(trs(x: j * 1.3 - puffs * 0.6, y: rnd.nextDouble() * 0.5, z: rnd.nextDouble() * 0.8), () {
          cb.ellipsoid(1.2 + rnd.nextDouble() * 0.6, 0.8 + rnd.nextDouble() * 0.3, 1.0, cloudColor, segments: 10, rings: 6);
        });
      }
      final a = rnd.nextDouble() * 2 * math.pi;
      final d = 26 + rnd.nextDouble() * 14;
      clouds.add(SceneNode(
        name: 'cloud',
        mesh: cb.build(),
        position: Vector3(math.cos(a) * d, 10 + rnd.nextDouble() * 5, math.sin(a) * d),
        layer: RenderLayer.sky,
      )..userData = rnd.nextDouble() * 0.3 + 0.15);
    }

    return (
      statics: [
        SceneNode(name: 'ground', mesh: ground.build(), layer: RenderLayer.backdrop),
        SceneNode(name: 'decor', mesh: decor.build(), layer: RenderLayer.decor),
      ],
      clouds: clouds,
    );
  }

  Vector2 _randomOutside(math.Random rnd, double minHalf, double maxR) {
    while (true) {
      final x = (rnd.nextDouble() * 2 - 1) * maxR;
      final z = (rnd.nextDouble() * 2 - 1) * maxR;
      if (x.abs() < minHalf && z.abs() < minHalf) continue;
      if (x * x + z * z > maxR * maxR) continue;
      return Vector2(x, z);
    }
  }

  void _fence(MeshBuilder m) {
    const wood = 0xFFCF8A3C;
    const e = 9.6;
    for (final side in [0, 1, 2, 3]) {
      for (var i = -4; i <= 4; i++) {
        if (i == 0) continue; // gaps in the middle of each side
        final t = i * 1.8;
        final (x, z, ry) = switch (side) {
          0 => (t, -e, 0.0),
          1 => (e, t, math.pi / 2),
          2 => (t, e, 0.0),
          _ => (-e, t, math.pi / 2),
        };
        m.withTransform(trs(x: x, y: -0.6, z: z, ry: ry), () {
          m.withTransform(trs(x: -0.8), () => m.box(0.24, 1.5, 0.24, wood, radius: 0.06, topColor: 0xFFEDB468));
          m.withTransform(trs(y: 0.42), () => m.box(1.8, 0.17, 0.1, _shade(wood, 1.08)));
          m.withTransform(trs(y: 0.08), () => m.box(1.8, 0.17, 0.1, _shade(wood, 1.08)));
        });
      }
    }
  }

  void _placeSmall(MeshBuilder m, math.Random rnd, double x, double z) {
    m.withTransform(trs(x: x, y: -0.6, z: z, ry: rnd.nextDouble() * 6), () {
      switch (theme.kind) {
        case EnvironmentKind.garden:
        case EnvironmentKind.jungle:
          const petals = [0xFFFF7FA7, 0xFFFFD84D, 0xFFFFFFFF, 0xFFB58CFF, 0xFFFF9A4D];
          final c = petals[rnd.nextInt(petals.length)];
          m.cylinder(0.035, 0.03, 0.28, 0xFF4E8E3A, segments: 4, capTop: false);
          for (var i = 0; i < 5; i++) {
            final a = i / 5 * 2 * math.pi;
            m.withTransform(trs(x: math.cos(a) * 0.14, y: 0.29, z: math.sin(a) * 0.14), () {
              m.ellipsoid(0.12, 0.04, 0.12, c, segments: 6, rings: 3);
            });
          }
          m.withTransform(trs(y: 0.32), () => m.sphere(0.075, 0xFFFFC83D, segments: 5, rings: 3));
        case EnvironmentKind.snow:
          m.ellipsoid(0.25, 0.12, 0.2, 0xFFFFFFFF, segments: 7, rings: 4, thetaMax: math.pi / 2);
        case EnvironmentKind.desert:
          m.ellipsoid(0.18, 0.12, 0.15, 0xFFB98A5E, segments: 6, rings: 4);
        case EnvironmentKind.candy:
          const cs = [0xFFFF6FA5, 0xFF7FD8F0, 0xFFFFE066, 0xFFA8E07F];
          m.ellipsoid(0.18, 0.18, 0.18, cs[rnd.nextInt(cs.length)], segments: 8, rings: 5, thetaMax: math.pi / 2);
      }
    });
  }

  void _placeDecor(MeshBuilder m, math.Random rnd, double x, double z, int i) {
    final s = 0.8 + rnd.nextDouble() * 0.6;
    m.withTransform(trs(x: x, y: -0.6, z: z, ry: rnd.nextDouble() * 6, sx: s, sy: s, sz: s), () {
      switch (theme.kind) {
        case EnvironmentKind.garden:
          switch (i % 6) {
            case 0 || 1:
              _roundTree(m, rnd, 0xFF62B82A);
            case 2:
              _pine(m, 0xFF2F9A3E, snow: false);
            case 3:
              _rock(m, rnd, 0xFFA3A8AE);
            case 4:
              _mushroom(m);
            default:
              _bush(m, 0xFF55AE2A);
          }
        case EnvironmentKind.snow:
          switch (i % 5) {
            case 0 || 1:
              _pine(m, 0xFF2F6E57, snow: true);
            case 2:
              _rock(m, rnd, 0xFFBFD3E6);
            case 3:
              _iceCrystal(m);
            default:
              _snowmanProp(m);
          }
        case EnvironmentKind.desert:
          switch (i % 5) {
            case 0 || 1:
              _cactus(m);
            case 2:
              _rock(m, rnd, 0xFFC27A4A);
            case 3:
              _pyramid(m);
            default:
              _palm(m);
          }
        case EnvironmentKind.candy:
          switch (i % 4) {
            case 0:
              _lollipop(m, rnd);
            case 1:
              _candyCane(m);
            case 2:
              _cupcake(m, rnd);
            default:
              _roundTree(m, rnd, 0xFFFF9FC8, trunk: 0xFFFFFFFF);
          }
        case EnvironmentKind.jungle:
          switch (i % 5) {
            case 0 || 1:
              _palm(m);
            case 2:
              _roundTree(m, rnd, 0xFF2F7F3A);
            case 3:
              _bigLeaves(m);
            default:
              _rock(m, rnd, 0xFF8A8F86);
          }
      }
    });
  }

  // ---- Props ---------------------------------------------------------------

  void _roundTree(MeshBuilder m, math.Random rnd, int leaf, {int trunk = 0xFF8A5A33}) {
    m.cylinder(0.2, 0.13, 1.2, trunk, segments: 9);
    // Overlapping leaf clumps, lighter toward the top.
    for (final (x, y, z, r, shade) in const [
      (0.0, 1.45, 0.0, 0.72, 0.94),
      (0.52, 1.2, 0.18, 0.46, 0.86),
      (-0.5, 1.22, 0.12, 0.48, 0.9),
      (0.08, 1.18, 0.5, 0.44, 0.96),
      (-0.05, 1.2, -0.5, 0.44, 0.88),
      (-0.22, 1.86, 0.1, 0.46, 1.14),
      (0.3, 1.74, 0.16, 0.42, 1.06),
    ]) {
      m.withTransform(trs(x: x, y: y, z: z), () => m.sphere(r, _shade(leaf, shade), segments: 12, rings: 8));
    }
  }

  void _pine(MeshBuilder m, int leaf, {required bool snow}) {
    m.cylinder(0.12, 0.1, 0.5, 0xFF7A4E2D, segments: 6);
    for (var i = 0; i < 3; i++) {
      m.withTransform(trs(y: 0.4 + i * 0.5), () {
        m.cylinder(0.8 - i * 0.2, 0.0, 0.9, leaf, segments: 8, capBottom: true);
        if (snow) {
          m.withTransform(trs(y: 0.45), () => m.cylinder(0.42 - i * 0.1, 0.0, 0.45, 0xFFFFFFFF, segments: 8, capBottom: true));
        }
      });
    }
  }

  void _rock(MeshBuilder m, math.Random rnd, int c) {
    m.ellipsoid(0.6, 0.38, 0.45, c, segments: 7, rings: 5);
    m.withTransform(trs(x: 0.45, z: 0.2), () => m.ellipsoid(0.3, 0.22, 0.28, _shade(c, 0.9), segments: 6, rings: 4));
  }

  void _bush(MeshBuilder m, int c) {
    m.sphere(0.5, c, segments: 9, rings: 6);
    m.withTransform(trs(x: 0.45, y: -0.1), () => m.sphere(0.38, _shade(c, 1.08), segments: 8, rings: 5));
    m.withTransform(trs(x: -0.4, y: -0.1, z: 0.1), () => m.sphere(0.36, _shade(c, 0.94), segments: 8, rings: 5));
  }

  void _mushroom(MeshBuilder m) {
    m.cylinder(0.14, 0.11, 0.5, 0xFFF6EEDC, segments: 8);
    m.withTransform(trs(y: 0.45), () {
      m.ellipsoid(0.45, 0.32, 0.45, 0xFFE24A3B, segments: 10, rings: 5, thetaMax: math.pi / 2);
      for (var i = 0; i < 5; i++) {
        final a = i / 5 * 2 * math.pi;
        m.withTransform(trs(x: math.cos(a) * 0.25, y: 0.2, z: math.sin(a) * 0.25), () {
          m.sphere(0.06, 0xFFFFFFFF, segments: 5, rings: 3);
        });
      }
    });
  }

  void _iceCrystal(MeshBuilder m) {
    for (var i = 0; i < 3; i++) {
      m.withTransform(trs(x: (i - 1) * 0.3, rz: (i - 1) * 0.3), () {
        m.cylinder(0.18, 0.0, 1.2 - (i - 1).abs() * 0.4, 0xFF9AD4F5, segments: 6, capBottom: true);
      });
    }
  }

  void _snowmanProp(MeshBuilder m) {
    m.withTransform(trs(y: 0.4), () => m.sphere(0.45, 0xFFFFFFFF, segments: 10, rings: 7));
    m.withTransform(trs(y: 1.0), () => m.sphere(0.3, 0xFFFFFFFF, segments: 9, rings: 6));
    m.withTransform(trs(y: 1.0, z: 0.28, rx: math.pi / 2), () => m.cylinder(0.05, 0, 0.2, 0xFFF08A24, segments: 5));
  }

  void _cactus(MeshBuilder m) {
    const g = 0xFF5E9E4A;
    m.cylinder(0.22, 0.2, 1.6, g, segments: 8);
    m.withTransform(trs(y: 1.6), () => m.sphere(0.2, g, segments: 8, rings: 4));
    for (final side in [-1.0, 1.0]) {
      m.withTransform(trs(x: side * 0.3, y: 0.7 + (side > 0 ? 0.2 : 0)), () {
        m.cylinder(0.12, 0.11, 0.55, g, segments: 6);
        m.withTransform(trs(y: 0.55), () => m.sphere(0.11, g, segments: 6, rings: 4));
      });
      m.withTransform(trs(x: side * 0.17, y: 0.7 + (side > 0 ? 0.2 : 0), rz: side * 1.57), () {
        m.cylinder(0.1, 0.1, 0.18, g, segments: 6, capTop: false);
      });
    }
  }

  void _pyramid(MeshBuilder m) {
    m.withTransform(trs(sx: 1.6, sz: 1.6), () => m.cylinder(1.0, 0.0, 1.6, 0xFFD9A962, segments: 4, capBottom: false));
  }

  void _palm(MeshBuilder m) {
    for (var i = 0; i < 5; i++) {
      m.withTransform(trs(x: i * 0.05, y: i * 0.38), () => m.cylinder(0.14 - i * 0.01, 0.12 - i * 0.01, 0.4, 0xFF9C6B3C, segments: 6));
    }
    for (var i = 0; i < 6; i++) {
      final a = i / 6 * 2 * math.pi;
      m.withTransform(trs(x: 0.25 + math.cos(a) * 0.55, y: 1.95, z: math.sin(a) * 0.55, ry: -a, rz: 0.35), () {
        m.ellipsoid(0.7, 0.05, 0.2, 0xFF3D9A45, segments: 8, rings: 4);
      });
    }
  }

  void _bigLeaves(MeshBuilder m) {
    for (var i = 0; i < 5; i++) {
      final a = i / 5 * 2 * math.pi;
      m.withTransform(trs(x: math.cos(a) * 0.4, y: 0.35, z: math.sin(a) * 0.4, ry: -a, rz: 0.6), () {
        m.ellipsoid(0.6, 0.04, 0.25, 0xFF2E8A3E, segments: 8, rings: 4);
      });
    }
  }

  void _lollipop(MeshBuilder m, math.Random rnd) {
    const colors = [0xFFFF5C8A, 0xFF5CC8FF, 0xFFFFD24D, 0xFF8CE06B];
    m.cylinder(0.05, 0.05, 1.4, 0xFFFFFFFF, segments: 6);
    m.withTransform(trs(y: 1.75, rx: math.pi / 2), () {
      m.withTransform(trs(y: -0.08), () => m.cylinder(0.45, 0.45, 0.16, colors[rnd.nextInt(4)], segments: 16, capBottom: true));
    });
  }

  void _candyCane(MeshBuilder m) {
    for (var i = 0; i < 6; i++) {
      m.withTransform(trs(y: i * 0.25), () => m.cylinder(0.1, 0.1, 0.25, i.isEven ? 0xFFE53950 : 0xFFFFFFFF, segments: 8, capTop: i == 5));
    }
    for (var i = 0; i < 5; i++) {
      final a = i / 4 * math.pi;
      m.withTransform(trs(x: 0.25 - math.cos(a) * 0.25, y: 1.5 + math.sin(a) * 0.25), () {
        m.sphere(0.1, i.isEven ? 0xFFE53950 : 0xFFFFFFFF, segments: 7, rings: 5);
      });
    }
  }

  void _cupcake(MeshBuilder m, math.Random rnd) {
    m.cylinder(0.4, 0.5, 0.45, 0xFFF2A65A, segments: 10);
    m.withTransform(trs(y: 0.45), () => m.ellipsoid(0.52, 0.4, 0.52, 0xFFFFD1E6, segments: 10, rings: 6, thetaMax: math.pi / 2));
    m.withTransform(trs(y: 0.9), () => m.sphere(0.12, 0xFFE53950, segments: 7, rings: 5));
  }
}
