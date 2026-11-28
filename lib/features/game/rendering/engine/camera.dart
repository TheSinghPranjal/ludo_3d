import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

/// Perspective orbit camera looking at [target].
class OrbitCamera {
  OrbitCamera({
    Vector3? target,
    this.azimuth = 0,
    this.elevation = 0.95,
    this.distance = 22,
    this.fovY = 0.62,
  }) : target = target ?? Vector3.zero();

  Vector3 target;

  /// Rotation around Y; 0 means the camera sits on +Z looking toward -Z.
  double azimuth;

  /// Angle above the horizon, radians.
  double elevation;
  double distance;
  double fovY;
  double near = 0.5;
  double far = 200;

  Size viewport = const Size(1, 1);

  /// Vertical shift of the projected image as a fraction of NDC (used to
  /// make room for HUD panels).
  double ndcOffsetY = 0;

  final Matrix4 view = Matrix4.identity();
  final Matrix4 projection = Matrix4.identity();
  final Matrix4 viewProjection = Matrix4.identity();
  Vector3 eye = Vector3.zero();

  int version = 0;
  String _lastKey = '';

  void update(Size size) {
    viewport = size;
    final key = '$size|$azimuth|$elevation|$distance|$fovY|${target.x},${target.y},${target.z}|$ndcOffsetY';
    if (key == _lastKey) return;
    _lastKey = key;
    version++;
    final ce = math.cos(elevation);
    eye = target +
        Vector3(math.sin(azimuth) * ce * distance, math.sin(elevation) * distance, math.cos(azimuth) * ce * distance);
    setViewMatrix(view, eye, target, Vector3(0, 1, 0));
    final aspect = size.width / math.max(1, size.height);
    setPerspectiveMatrix(projection, fovY, aspect, near, far);
    if (ndcOffsetY != 0) {
      projection.setEntry(1, 2, projection.entry(1, 2) - ndcOffsetY);
    }
    viewProjection
      ..setFrom(projection)
      ..multiply(view);
  }

  /// Projects a world point; returns null when behind the camera.
  Offset? project(Vector3 p) {
    final m = viewProjection.storage;
    final w = m[3] * p.x + m[7] * p.y + m[11] * p.z + m[15];
    if (w <= near) return null;
    final x = (m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12]) / w;
    final y = (m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13]) / w;
    return Offset((x + 1) / 2 * viewport.width, (1 - y) / 2 * viewport.height);
  }

  /// World-space ray through a screen point (for picking).
  Ray screenRay(Offset screen) {
    final inv = Matrix4.inverted(viewProjection);
    final nx = screen.dx / viewport.width * 2 - 1;
    final ny = 1 - screen.dy / viewport.height * 2;
    Vector3 unproject(double z) {
      final v = Vector4(nx, ny, z, 1);
      inv.transform(v);
      return Vector3(v.x / v.w, v.y / v.w, v.z / v.w);
    }

    final a = unproject(-1);
    final b = unproject(1);
    return Ray.originDirection(a, (b - a)..normalize());
  }
}
