import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:vector_math/vector_math_64.dart';

import 'camera.dart';
import 'scene.dart';

/// Software 3D pipeline on top of Flutter's GPU-accelerated
/// `Canvas.drawVertices`: transforms meshes, lights each vertex
/// (directional sun + hemisphere + ambient + fog), back-face culls with the
/// vertex normals, depth-sorts triangles per layer (painter's algorithm) and
/// submits one batched draw call per layer.
///
/// Static layers (ground, board, decor) are recorded into a [ui.Picture] and
/// only re-rasterised when the camera, viewport or static content changes.
class Rasterizer {
  final _TriangleBatch _batch = _TriangleBatch();
  Float32List _sx = Float32List(0);
  Float32List _sy = Float32List(0);
  Float32List _sw = Float32List(0);
  Int32List _sc = Int32List(0);

  ui.Picture? _staticPicture;
  String _staticKey = '';

  /// Number of triangles drawn in the last frame (for diagnostics).
  int lastTriangleCount = 0;

  static const staticLayers = {
    RenderLayer.backdrop,
    RenderLayer.boardBase,
    RenderLayer.boardTiles,
    RenderLayer.decor,
  };

  void dispose() {
    _staticPicture?.dispose();
    _staticPicture = null;
    _staticImage?.dispose();
    _staticImage = null;
  }

  /// Device pixel ratio used when baking the static layers into an image.
  double pixelRatio = 1;

  ui.Image? _staticImage;

  void render(ui.Canvas canvas, ui.Size size, Scene scene, OrbitCamera camera) {
    camera.update(size);
    final key = '${camera.version}|${scene.staticVersion}|$size|$pixelRatio';
    if (key != _staticKey || (_staticPicture == null && _staticImage == null)) {
      _staticPicture?.dispose();
      _staticImage?.dispose();
      _staticPicture = null;
      _staticImage = null;
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      if (bakeStatic) c.scale(pixelRatio);
      _drawSky(c, size, scene.lighting);
      var tris = 0;
      for (final layer in RenderLayer.values) {
        if (!staticLayers.contains(layer)) continue;
        tris += _drawLayer(c, scene, camera, layer);
      }
      _staticTriangles = tris;
      final picture = rec.endRecording();
      if (bakeStatic) {
        // Rasterise once into a GPU texture: each frame then blits one image
        // instead of re-submitting tens of thousands of static triangles.
        _staticImage = picture.toImageSync(
          math.max(1, (size.width * pixelRatio).round()),
          math.max(1, (size.height * pixelRatio).round()),
        );
        picture.dispose();
      } else {
        _staticPicture = picture;
      }
      _staticKey = key;
    }
    final img = _staticImage;
    if (img != null) {
      canvas.drawImageRect(
        img,
        ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        ui.Offset.zero & size,
        _imagePaint,
      );
    } else {
      canvas.drawPicture(_staticPicture!);
    }

    var dyn = 0;
    dyn += _drawLayer(canvas, scene, camera, RenderLayer.sky);
    _drawShadows(canvas, scene, camera);
    dyn += _drawLayer(canvas, scene, camera, RenderLayer.actors);
    dyn += _drawLayer(canvas, scene, camera, RenderLayer.overlay);
    lastTriangleCount = _staticTriangles + dyn;
  }

  /// Bake static layers into an image (on by default in the app; tests that
  /// record pictures off-screen may turn it off).
  bool bakeStatic = true;
  static final ui.Paint _imagePaint = ui.Paint()..filterQuality = ui.FilterQuality.low;

  int _staticTriangles = 0;

