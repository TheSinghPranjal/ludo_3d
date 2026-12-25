import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_math/vector_math_64.dart';

/// Immutable indexed triangle mesh with per-vertex normals and colours.
/// Back-face culling uses the per-vertex normals, so winding order is not
/// significant; normals must point outward.
class Mesh {
  Mesh({
    required this.positions,
    required this.normals,
    required this.colors,
    required this.indices,
    this.priorities,
  }) {
    _computeBounds();
  }

  final Float32List positions;
  final Float32List normals;
  final Int32List colors; // ARGB
  final Uint32List indices;

  /// Optional per-triangle draw priority. Higher values are drawn on top of
  /// overlapping lower-priority triangles of similar depth (decals such as
  /// eyes, bellies and muzzles on intersecting body shapes).
  final Uint8List? priorities;

  late final Vector3 boundsCenter;
  late final double boundsRadius;

  int get vertexCount => positions.length ~/ 3;
  int get triangleCount => indices.length ~/ 3;

  void _computeBounds() {
    if (positions.isEmpty) {
      boundsCenter = Vector3.zero();
      boundsRadius = 0;
      return;
    }
    var minX = double.infinity, minY = double.infinity, minZ = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity, maxZ = -double.infinity;
    for (var i = 0; i < positions.length; i += 3) {
      minX = math.min(minX, positions[i]);
      maxX = math.max(maxX, positions[i]);
      minY = math.min(minY, positions[i + 1]);
      maxY = math.max(maxY, positions[i + 1]);
      minZ = math.min(minZ, positions[i + 2]);
      maxZ = math.max(maxZ, positions[i + 2]);
    }
    boundsCenter = Vector3((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2);
    var r = 0.0;
    for (var i = 0; i < positions.length; i += 3) {
      final dx = positions[i] - boundsCenter.x;
      final dy = positions[i + 1] - boundsCenter.y;
      final dz = positions[i + 2] - boundsCenter.z;
      r = math.max(r, dx * dx + dy * dy + dz * dz);
    }
    boundsRadius = math.sqrt(r);
  }
}

/// Convex primitive recorded while building, used by [MeshBuilder.carve].
class MeshSolid {
  MeshSolid(this._inverse, this._distance, this._firstTri, this._endTri, this.priority);

  /// Draw priority the solid was added with.
  final int priority;
  final Matrix4 _inverse;

  /// Signed inside/outside value in local space (negative = inside). Solids
  /// are shrunk a touch so trimmed surfaces overlap instead of leaving gaps.
  final double Function(double x, double y, double z) _distance;
  final int _firstTri;
  final int _endTri;

  double _at(double x, double y, double z) {
    final m = _inverse.storage;
    return _distance(
      m[0] * x + m[4] * y + m[8] * z + m[12],
      m[1] * x + m[5] * y + m[9] * z + m[13],
      m[2] * x + m[6] * y + m[10] * z + m[14],
    );
  }
}

/// Builds meshes from primitives. All primitives are added in the current
/// local transform, so complex models (characters, trees) can be composed.
class MeshBuilder {
  final List<double> _pos = [];
  final List<double> _nor = [];
  final List<int> _col = [];
  final List<int> _idx = [];
  final List<int> _prio = [];
  final List<Matrix4> _stack = [Matrix4.identity()];

  /// Ellipsoids and cylinders added so far (see [carve]).
  final List<MeshSolid> solids = [];

  void _solid(int firstTri, double Function(double x, double y, double z) distance) =>
      solids.add(MeshSolid(Matrix4.inverted(_m), distance, firstTri, _prio.length, priority));

