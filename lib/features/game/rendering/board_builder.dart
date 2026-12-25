import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

import '../../customization/domain/board_themes.dart';
import '../domain/board_geometry/board_geometry.dart';
import '../domain/board_geometry/classic_board.dart';
import '../domain/models/player_color.dart';
import 'engine/mesh.dart';
import 'engine/scene.dart';

/// Heights of board surfaces (world units).
class BoardHeights {
  static const double tileTop = 0.12;
  static const double baseSlotTop = 0.26;
  static const double homeTop = 0.12;
}

/// Builds the 3D board: a thick slab with rim, individually raised rounded
/// tiles, coloured home lanes, raised base yards with pawn pads, star safe
/// squares and a central finishing structure.
class BoardBuilder {
  BoardBuilder(this.geometry, this.theme);

  final ClassicBoardGeometry geometry;
  final BoardTheme theme;

  static Vector3 toVec(WorldPoint p) => Vector3(p.x, p.y, p.z);

  /// Surface height a token stands on at [cell].
  static double surfaceY(CellId cell) => switch (cell.kind) {
        CellKind.base => BoardHeights.baseSlotTop,
        CellKind.home => BoardHeights.homeTop,
        _ => BoardHeights.tileTop,
      };

  static int _lighten(int argb, double t) {
    int ch(int s) {
      final v = (argb >> s) & 0xFF;
      return (v + (255 - v) * t).round();
    }

    return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  static int _darken(int argb, double f) {
    int ch(int s) => (((argb >> s) & 0xFF) * f).round();
    return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  /// Outline in the winding [MeshBuilder.prism] expects.
  static List<Vector2> _roundedSquare(double half, double r) {
    const steps = 7;
    final c = half - r;
    return [
      for (final (cx, cz, start) in [(c, c, 0.5), (c, -c, 0.0), (-c, -c, -0.5), (-c, c, -1.0)])
        for (var i = 0; i <= steps; i++)
          Vector2(
            cx + r * math.cos((start - 0.5 * i / steps) * math.pi),
            cz + r * math.sin((start - 0.5 * i / steps) * math.pi),
          ),
    ];
  }

  List<SceneNode> build({required int tileSegmentsHint}) {
    final nodes = <SceneNode>[];

    // ---- Slab and rim ---------------------------------------------------------
    // Rounded plates stacked bottom-up; each is its own node so they are drawn
    // in order.
    void plate(String name, double half, double corner, double y, double h, int side, int top) {
      final m = MeshBuilder();
      m.withTransform(trs(y: y), () => m.prism(_roundedSquare(half, corner), h, side, topColor: top));
      nodes.add(SceneNode(name: name, mesh: m.build(), layer: RenderLayer.boardBase));
    }

    final rim = theme.slabRim;
    plate('rim', 8.5, 0.95, -0.6, 0.38, _darken(rim, 0.72), _darken(rim, 0.9));
    plate('rimTop', 8.36, 0.85, -0.22, 0.05, rim, _lighten(rim, 0.14));
    plate('slab', 8.02, 0.65, -0.17, 0.12, _darken(theme.slab, 0.8), _darken(theme.slab, 0.93));
    plate('slabTop', 7.9, 0.58, -0.05, 0.05, _darken(theme.slab, 0.9), theme.slab);

    // ---- Tiles ------------------------------------------------------------------
    // Separate builders are drawn in this order (see Rasterizer.perNodeLayers).
    final yards = MeshBuilder();
    final pads = MeshBuilder();
    final slots = MeshBuilder();
    final tiles = MeshBuilder();
    final markers = MeshBuilder();
    final r = tileSegmentsHint > 0 ? 0.05 : 0.0;
    void tile(GridPoint g, int color, {double h = BoardHeights.tileTop, double size = 0.9}) {
      final w = ClassicBoardGeometry.gridToWorld(g);
      tiles.withTransform(trs(x: w.x, y: h / 2, z: w.z), () {
        tiles.box(size, h, size, _darken(color, 0.86), radius: r, topColor: color);
      });
    }

    final track = geometry.trackGrid;
    for (var i = 0; i < track.length; i++) {
      final owner = geometry.startOwner(i);
      final isStar = geometry.safeTrackIndices.contains(i) && owner == null;
      final color = owner != null ? PlayerColor.values[owner.index].argb : theme.tile;
      tile(track[i], color);
      final w = ClassicBoardGeometry.gridToWorld(track[i]);
      if (isStar) {
        markers.withTransform(trs(x: w.x, y: BoardHeights.tileTop, z: w.z), () {
          markers.prism(MeshBuilder.starOutline(0.33, 0.14), 0.035, _darken(theme.star, 0.85), topColor: theme.star);
        });
      }
      if (owner != null) {
        // A white star on start squares marks them as safe.
        markers.withTransform(trs(x: w.x, y: BoardHeights.tileTop, z: w.z), () {
          markers.prism(MeshBuilder.starOutline(0.28, 0.12), 0.03, 0xFFEDEDED, topColor: 0xFFFFFFFF);
        });
      }
    }

    // Home lanes
    for (final c in PlayerColor.values) {
      for (var i = 0; i < geometry.laneLength; i++) {
        tile(geometry.laneGrid(c, i), _lighten(c.argb, 0.12));
      }
    }

    // Base yards
    for (final c in PlayerColor.values) {
      final centre = ClassicBoardGeometry.gridToWorld(geometry.baseCentre(c));
      yards.withTransform(trs(x: centre.x, y: 0.09, z: centre.z), () {
        yards.box(5.7, 0.18, 5.7, _darken(c.argb, 0.8), radius: 0.12, topColor: c.argb);
      });
      pads.withTransform(trs(x: centre.x, y: 0.2, z: centre.z), () {
        pads.box(4.3, 0.04, 4.3, _darken(theme.tile, 0.9), radius: 0.02, topColor: theme.tile);
      });
      for (var i = 0; i < 4; i++) {
        final p = geometry.getBasePosition(c, i);
        slots.withTransform(trs(x: p.x, y: 0.22, z: p.z), () {
          slots.cylinder(0.44, 0.42, 0.04, _darken(c.argb, 0.85), segments: 20, capColor: _lighten(c.argb, 0.35));
        });
      }
    }

    // Central finishing structure: four coloured triangles and a golden crown.
    final home = MeshBuilder();
    const hgt = BoardHeights.homeTop;
    const e = 1.45;
    final corners = {
      PlayerColor.red: (Vector3(-e, 0, e), Vector3(-e, 0, -e)),
      PlayerColor.green: (Vector3(-e, 0, -e), Vector3(e, 0, -e)),
      PlayerColor.yellow: (Vector3(e, 0, -e), Vector3(e, 0, e)),
      PlayerColor.blue: (Vector3(e, 0, e), Vector3(-e, 0, e)),
    };
    corners.forEach((c, pair) {
      final a = pair.$1, b = pair.$2;
      final top = Vector3(0, hgt, 0);
      final at = a + Vector3(0, hgt, 0), bt = b + Vector3(0, hgt, 0);
      home.triangle(at, bt, top, c.argb, outward: Vector3(0, 1, 0));
      final outward = ((a + b) * 0.5)..normalize();
      home.quad(a, b, bt, at, _darken(c.argb, 0.8), outward: outward);
    });
    final dome = MeshBuilder();
    dome.withTransform(trs(y: hgt), () => _crown(dome));
    for (final (name, b) in [
      ('yards', yards),
      ('pads', pads),
      ('slots', slots),
      ('tiles', tiles),
      ('markers', markers),
      ('home', home),
      ('dome', dome),
    ]) {
      nodes.add(
        SceneNode(name: name, mesh: b.build(), layer: RenderLayer.boardTiles)
          ..emissiveStrength = name == 'dome' ? 0.03 : 0,
      );
    }
    return nodes;
  }

  /// Pale frame matching a yard's coloured border, with a golden rim that
  /// fades outwards. Drawn unlit and pulsed by the renderer.
  static Mesh yardGlow() {
    final m = MeshBuilder();
    void frame(double inner, double outer, double y, int color) {
      final up = Vector3(0, 1, 0);
      for (final s in [-1.0, 1.0]) {
        m.quad(Vector3(-outer, y, s * inner), Vector3(outer, y, s * inner), Vector3(outer, y, s * outer),
            Vector3(-outer, y, s * outer), color, outward: up);
        m.quad(Vector3(s * inner, y, -inner), Vector3(s * inner, y, inner), Vector3(s * outer, y, inner),
            Vector3(s * outer, y, -inner), color, outward: up);
      }
    }

    frame(2.15, 2.72, 0.19, 0x66FFFFFF);
    frame(2.72, 2.86, 0.19, 0xFFFFF3A0);
    frame(2.86, 3.0, 0.15, 0x99FFE03A);
    return m.build();
  }

  /// Golden crown with jewelled points, readable from every side.
  static void _crown(MeshBuilder m) {
    const gold = 0xFFFFD63C, deep = 0xFFF5A50F, points = 8;
    const low = 0.40, high = 0.54;
    // Back-to-front order inside the crown comes from depth sorting: inner
    // walls face the axis, outer walls face out, and culling picks the visible.
    Vector3 at(double turn, double r, double y) {
      final a = turn / points * 2 * math.pi;
      return Vector3(math.cos(a) * r, y, math.sin(a) * r);
    }

    for (var i = 0; i < points; i++) {
      final a = at(i - 0.5, low, 0), b = at(i + 0.5, low, 0);
      final c = at(i + 0.5, low + 0.06, 0.24), d = at(i - 0.5, low + 0.06, 0.24);
      final tip = at(i + 0.0, high, 0.62);
      final out = at(i + 0.0, 1, 0);
      m.quad(a, b, c, d, deep, outward: out);
      m.triangle(d, c, tip, gold, outward: out);
      m.quad(a, b, c, d, 0xFFD98F14, outward: -out);
      m.triangle(d, c, tip, 0xFFF2B428, outward: -out);
      m.withTransform(Matrix4.translation(tip), () => m.sphere(0.07, 0xFFFFE27A, segments: 8, rings: 5));
      final gem = at(i + 0.0, low + 0.045, 0.13);
      m.withPriority(3, () {
        m.withTransform(Matrix4.translation(gem), () {
          m.sphere(0.055, i.isEven ? 0xFFE3242B : 0xFF1470EC, segments: 8, rings: 5);
        });
      });
    }
  }
}