  void _drawSky(ui.Canvas c, ui.Size size, SceneLighting l) {
    final rect = ui.Offset.zero & size;
    c.drawRect(
      rect,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          [ui.Color(l.skyTop), ui.Color(l.skyBottom), ui.Color(l.fogColor)],
          [0, 0.45, 1],
        ),
    );
  }

  // ---------------------------------------------------------------------------

  /// Layers whose nodes are stacked in a known order (board pieces resting
  /// on each other): each node is depth-sorted on its own and nodes are drawn
  /// in scene order, avoiding painter errors between large coplanar faces.
  static const perNodeLayers = {RenderLayer.boardBase, RenderLayer.boardTiles};

  ui.Canvas? _perNodeCanvas;
  int _perNodeCount = 0;

  int _drawLayer(ui.Canvas canvas, Scene scene, OrbitCamera camera, RenderLayer layer) {
    _batch.reset();
    if (perNodeLayers.contains(layer)) {
      _perNodeCanvas = canvas;
      _perNodeCount = 0;
      _collect(scene.root, Matrix4.identity(), 1, scene, camera, layer, true);
      _perNodeCanvas = null;
      return _perNodeCount;
    }
    _collect(scene.root, Matrix4.identity(), 1, scene, camera, layer, true);
    if (_batch.count == 0) return 0;
    _batch.flush(canvas);
    return _batch.count;
  }

  void _collect(
      SceneNode node, Matrix4 parentWorld, double parentOpacity, Scene scene, OrbitCamera cam, RenderLayer layer, bool visible) {
    if (!node.visible || !visible) return;
    final world = parentWorld.clone()..multiply(node.localMatrix);
    final opacity = parentOpacity * node.opacity;
    if (opacity <= 0.01) return;
    final mesh = node.mesh;
    if (mesh != null && node.layer == layer) {
      _emitMesh(node, world, opacity, scene.lighting, cam);
      final c = _perNodeCanvas;
      if (c != null) {
        _perNodeCount += _batch.count;
        _batch.flush(c);
        _batch.reset();
      }
    }
    for (final c in node.children) {
      _collect(c, world, opacity, scene, cam, layer, true);
    }
  }

  void _ensureScratch(int n) {
    if (_sx.length >= n) return;
    final cap = math.max(n, _sx.length * 2);
    _sx = Float32List(cap);
    _sy = Float32List(cap);
    _sw = Float32List(cap);
    _sc = Int32List(cap);
  }

  void _emitMesh(SceneNode node, Matrix4 world, double opacity, SceneLighting l, OrbitCamera cam) {
    final mesh = node.mesh!;
    final m = world.storage;

    // Quick frustum reject using bounding sphere.
    final bc = mesh.boundsCenter;
    final cx = m[0] * bc.x + m[4] * bc.y + m[8] * bc.z + m[12];
    final cy = m[1] * bc.x + m[5] * bc.y + m[9] * bc.z + m[13];
    final cz = m[2] * bc.x + m[6] * bc.y + m[10] * bc.z + m[14];
    final vp = cam.viewProjection.storage;
    final scaleMax = math.sqrt(math.max(m[0] * m[0] + m[1] * m[1] + m[2] * m[2],
        math.max(m[4] * m[4] + m[5] * m[5] + m[6] * m[6], m[8] * m[8] + m[9] * m[9] + m[10] * m[10])));
    final radius = mesh.boundsRadius * scaleMax;
    final cw = vp[3] * cx + vp[7] * cy + vp[11] * cz + vp[15];
    if (cw + radius < cam.near) return;

    final n = mesh.vertexCount;
    _ensureScratch(n);
    final pos = mesh.positions, nor = mesh.normals, col = mesh.colors;

    // Inverse-transpose approximation for normals (TRS, no shear).
    final sx2 = m[0] * m[0] + m[1] * m[1] + m[2] * m[2];
    final sy2 = m[4] * m[4] + m[5] * m[5] + m[6] * m[6];
    final sz2 = m[8] * m[8] + m[9] * m[9] + m[10] * m[10];

    final sun = l.sunDirection;
    final sunR = ((l.sunColor >> 16) & 0xFF) / 255.0;
    final sunG = ((l.sunColor >> 8) & 0xFF) / 255.0;
    final sunB = (l.sunColor & 0xFF) / 255.0;
    final hsR = ((l.hemiSky >> 16) & 0xFF) / 255.0, hsG = ((l.hemiSky >> 8) & 0xFF) / 255.0, hsB = (l.hemiSky & 0xFF) / 255.0;
    final hgR = ((l.hemiGround >> 16) & 0xFF) / 255.0,
        hgG = ((l.hemiGround >> 8) & 0xFF) / 255.0,
        hgB = (l.hemiGround & 0xFF) / 255.0;
    final fogR = (l.fogColor >> 16) & 0xFF, fogG = (l.fogColor >> 8) & 0xFF, fogB = l.fogColor & 0xFF;
    final emR = ((node.emissive >> 16) & 0xFF) * node.emissiveStrength;
    final emG = ((node.emissive >> 8) & 0xFF) * node.emissiveStrength;
    final emB = (node.emissive & 0xFF) * node.emissiveStrength;
    final w = cam.viewport.width, h = cam.viewport.height;
    final eye = cam.eye;
    final fogSpan = math.max(1e-3, l.fogEnd - l.fogStart);

    // World-space normals kept for culling.
    final wn = _batch.normalScratch(n * 3);
    final wp = _batch.posScratch(n * 3);

    for (var i = 0; i < n; i++) {
      final i3 = i * 3;
      final x = pos[i3], y = pos[i3 + 1], z = pos[i3 + 2];
      final px = m[0] * x + m[4] * y + m[8] * z + m[12];
      final py = m[1] * x + m[5] * y + m[9] * z + m[13];
      final pz = m[2] * x + m[6] * y + m[10] * z + m[14];
      wp[i3] = px;
      wp[i3 + 1] = py;
      wp[i3 + 2] = pz;

      final ax = nor[i3] / sx2, ay = nor[i3 + 1] / sy2, az = nor[i3 + 2] / sz2;
      var nx = m[0] * ax + m[4] * ay + m[8] * az;
      var ny = m[1] * ax + m[5] * ay + m[9] * az;
      var nz = m[2] * ax + m[6] * ay + m[10] * az;
      final nl = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (nl > 1e-9) {
        nx /= nl;
        ny /= nl;
        nz /= nl;
      }
      wn[i3] = nx;
      wn[i3 + 1] = ny;
      wn[i3 + 2] = nz;

      final clipW = vp[3] * px + vp[7] * py + vp[11] * pz + vp[15];
      final clipX = vp[0] * px + vp[4] * py + vp[8] * pz + vp[12];
      final clipY = vp[1] * px + vp[5] * py + vp[9] * pz + vp[13];
      _sw[i] = clipW;
      if (clipW > 1e-4) {
        _sx[i] = (clipX / clipW + 1) * 0.5 * w;
        _sy[i] = (1 - clipY / clipW) * 0.5 * h;
      }

      final c = col[i];
      final a = (((c >> 24) & 0xFF) * opacity).round().clamp(0, 255);
      double r = ((c >> 16) & 0xFF).toDouble(), g = ((c >> 8) & 0xFF).toDouble(), b = (c & 0xFF).toDouble();
      if (!node.unlit) {
        final d = math.max(0.0, nx * sun.x + ny * sun.y + nz * sun.z) * l.diffuse;
        final hemi = ny * 0.5 + 0.5;
        final amb = l.ambient;
        final lr = amb * (hgR + (hsR - hgR) * hemi) + d * sunR;
        final lg = amb * (hgG + (hsG - hgG) * hemi) + d * sunG;
        final lb = amb * (hgB + (hsB - hgB) * hemi) + d * sunB;
        // Soft rim light toward the camera edges for a toy-like look.
        final vx = eye.x - px, vy = eye.y - py, vz = eye.z - pz;
        final vl = math.sqrt(vx * vx + vy * vy + vz * vz);
        final facing = (nx * vx + ny * vy + nz * vz) / vl;
        final rim = math.pow(1 - facing.clamp(0.0, 1.0), 3) * 0.18;
        r = r * lr + 255 * rim;
        g = g * lg + 255 * rim;
        b = b * lb + 255 * rim;
        // Fog by distance.
        final f = ((clipW - l.fogStart) / fogSpan).clamp(0.0, 1.0) * l.fogMax;
        r += (fogR - r) * f;
        g += (fogG - g) * f;
        b += (fogB - b) * f;
      }
      r += emR;
      g += emG;
      b += emB;
      _sc[i] = (a << 24) |
          (r.round().clamp(0, 255) << 16) |
          (g.round().clamp(0, 255) << 8) |
          b.round().clamp(0, 255);
    }

    final idx = mesh.indices;
    final prio = mesh.priorities;
    final biasUnit = 0.035 * scaleMax;
    final nearW = cam.near;
    for (var t = 0; t < idx.length; t += 3) {
      final a = idx[t], b = idx[t + 1], c = idx[t + 2];
      if (_sw[a] < nearW || _sw[b] < nearW || _sw[c] < nearW) continue;
      if (!node.doubleSided) {
        final a3 = a * 3, b3 = b * 3, c3 = c * 3;
        final fnx = wn[a3] + wn[b3] + wn[c3];
        final fny = wn[a3 + 1] + wn[b3 + 1] + wn[c3 + 1];
        final fnz = wn[a3 + 2] + wn[b3 + 2] + wn[c3 + 2];
        final mx = (wp[a3] + wp[b3] + wp[c3]) / 3;
        final my = (wp[a3 + 1] + wp[b3 + 1] + wp[c3 + 1]) / 3;
        final mz = (wp[a3 + 2] + wp[b3 + 2] + wp[c3 + 2]) / 3;
        if (fnx * (eye.x - mx) + fny * (eye.y - my) + fnz * (eye.z - mz) <= 0) continue;
      }
      // Skip degenerate/off-screen triangles.
      final minX = math.min(_sx[a], math.min(_sx[b], _sx[c]));
      final maxX = math.max(_sx[a], math.max(_sx[b], _sx[c]));
      final minY = math.min(_sy[a], math.min(_sy[b], _sy[c]));
      final maxY = math.max(_sy[a], math.max(_sy[b], _sy[c]));
      if (maxX < 0 || minX > w || maxY < 0 || minY > h) continue;
      // Depth: farthest vertex dominates slightly to reduce popping.
      var depth = (_sw[a] + _sw[b] + _sw[c]) / 3;
      if (prio != null) depth -= prio[t ~/ 3] * biasUnit;
      _batch.add(_sx[a], _sy[a], _sc[a], _sx[b], _sy[b], _sc[b], _sx[c], _sy[c], _sc[c], depth);
    }
  }

  /// Soft blob shadows under dynamic nodes.
  void _drawShadows(ui.Canvas canvas, Scene scene, OrbitCamera cam) {
    _batch.reset();
    void visit(SceneNode node, Matrix4 parent, bool visible) {
      if (!node.visible) return;
      final world = parent.clone()..multiply(node.localMatrix);
      if (node.shadowRadius > 0) {
        final p = world.getTranslation();
        final height = math.max(0.0, p.y - node.shadowY);
        final fade = (1 - height / 2.2).clamp(0.15, 1.0) * node.effectiveOpacity;
        final r = node.shadowRadius * (1 + height * 0.25);
        _addBlob(cam, p.x + height * 0.12, node.shadowY + 0.012, p.z - height * 0.08, r, fade);
      }
      for (final c in node.children) {
        visit(c, world, visible);
      }
    }

    visit(scene.root, Matrix4.identity(), true);
    if (_batch.count > 0) _batch.flush(canvas, sort: false);
  }

  void _addBlob(OrbitCamera cam, double x, double y, double z, double r, double strength) {
    const seg = 18;
    final centre = cam.project(Vector3(x, y, z));
    if (centre == null) return;
    final alpha = (0x60 * strength).round().clamp(0, 255);
    final inner = alpha << 24 | 0x1A2416;
    const outer = 0x001A2416;
    ui.Offset? prev;
    for (var i = 0; i <= seg; i++) {
      final a = 2 * math.pi * i / seg;
      final p = cam.project(Vector3(x + r * math.cos(a), y, z + r * math.sin(a)));
      if (p == null) return;
      if (prev != null) {
        _batch.add(centre.dx, centre.dy, inner, prev.dx, prev.dy, outer, p.dx, p.dy, outer, 0);
      }
      prev = p;
    }
  }
}