  /// Removes the parts of every triangle that lie inside another solid of
  /// this builder (or of [others], shifted by [othersOffset]), splitting
  /// triangles along the intersection. Call once, after adding everything.
  /// [keep] maps a solid to the decals sunk into it that it must not trim.
  void carve({
    List<MeshSolid> others = const [],
    Vector3? othersOffset,
    Map<MeshSolid, List<MeshSolid>> keep = const {},
  }) {
    final off = othersOffset ?? Vector3.zero();
    final srcIdx = List<int>.of(_idx), srcPrio = List<int>.of(_prio);
    _idx.clear();
    _prio.clear();

    int split(int a, int b, double t) {
      for (final list in [_pos, _nor]) {
        for (var k = 0; k < 3; k++) {
          list.add(list[a * 3 + k] + (list[b * 3 + k] - list[a * 3 + k]) * t);
        }
      }
      _col.add(_col[a]);
      return _col.length - 1;
    }

    List<List<int>> clip(List<List<int>> polys, MeshSolid s, Vector3 o) {
      final next = <List<int>>[];
      for (final poly in polys) {
        final d = [for (final v in poly) s._at(_pos[v * 3] - o.x, _pos[v * 3 + 1] - o.y, _pos[v * 3 + 2] - o.z)];
        if (d.every((v) => v >= 0)) {
          next.add(poly);
          continue;
        }
        if (d.every((v) => v < 0)) continue;
        final kept = <int>[];
        for (var i = 0; i < poly.length; i++) {
          final j = (i + 1) % poly.length;
          if (d[i] >= 0) kept.add(poly[i]);
          if ((d[i] >= 0) != (d[j] >= 0)) kept.add(split(poly[i], poly[j], d[i] / (d[i] - d[j])));
        }
        if (kept.length >= 3) next.add(kept);
      }
      return next;
    }

    final zero = Vector3.zero();
    for (var t = 0; t < srcPrio.length; t++) {
      var polys = [srcIdx.sublist(t * 3, t * 3 + 3)];
      for (final s in solids) {
        if (t >= s._firstTri && t < s._endTri) continue;
        if (keep[s]?.any((d) => t >= d._firstTri && t < d._endTri) ?? false) continue;
        polys = clip(polys, s, zero);
      }
      for (final s in others) {
        polys = clip(polys, s, off);
      }
      for (final poly in polys) {
        for (var i = 1; i < poly.length - 1; i++) {
          _idx
            ..add(poly[0])
            ..add(poly[i])
            ..add(poly[i + 1]);
          _prio.add(srcPrio[t]);
        }
      }
    }
  }

  /// Draw priority applied to triangles added from now on.
  int priority = 0;

  /// Runs [body] with a temporary draw priority.
  void withPriority(int p, void Function() body) {
    final old = priority;
    priority = p;
    body();
    priority = old;
  }

  Matrix4 get _m => _stack.last;

  int get vertexCount => _pos.length ~/ 3;

  void push(Matrix4 local) => _stack.add(_m.clone()..multiply(local));

  void pushTranslate(double x, double y, double z) => push(Matrix4.translationValues(x, y, z));

  void pop() {
    if (_stack.length > 1) _stack.removeLast();
  }

  /// Runs [body] inside a temporary transform.
  void withTransform(Matrix4 local, void Function() body) {
    push(local);
    body();
    pop();
  }

  int _vertex(double x, double y, double z, double nx, double ny, double nz, int color) {
    final m = _m.storage;
    final px = m[0] * x + m[4] * y + m[8] * z + m[12];
    final py = m[1] * x + m[5] * y + m[9] * z + m[13];
    final pz = m[2] * x + m[6] * y + m[10] * z + m[14];
    // Normal transform; assumes no shear. Non-uniform scale is handled by
    // dividing by squared scale (inverse-transpose for diagonal scale).
    final sx2 = m[0] * m[0] + m[1] * m[1] + m[2] * m[2];
    final sy2 = m[4] * m[4] + m[5] * m[5] + m[6] * m[6];
    final sz2 = m[8] * m[8] + m[9] * m[9] + m[10] * m[10];
    final ax = nx / sx2, ay = ny / sy2, az = nz / sz2;
    var qx = m[0] * ax + m[4] * ay + m[8] * az;
    var qy = m[1] * ax + m[5] * ay + m[9] * az;
    var qz = m[2] * ax + m[6] * ay + m[10] * az;
    final len = math.sqrt(qx * qx + qy * qy + qz * qz);
    if (len > 1e-9) {
      qx /= len;
      qy /= len;
      qz /= len;
    }
    _pos..add(px)..add(py)..add(pz);
    _nor..add(qx)..add(qy)..add(qz);
    _col.add(color);
    return vertexCount - 1;
  }

  void _tri(int a, int b, int c) {
    _idx
      ..add(a)
      ..add(b)
      ..add(c);
    _prio.add(priority);
  }

  /// Determinant sign of the current transform: mirrored transforms flip winding.
  bool get _mirrored => _m.getRotation().determinant() < 0;

