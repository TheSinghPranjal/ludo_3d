import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

import '../../game/rendering/engine/mesh.dart';
import '../domain/character_catalog.dart';

/// Meshes making up one animated character. Body coordinates are relative to
/// the top of the pedestal (y = 0); the eyes mesh is centred on the eyes so it
/// can be scaled for blinking.
class CharacterMeshes {
  const CharacterMeshes({required this.pedestal, required this.body, required this.eyes, required this.eyeY});
  final Mesh pedestal;
  final Mesh body;
  final Mesh eyes;
  final double eyeY;
}

/// Level of detail for procedural meshes.
class Detail {
  const Detail(this.big, this.bigRings, this.small, this.smallRings);
  final int big;
  final int bigRings;
  final int small;
  final int smallRings;

  static const low = Detail(9, 6, 6, 4);
  static const medium = Detail(12, 8, 7, 5);
  static const high = Detail(16, 11, 9, 6);

  /// Smooth silhouettes for a single large character (home screen).
  static const showcase = Detail(32, 22, 22, 14);
}

const double kPedestalHeight = 0.1;

class CharacterBuilder {
  static final Map<String, CharacterMeshes> _cache = {};

  static CharacterMeshes build(CharacterSpec spec, int teamColor, Detail detail) {
    final key = '${spec.id}|$teamColor|${detail.big}';
    return _cache.putIfAbsent(key, () => _build(spec, teamColor, detail));
  }

  static void clearCache() => _cache.clear();