/// Growable triangle buffer with depth sort and one draw call per flush.
class _TriangleBatch {
  Float32List _xy = Float32List(6 * 2048);
  Int32List _col = Int32List(3 * 2048);
  Float64List _depth = Float64List(2048);
  int count = 0;
  Float32List _nScratch = Float32List(0);
  Float32List _pScratch = Float32List(0);

  Float32List normalScratch(int n) {
    if (_nScratch.length < n) _nScratch = Float32List(n * 2);
    return _nScratch;
  }

  Float32List posScratch(int n) {
    if (_pScratch.length < n) _pScratch = Float32List(n * 2);
    return _pScratch;
  }

  void reset() => count = 0;

  void add(double ax, double ay, int ac, double bx, double by, int bc, double cx, double cy, int cc, double depth) {
    if (count >= _depth.length) {
      final cap = _depth.length * 2;
      _xy = Float32List(cap * 6)..setRange(0, count * 6, _xy);
      _col = Int32List(cap * 3)..setRange(0, count * 3, _col);
      _depth = Float64List(cap)..setRange(0, count, _depth);
    }
    final o = count * 6;
    _xy[o] = ax;
    _xy[o + 1] = ay;
    _xy[o + 2] = bx;
    _xy[o + 3] = by;
    _xy[o + 4] = cx;
    _xy[o + 5] = cy;
    final k = count * 3;
    _col[k] = ac;
    _col[k + 1] = bc;
    _col[k + 2] = cc;
    _depth[count] = depth;
    count++;
  }

  static final ui.Paint _paint = ui.Paint();

  void flush(ui.Canvas canvas, {bool sort = true}) {
    if (count == 0) return;
    Float32List xy;
    Int32List col;
    if (sort) {
      final order = List<int>.generate(count, (i) => i);
      final d = _depth;
      order.sort((a, b) => d[b].compareTo(d[a])); // far → near
      xy = Float32List(count * 6);
      col = Int32List(count * 3);
      for (var i = 0; i < count; i++) {
        final s = order[i];
        xy.setRange(i * 6, i * 6 + 6, _xy, s * 6);
        col.setRange(i * 3, i * 3 + 3, _col, s * 3);
      }
    } else {
      xy = Float32List.sublistView(_xy, 0, count * 6);
      col = Int32List.sublistView(_col, 0, count * 3);
    }
    final v = ui.Vertices.raw(ui.VertexMode.triangles, xy, colors: col);
    canvas.drawVertices(v, ui.BlendMode.dst, _paint);
    v.dispose();
  }
}