  void _triOriented(int a, int b, int c) => _mirrored ? _tri(a, c, b) : _tri(a, b, c);

  /// Adds a flat quad (a,b,c,d counter-clockwise from outside).
  void quad(Vector3 a, Vector3 b, Vector3 c, Vector3 d, int color, {Vector3? outward}) {
    final n = (b - a).cross(c - a)..normalize();
    if (outward != null && n.dot(outward) < 0) n.negate();
    final ia = _vertex(a.x, a.y, a.z, n.x, n.y, n.z, color);
    final ib = _vertex(b.x, b.y, b.z, n.x, n.y, n.z, color);
    final ic = _vertex(c.x, c.y, c.z, n.x, n.y, n.z, color);
    final id = _vertex(d.x, d.y, d.z, n.x, n.y, n.z, color);
    _triOriented(ia, ib, ic);
    _triOriented(ia, ic, id);
  }

  /// Axis-aligned box centred at origin with optional rounded edges.
  /// [radius] > 0 gives a chamfered/rounded box with smooth bevel normals.
  void box(double w, double h, double d, int color, {double radius = 0, bool bottom = false, int? topColor}) {
    final hx = w / 2, hy = h / 2, hz = d / 2;
    final r = math.min(radius, math.min(hx, math.min(hy, hz)) * 0.95);
    // Face grid coordinates (normalised -1..1 over each face axis).
    List<double> coords(double half) =>
        r <= 0 ? [-half, half] : [-half, -half + r * 0.3, -(half - r), half - r, half - r * 0.3, half];
    final xs = coords(hx), ys = coords(hy), zs = coords(hz);

    void face(Vector3 Function(double u, double v) at, List<double> us, List<double> vs, int c) {
      final base = vertexCount;
      for (final v in vs) {
        for (final u in us) {
          final p = at(u, v);
          final ix = p.x.clamp(-(hx - r), hx - r);
          final iy = p.y.clamp(-(hy - r), hy - r);
          final iz = p.z.clamp(-(hz - r), hz - r);
          var nx = p.x - ix, ny = p.y - iy, nz = p.z - iz;
          final len = math.sqrt(nx * nx + ny * ny + nz * nz);
          double px = p.x, py = p.y, pz = p.z;
          if (r > 0 && len > 1e-9) {
            nx /= len;
            ny /= len;
            nz /= len;
            px = ix + nx * r;
            py = iy + ny * r;
            pz = iz + nz * r;
          } else {
            // Flat face normal from the face direction.
            final fn = at(0, 0)..normalize();
            nx = fn.x.abs() > 0.5 ? fn.x.sign : 0;
            ny = fn.y.abs() > 0.5 ? fn.y.sign : 0;
            nz = fn.z.abs() > 0.5 ? fn.z.sign : 0;
          }
          _vertex(px, py, pz, nx, ny, nz, c);
        }
      }
      final cols = us.length;
      for (var j = 0; j < vs.length - 1; j++) {
        for (var i = 0; i < cols - 1; i++) {
          final a = base + j * cols + i;
          final b = a + 1;
          final c2 = a + cols + 1;
          final d2 = a + cols;
          _triOriented(a, b, c2);
          _triOriented(a, c2, d2);
        }
      }
    }

    final top = topColor ?? color;
    // +Y (u = x, v = -z so that winding is CCW from above)
    face((u, v) => Vector3(u, hy, -v), xs, zs, top);
    if (bottom) face((u, v) => Vector3(u, -hy, v), xs, zs, color);
    // +Z
    face((u, v) => Vector3(u, v, hz), xs, ys, color);
    // -Z
    face((u, v) => Vector3(-u, v, -hz), xs, ys, color);
    // +X
    face((u, v) => Vector3(hx, v, -u), zs, ys, color);
    // -X
    face((u, v) => Vector3(-hx, v, u), zs, ys, color);
  }