  static int _shade(int argb, double f) {
    int ch(int s) => (((argb >> s) & 0xFF) * f).round().clamp(0, 255);
    return (argb & 0xFF000000) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  static int _mix(int a, int b, double t) {
    int ch(int s) => ((((a >> s) & 0xFF) * (1 - t)) + (((b >> s) & 0xFF) * t)).round();
    return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  static CharacterMeshes _build(CharacterSpec s, int team, Detail d) {
    // ---- Pedestal ----------------------------------------------------------
    final ped = MeshBuilder();
    ped.cylinder(0.33, 0.31, kPedestalHeight * 0.75, _shade(team, 0.82), segments: d.big + 4, capTop: false);
    ped.withTransform(trs(y: kPedestalHeight * 0.75), () {
      ped.cylinder(0.31, 0.27, kPedestalHeight * 0.25, team, segments: d.big + 4, capColor: _mix(team, 0xFFFFFFFF, 0.25));
    });

    // ---- Body --------------------------------------------------------------
    final smooth = identical(d, Detail.showcase);
    final b = MeshBuilder();
    final decals = <MeshSolid, List<MeshSolid>>{};
    final bs = s.bodyScale;
    final isSnowman = s.extras.contains(CharacterExtra.snowmanHat);
    final dark = s.accent;
    const blush = 0xFFF59AA8;
    final headY = isSnowman ? 0.56 : 0.52;
    const headR = 0.2;
    // Chibi proportions: everything on the head is built at the base size and
    // scaled up around the head centre.
    const headScale = 1.15;
    void headGroup(void Function() fn) => b.withTransform(trs(y: headY, sx: headScale, sy: headScale, sz: headScale),
        () => b.withTransform(trs(y: -headY), fn));

    void ell(double x, double y, double z, double rx, double ry, double rz, int c,
        {bool small = false, double rotX = 0, double rotY = 0, double rotZ = 0, int prio = 0}) {
      b.withTransform(trs(x: x, y: y, z: z, rx: rotX, ry: rotY, rz: rotZ), () {
        b.withPriority(prio, () {
          b.ellipsoid(rx, ry, rz, c,
              segments: small ? d.small : d.big, rings: small ? d.smallRings : d.bigRings);
        });
      });
    }

    void cone(double x, double y, double z, double r, double h, int c, {double rotX = 0, double rotZ = 0, double rotY = 0}) {
      b.withTransform(trs(x: x, y: y, z: z, ry: rotY, rx: rotX, rz: rotZ), () {
        b.cylinder(r, 0.0, h, c, segments: d.small + 1, capBottom: true);
      });
    }

    // Tapering tail that curls up and out to one side.
    void tail(double thick) {
      final n = smooth ? 16 : 7;
      for (var i = 0; i < n; i++) {
        final t = i / (n - 1);
        final r = thick * (1 - 0.64 * t);
        final curl = math.pow(t, 1.4).toDouble();
        ell(0.17 * curl, 0.11 + 0.15 * curl, -0.13 - 0.21 * math.sin(t * math.pi / 2), r, r, r * 1.15, s.body, small: true);
      }
    }

    // Feet
    ell(-0.09, 0.035, 0.05, 0.075, 0.045, 0.095, s.limbColor, small: true);
    ell(0.09, 0.035, 0.05, 0.075, 0.045, 0.095, s.limbColor, small: true);

    if (isSnowman) {
      ell(0, 0.18, 0, 0.21, 0.19, 0.2, s.body);
      final torso = b.solids.last;
      // buttons
      for (final y in [0.14, 0.22, 0.30]) {
        ell(0, y, 0.19 - (y - 0.18).abs() * 0.4, 0.022, 0.022, 0.015, dark, small: true, prio: 2);
      }
      decals[torso] = b.solids.sublist(b.solids.length - 3);
      // stick arms
      for (final side in [-1.0, 1.0]) {
        b.withTransform(trs(x: side * 0.18, y: 0.26, z: 0, rz: -side * 1.1), () {
          b.cylinder(0.018, 0.012, 0.2, s.limbColor, segments: 5, capTop: false);
        });
      }
    } else {
      // Body + belly
      ell(0, 0.22 * bs, 0, 0.2 * bs, 0.21 * bs, 0.18 * bs, s.body);
      ell(0, 0.2 * bs, 0.095 * bs, 0.135 * bs, 0.15 * bs, 0.1 * bs, s.belly, prio: 2);
      // Arms
      for (final side in [-1.0, 1.0]) {
        if (s.snout == SnoutStyle.beak) {
          ell(side * 0.2, 0.22, 0.0, 0.04, 0.13, 0.08, s.body, small: true, rotZ: side * 0.35, prio: 3);
        } else {
          ell(side * 0.19 * bs, 0.24 * bs, 0.05, 0.06, 0.1, 0.06, s.limbColor, small: true, rotZ: side * (smooth ? 0.32 : 0.55), prio: 3);
        }
      }
    }

    // Team scarf (clear colour identification even for identical animals).
    b.withTransform(trs(y: headY - headR * 1.0), () {
      b.withPriority(2, () => b.cylinder(0.17, 0.155, 0.055, team, segments: d.big, capTop: false));
    });

    late final MeshSolid headSolid;
    headGroup(() {
    // Head
    ell(0, headY, 0, headR * 1.05, headR * 0.95, headR, s.headColor);
    headSolid = b.solids.last;

    // Cheeks
    if (s.snout != SnoutStyle.beak && s.snout != SnoutStyle.croc && s.snout != SnoutStyle.dino) {
      ell(-0.125, headY - 0.05, 0.14, 0.04, 0.026, 0.022, blush, small: true, prio: 2);
      ell(0.125, headY - 0.05, 0.14, 0.04, 0.026, 0.022, blush, small: true, prio: 2);
      decals[headSolid] = b.solids.sublist(b.solids.length - 2);
    }

    // Ears
    switch (s.ears) {
      case EarStyle.round:
        for (final side in [-1.0, 1.0]) {
          final earColor = s.extras.contains(CharacterExtra.pandaPatches) ? dark : s.headColor;
          ell(side * 0.14, headY + 0.16, -0.02, 0.065, 0.065, 0.04, earColor, small: true);
          ell(side * 0.14, headY + 0.16, 0.012, 0.035, 0.035, 0.02, _mix(earColor, s.belly, s.extras.contains(CharacterExtra.pandaPatches) ? 0.08 : 0.6), small: true, prio: 1);
        }
      case EarStyle.long:
        for (final side in [-1.0, 1.0]) {
          ell(side * 0.08, headY + 0.27, -0.02, 0.05, 0.16, 0.035, s.headColor, rotZ: -side * 0.15, small: true);
          ell(side * 0.08, headY + 0.27, 0.008, 0.028, 0.12, 0.015, s.accent, rotZ: -side * 0.15, small: true, prio: 1);
        }
      case EarStyle.pointy:
        for (final side in [-1.0, 1.0]) {
          cone(side * 0.12, headY + 0.11, -0.01, 0.07, 0.17, s.headColor, rotZ: -side * 0.3);
          cone(side * 0.115, headY + 0.13, 0.02, 0.035, 0.1, s.limbColor, rotZ: -side * 0.3);
        }
      case EarStyle.big:
        for (final side in [-1.0, 1.0]) {
          ell(side * 0.21, headY + 0.01, -0.03, 0.03, 0.16, 0.14, s.headColor, rotY: side * 0.35);
          ell(side * 0.226, headY + 0.01, 0.0, 0.012, 0.11, 0.09, s.accent, rotY: side * 0.35, small: true, prio: 1);
        }
      case EarStyle.side:
        for (final side in [-1.0, 1.0]) {
          ell(side * 0.22, headY + 0.02, 0, 0.03, 0.07, 0.07, s.headColor, small: true);
          ell(side * 0.235, headY + 0.02, 0.01, 0.012, 0.045, 0.045, s.belly, small: true, prio: 1);
        }
      case EarStyle.none:
        break;
    }

    // Snout
    final noseC = 0xFF2A2326;
    switch (s.snout) {
      case SnoutStyle.muzzle:
        if (s.ears == EarStyle.side) {
          ell(0, headY - 0.01, 0.1, 0.15, 0.14, 0.11, s.belly, prio: 1); // monkey face
        }
        ell(0, headY - 0.06, 0.16, 0.085, 0.06, 0.06, s.belly, small: true, prio: 2);
        ell(0, headY - 0.035, 0.215, 0.03, 0.022, 0.02, noseC, small: true, prio: 4);
      case SnoutStyle.fox:
        ell(0, headY - 0.06, 0.16, 0.08, 0.06, 0.12, s.belly, small: true, prio: 2);
        ell(0, headY - 0.045, 0.28, 0.026, 0.022, 0.02, noseC, small: true, prio: 4);
      case SnoutStyle.croc:
        ell(0, headY - 0.07, 0.17, 0.15, 0.065, 0.2, s.body, prio: 1);
        ell(0, headY - 0.1, 0.16, 0.13, 0.025, 0.18, s.belly, small: true, prio: 2);
        for (final side in [-1.0, 1.0]) {
          ell(side * 0.04, headY - 0.02, 0.34, 0.015, 0.012, 0.012, noseC, small: true, prio: 4);
          for (var i = 0; i < 3; i++) {
            cone(side * 0.12, headY - 0.1, 0.12 + i * 0.07, 0.014, 0.035, 0xFFFFFFFF, rotX: math.pi);
          }
        }
      case SnoutStyle.beak:
        b.withTransform(trs(y: headY - 0.04, z: 0.17, rx: math.pi / 2), () {
          b.withPriority(4, () => b.cylinder(0.05, 0.0, 0.12, s.accent, segments: d.small + 1, capBottom: true));
        });
        // white face
        ell(0, headY - 0.02, 0.09, 0.16, 0.14, 0.12, s.belly, prio: 1);
      case SnoutStyle.trunk:
        ell(0, headY - 0.05, 0.17, 0.06, 0.06, 0.07, s.headColor, small: true, prio: 2);
        ell(0, headY - 0.11, 0.22, 0.045, 0.06, 0.045, s.headColor, small: true, prio: 3);
        ell(0, headY - 0.17, 0.25, 0.04, 0.05, 0.04, s.headColor, small: true, prio: 4);
      case SnoutStyle.carrot:
        b.withTransform(trs(y: headY - 0.01, z: 0.18, rx: math.pi / 2), () {
          b.withPriority(4, () => b.cylinder(0.035, 0.0, 0.16, 0xFFF08A24, segments: d.small + 1, capBottom: true));
        });
        // coal mouth
        for (var i = -2; i <= 2; i++) {
          ell(i * 0.035, headY - 0.08 + (i * i) * 0.006, 0.175, 0.013, 0.013, 0.01, dark, small: true, prio: 3);
        }
      case SnoutStyle.dino:
        ell(0, headY - 0.05, 0.13, 0.15, 0.1, 0.13, s.headColor, prio: 1);
        ell(-0.05, headY - 0.02, 0.25, 0.014, 0.012, 0.01, noseC, small: true, prio: 4);
        ell(0.05, headY - 0.02, 0.25, 0.014, 0.012, 0.01, noseC, small: true, prio: 4);
    }

    }); // headGroup

    // Extras
    for (final e in s.extras) {
      switch (e) {
        case CharacterExtra.pandaPatches:
          break; // drawn with the eyes so they stay aligned when blinking
        case CharacterExtra.mane:
          const n = 12;
          headGroup(() {
            for (var i = 0; i < n; i++) {
              final a = 2 * math.pi * i / n;
              ell(math.cos(a) * 0.19, headY + math.sin(a) * 0.18, -0.06, 0.085, 0.085, 0.06, s.accent, small: true);
            }
          });
          // tail tuft
          ell(0, 0.12, -0.24, 0.05, 0.05, 0.05, s.accent, small: true);
        case CharacterExtra.stripes:
          for (final side in [-1.0, 1.0]) {
            for (var i = 0; i < 2; i++) {
              b.withTransform(trs(x: side * 0.205, y: 0.18 + i * 0.09, z: -0.02, ry: side * 0.2), () {
                b.withPriority(2, () => b.box(0.02, 0.025, 0.12, dark));
              });
            }
            headGroup(() => b.withTransform(trs(x: side * 0.06, y: headY + 0.175, z: 0.04, rz: side * 0.5), () {
                  b.withPriority(2, () => b.box(0.025, 0.02, 0.1, dark));
                }));
          }
          // Bands across the arms and brow.
          for (final side in [-1.0, 1.0]) {
            for (final y in [0.2, 0.26]) {
              ell(side * (0.21 + (y - 0.2) * -0.35), y, 0.06, 0.05, 0.011, 0.058, dark, small: true, rotZ: side * 0.32, prio: 4);
            }
          }
          headGroup(() => b.withTransform(
              trs(y: headY + 0.19, z: 0.03), () => b.withPriority(2, () => b.box(0.025, 0.02, 0.12, dark))));
        case CharacterExtra.snowmanHat:
          headGroup(() => b.withTransform(trs(y: headY + 0.15), () {
            b.cylinder(0.17, 0.17, 0.02, dark, segments: d.big, capBottom: true);
            b.withTransform(trs(y: 0.02), () => b.cylinder(0.11, 0.11, 0.16, dark, segments: d.big));
            b.withTransform(
                trs(y: 0.04),
                () => b.withPriority(
                    2, () => b.cylinder(0.112, 0.112, 0.03, 0xFFD9463E, segments: d.big, capTop: false)));
          }));
        case CharacterExtra.spikes:
          // A crest over the crown and down the back, standing on the surface.
          for (var i = 0; i < 5; i++) {
            final a = 0.1 + i * 0.42;
            const r = headR * headScale * 0.93;
            cone(0, headY + math.cos(a) * r, -math.sin(a) * r, 0.05, 0.1, s.accent, rotX: -a);
          }
          for (final (y, z) in const [(0.29, -0.15), (0.2, -0.165)]) {
            cone(0, y, z, 0.045, 0.09, s.accent, rotX: -1.4);
          }
          tail(0.1);
        case CharacterExtra.tusks:
          for (final side in [-1.0, 1.0]) {
            headGroup(() => cone(side * 0.07, headY - 0.1, 0.16, 0.018, 0.08, 0xFFFFFFF0, rotX: 1.2));
          }
        case CharacterExtra.bushyTail:
          ell(0.05, 0.16, -0.22, 0.08, 0.08, 0.14, s.body, rotX: -0.6);
          ell(0.07, 0.24, -0.33, 0.05, 0.05, 0.06, 0xFFFFFFFF, small: true);
        case CharacterExtra.cottonTail:
          ell(0, 0.12, -0.19, 0.06, 0.06, 0.05, 0xFFFFFFFF, small: true);
        case CharacterExtra.curlyTail:
          for (var i = 0; i < 5; i++) {
            final a = i * 0.9;
            ell(0.04 * math.cos(a), 0.1 + i * 0.05, -0.2 - 0.05 * math.sin(a), 0.03, 0.03, 0.03, s.body, small: true);
          }
        case CharacterExtra.scales:
          for (var i = 0; i < 4; i++) {
            ell(0, 0.42 - i * 0.09, -0.16 - i * 0.02, 0.04, 0.025, 0.035, s.accent, small: true);
          }
          tail(0.085);
      }
    }

    // ---- Eyes (separate for blinking) ----------------------------------------
    final eyeY = headY + 0.02 * headScale;
    final eyes = MeshBuilder();
    eyes.push(trs(sx: headScale, sy: headScale, sz: headScale));
    final eyeSpacing = s.snout == SnoutStyle.croc ? 0.085 : 0.075;
    final eyeZ = s.snout == SnoutStyle.croc ? 0.12 : 0.165;
    if (s.extras.contains(CharacterExtra.pandaPatches)) {
      for (final side in [-1.0, 1.0]) {
        eyes.withTransform(trs(x: side * eyeSpacing, y: -0.005, z: eyeZ - 0.012, rz: side * 0.5), () {
          eyes.withPriority(3, () => eyes.ellipsoid(0.058, 0.075, 0.03, dark, segments: d.small, rings: d.smallRings));
        });
      }
    }
    for (final side in [-1.0, 1.0]) {
      eyes.withTransform(trs(x: side * eyeSpacing, z: eyeZ), () {
        eyes.withPriority(4, () => eyes.ellipsoid(0.052, 0.062, 0.028, 0xFFFFFFFF, segments: d.small, rings: d.smallRings));
      });
      eyes.withTransform(trs(x: side * eyeSpacing, y: -0.005, z: eyeZ + 0.016), () {
        eyes.withPriority(6, () => eyes.ellipsoid(0.038, 0.047, 0.019, 0xFF1C1A22, segments: d.small, rings: d.smallRings));
      });
      eyes.withTransform(trs(x: side * eyeSpacing + 0.013, y: 0.016, z: eyeZ + 0.032), () {
        eyes.withPriority(8, () => eyes.ellipsoid(0.015, 0.016, 0.006, 0xFFFFFFFF,
            segments: math.max(6, d.small ~/ 2), rings: math.max(3, d.smallRings ~/ 2)));
      });
      eyes.withTransform(trs(x: side * eyeSpacing - 0.014, y: -0.02, z: eyeZ + 0.03), () {
        eyes.withPriority(8, () => eyes.ellipsoid(0.007, 0.007, 0.004, 0xFFFFFFFF,
            segments: math.max(5, d.small ~/ 2), rings: math.max(3, d.smallRings ~/ 3)));
      });
    }
    eyes.pop();

    if (!identical(d, Detail.low)) {
      // Trim hidden, intersecting geometry so painter's sorting gives clean
      // curves where shapes meet instead of jagged triangle edges.
      // Eyes are decals sunk into the head and face; only raised features
      // such as the muzzle trim them.
      eyes.carve(
        others: [for (final x in b.solids) if (x.priority >= 2) x],
        othersOffset: Vector3(0, -eyeY, 0),
      );
      b.carve(keep: decals);
    }
    return CharacterMeshes(pedestal: ped.build(), body: b.build(), eyes: eyes.build(), eyeY: eyeY);
  }

  /// Glowing selection ring mesh (unlit, translucent).
  static Mesh selectionRing(int color) {
    final m = MeshBuilder();
    final inner = (color & 0x00FFFFFF) | 0xE0000000;
    final outer = (color & 0x00FFFFFF);
    m.annulus(0.36, 0.5, inner, outerColor: outer, segments: 32);
    m.annulus(0.33, 0.37, 0xF0FFFFFF, segments: 32);
    return m.build();
  }

  /// Unit vector helper for orientation.
  static double yawTowards(Vector3 from, Vector3 to) => math.atan2(to.x - from.x, to.z - from.z);
}
