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

  List<SceneNode> build({required int tileSegmentsHint}) {
    final nodes = <SceneNode>[];

    // ---- Slab and rim ---------------------------------------------------------
    final slab = MeshBuilder();
    slab.withTransform(trs(y: -0.42), () => slab.box(16.6, 0.36, 16.6, theme.slabRim, radius: 0.16));
    slab.withTransform(trs(y: -0.2), () {
      slab.box(15.9, 0.4, 15.9, _darken(theme.slab, 0.9), radius: 0.12, topColor: theme.slab);
    });
    nodes.add(SceneNode(name: 'slab', mesh: slab.build(), layer: RenderLayer.boardBase));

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

    // Central finishing structure: four coloured triangles and a golden dome.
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
    dome.withTransform(trs(y: hgt), () {
      dome.ellipsoid(0.36, 0.3, 0.36, 0xFFF2C14E, segments: 16, rings: 8, thetaMax: 1.57);
    });
    dome.withTransform(trs(y: hgt + 0.3), () {
      dome.prism(MeshBuilder.starOutline(0.16, 0.07), 0.05, 0xFFE0A030, topColor: 0xFFFFE08A);
    });
    for (final (name, b) in [
      ('yards', yards),
      ('pads', pads),
      ('slots', slots),
      ('tiles', tiles),
      ('markers', markers),
      ('home', home),
      ('dome', dome),
    ]) {
      nodes.add(SceneNode(name: name, mesh: b.build(), layer: RenderLayer.boardTiles));
    }
    return nodes;
  }
}