  /// Ellipsoid centred at origin (smooth).
  void ellipsoid(double rx, double ry, double rz, int color,
      {int segments = 14, int rings = 10, double thetaMax = math.pi, int? bottomColor}) {
    final firstTri = _prio.length;
    final base = vertexCount;
    for (var j = 0; j <= rings; j++) {
      final theta = thetaMax * j / rings; // 0 at top
      final st = math.sin(theta), ct = math.cos(theta);
      for (var i = 0; i <= segments; i++) {
        final phi = 2 * math.pi * i / segments;
        final sp = math.sin(phi), cp = math.cos(phi);
        final nx = st * cp, ny = ct, nz = st * sp;
        final c = bottomColor != null && ny < -0.2 ? bottomColor : color;
        // Normal of an ellipsoid: (x/rx², y/ry², z/rz²).
        final ex = nx / rx, ey = ny / ry, ez = nz / rz;
        final el = math.sqrt(ex * ex + ey * ey + ez * ez);
        _vertex(rx * nx, ry * ny, rz * nz, ex / el, ey / el, ez / el, c);
      }
    }
    final cols = segments + 1;
    for (var j = 0; j < rings; j++) {
      for (var i = 0; i < segments; i++) {
        final a = base + j * cols + i;
        final b = a + 1;
        final c = a + cols + 1;
        final d = a + cols;
        _triOriented(a, c, b);
        _triOriented(a, d, c);
      }
    }
    if (thetaMax == math.pi) {
      // Facets sag inside the true surface; shrink by that much so trimmed
      // neighbours still meet them.
      final inside = 0.99 * math.cos(math.pi / segments) * math.cos(math.pi / (2 * rings));
      _solid(firstTri, (x, y, z) => math.sqrt(x * x / (rx * rx) + y * y / (ry * ry) + z * z / (rz * rz)) - inside);
    }
  }

  void sphere(double r, int color, {int segments = 14, int rings = 10}) =>
      ellipsoid(r, r, r, color, segments: segments, rings: rings);

  /// Cylinder / truncated cone along +Y from y=0 to y=h.
  void cylinder(double rBottom, double rTop, double h, int color,
      {int segments = 16, bool capTop = true, bool capBottom = false, int? capColor}) {
    final firstTri = _prio.length;
    final base = vertexCount;
    final slope = (rBottom - rTop) / h;
    for (var i = 0; i <= segments; i++) {
      final a = 2 * math.pi * i / segments;
      final c = math.cos(a), s = math.sin(a);
      final nl = math.sqrt(1 + slope * slope);
      _vertex(rBottom * c, 0, rBottom * s, c / nl, slope / nl, s / nl, color);
      _vertex(rTop * c, h, rTop * s, c / nl, slope / nl, s / nl, color);
    }
    for (var i = 0; i < segments; i++) {
      final a = base + i * 2;
      _triOriented(a, a + 1, a + 3);
      _triOriented(a, a + 3, a + 2);
    }
    if (capTop && rTop > 0) _cap(rTop, h, true, capColor ?? color, segments);
    if (capBottom && rBottom > 0) _cap(rBottom, 0, false, capColor ?? color, segments);
    final sag = math.max(rBottom, rTop) * (1 - math.cos(math.pi / segments)) + 0.001;
    _solid(firstTri, (x, y, z) {
      final wall = math.sqrt(x * x + z * z) - (rBottom + (rTop - rBottom) * y / h);
      return math.max(wall, math.max(-y, y - h)) + sag;
    });
  }

  void _cap(double r, double y, bool up, int color, int segments) {
    final ny = up ? 1.0 : -1.0;
    final centre = _vertex(0, y, 0, 0, ny, 0, color);
    final first = vertexCount;
    for (var i = 0; i <= segments; i++) {
      final a = 2 * math.pi * i / segments;
      _vertex(r * math.cos(a), y, r * math.sin(a), 0, ny, 0, color);
    }
    for (var i = 0; i < segments; i++) {
      if (up) {
        _triOriented(centre, first + i + 1, first + i);
      } else {
        _triOriented(centre, first + i, first + i + 1);
      }
    }
  }

  /// Shared-vertex flat grid on the XZ plane (smooth colour variation).
  void surfaceGrid(int n, double cell, double y, int Function(double x, double z) colorAt) {
    final base = vertexCount;
    final half = n * cell / 2;
    for (var j = 0; j <= n; j++) {
      for (var i = 0; i <= n; i++) {
        final x = -half + i * cell, z = -half + j * cell;
        _vertex(x, y, z, 0, 1, 0, colorAt(x, z));
      }
    }
    final cols = n + 1;
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final a = base + j * cols + i;
        _tri(a, a + cols, a + cols + 1);
        _tri(a, a + cols + 1, a + 1);
      }
    }
  }

  /// Flat ring on the XZ plane at y (facing up).
  void annulus(double rInner, double rOuter, int color, {double y = 0, int segments = 28, int? outerColor}) {
    final base = vertexCount;
    for (var i = 0; i <= segments; i++) {
      final a = 2 * math.pi * i / segments;
      final c = math.cos(a), s = math.sin(a);
      _vertex(rInner * c, y, rInner * s, 0, 1, 0, color);
      _vertex(rOuter * c, y, rOuter * s, 0, 1, 0, outerColor ?? color);
    }
    for (var i = 0; i < segments; i++) {
      final a = base + i * 2;
      _triOriented(a, a + 3, a + 1);
      _triOriented(a, a + 2, a + 3);
    }
  }

  /// Flat disc facing up with optional different rim colour (for soft blobs).
  void disc(double r, int centreColor, {int? rimColor, double y = 0, int segments = 24}) {
    final centre = _vertex(0, y, 0, 0, 1, 0, centreColor);
    final first = vertexCount;
    for (var i = 0; i <= segments; i++) {
      final a = 2 * math.pi * i / segments;
      _vertex(r * math.cos(a), y, r * math.sin(a), 0, 1, 0, rimColor ?? centreColor);
    }
    for (var i = 0; i < segments; i++) {
      _triOriented(centre, first + i + 1, first + i);
    }
  }

  /// Extrudes a star-shaped polygon (points in XZ, CCW seen from above).
  void prism(List<Vector2> outline, double h, int color, {int? topColor}) {
    // Sides
    for (var i = 0; i < outline.length; i++) {
      final a = outline[i], b = outline[(i + 1) % outline.length];
      quad(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y), color);
    }
    // Top fan from centroid
    var cx = 0.0, cz = 0.0;
    for (final p in outline) {
      cx += p.x;
      cz += p.y;
    }
    cx /= outline.length;
    cz /= outline.length;
    final tc = topColor ?? color;
    final centre = _vertex(cx, h, cz, 0, 1, 0, tc);
    final first = vertexCount;
    for (final p in outline) {
      _vertex(p.x, h, p.y, 0, 1, 0, tc);
    }
    for (var i = 0; i < outline.length; i++) {
      _triOriented(centre, first + (i + 1) % outline.length, first + i);
    }
  }

  /// Five-pointed star outline.
  static List<Vector2> starOutline(double outer, double inner, {int points = 5}) => [
        for (var i = 0; i < points * 2; i++)
          Vector2(
            (i.isEven ? outer : inner) * math.cos(-math.pi / 2 - i * math.pi / points),
            (i.isEven ? outer : inner) * math.sin(-math.pi / 2 - i * math.pi / points),
          ),
      ];

  /// Raw triangle with a shared flat normal.
  void triangle(Vector3 a, Vector3 b, Vector3 c, int color, {Vector3? outward}) {
    final n = (b - a).cross(c - a)..normalize();
    if (outward != null && n.dot(outward) < 0) n.negate();
    final ia = _vertex(a.x, a.y, a.z, n.x, n.y, n.z, color);
    final ib = _vertex(b.x, b.y, b.z, n.x, n.y, n.z, color);
    final ic = _vertex(c.x, c.y, c.z, n.x, n.y, n.z, color);
    _triOriented(ia, ib, ic);
  }

  Mesh build() => Mesh(
        positions: Float32List.fromList(_pos),
        normals: Float32List.fromList(_nor),
        colors: Int32List.fromList(_col),
        indices: Uint32List.fromList(_idx),
        priorities: _prio.any((p) => p != 0) ? Uint8List.fromList(_prio) : null,
      );
}

/// Helpers to build local transforms concisely.
Matrix4 trs({
  double x = 0,
  double y = 0,
  double z = 0,
  double rx = 0,
  double ry = 0,
  double rz = 0,
  double sx = 1,
  double sy = 1,
  double sz = 1,
}) {
  final m = Matrix4.translationValues(x, y, z);
  if (ry != 0) m.rotateY(ry);
  if (rx != 0) m.rotateX(rx);
  if (rz != 0) m.rotateZ(rz);
  if (sx != 1 || sy != 1 || sz != 1) m.scaleByDouble(sx, sy, sz, 1);
  return m;
}
