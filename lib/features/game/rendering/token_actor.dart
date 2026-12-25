import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

import '../../characters/rendering/character_builder.dart';
import '../domain/models/game_state.dart';
import 'animation/tween_runner.dart';
import 'engine/mesh.dart';
import 'engine/scene.dart';

/// One animated character standing on its pedestal. Owns only visual state;
/// its logical position always comes from the rules engine.
class TokenActor {
  TokenActor({
    required this.ref,
    required CharacterMeshes meshes,
    required int teamColor,
    required this.ringMesh,
    required math.Random random,
  })  : root = SceneNode(name: 'token:$ref', layer: RenderLayer.actors, shadowRadius: 0.3),
        _phase = random.nextDouble() * 10,
        _nextBlink = 1 + random.nextDouble() * 4,
        _random = random {
    root.userData = ref;
    ring = SceneNode(name: 'ring', mesh: ringMesh, unlit: true, doubleSided: true, position: Vector3(0, 0.015, 0))
      ..visible = false;
    pedestal = SceneNode(name: 'pedestal', mesh: meshes.pedestal);
    body = SceneNode(name: 'body', mesh: meshes.body, position: Vector3(0, kPedestalHeight, 0));
    eyes = SceneNode(name: 'eyes', mesh: meshes.eyes, position: Vector3(0, meshes.eyeY, 0));
    body.add(eyes);
    pointer = SceneNode(name: 'pointer', mesh: _pointerMesh, layer: RenderLayer.overlay, unlit: true, doubleSided: true)
      ..visible = false;
    root
      ..add(pointer)
      ..add(ring)
      ..add(pedestal)
      ..add(body);
    pedestal.emissive = teamColor;
  }

  final TokenRef ref;
  final SceneNode root;
  final Mesh ringMesh;
  late final SceneNode ring;

  /// Bobbing arrow above a token that can be moved.
  late final SceneNode pointer;

  static final Mesh _pointerMesh = _buildPointer();
  static Mesh _buildPointer() {
    // Flat arrow in the XY plane with its tip at the origin; [faceCamera]
    // keeps it turned to the camera.
    final m = MeshBuilder();
    final out = Vector3(0, 0, 1);
    void arrow(double z, double tip, double w, double top, int color) {
      final b = Vector3(w, top, z);
      m.quad(Vector3(0, tip, z), b, Vector3(-w, top, z), Vector3(-w, top, z), color, outward: out);
    }

    arrow(0, 0, 0.23, 0.34, 0xFF0E2A80);
    m.withPriority(4, () => arrow(0.005, 0.065, 0.165, 0.305, 0xFFFFD21E));
    return m.build();
  }

  /// Leans the character back by [lean] radians so its face stays visible in
  /// steep views, and turns the arrow to the camera. Call after [update].
  void faceCamera(double azimuth, double elevation, {double lean = 0}) {
    if (lean > 0) {
      final right = Vector3(math.cos(azimuth), 0, -math.sin(azimuth));
      body.rotation = Quaternion.axisAngle(right, -lean) * body.rotation;
    }
    if (!pointer.visible) return;
    pointer.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), azimuth) *
        Quaternion.axisAngle(Vector3(1, 0, 0), -elevation);
  }
  late final SceneNode pedestal;
  late final SceneNode body;
  late final SceneNode eyes;
  final math.Random _random;

  double _phase;
  double _nextBlink;
  double _blinkTimer = -1;
  bool selectable = false;

  /// True while a scripted animation (hop, capture...) controls the body.
  bool busy = false;

  /// Resting transform (cell centre + stacking offset).
  Vector3 restPosition = Vector3.zero();
  double restScale = 1;
  double yaw = 0;

  /// Extra squash/stretch applied by scripted animations.
  double squash = 1;
  double hopLift = 0;
  double spin = 0;

  void placeAt(Vector3 p, {double scale = 1, double? faceYaw}) {
    restPosition = p.clone();
    restScale = scale;
    if (faceYaw != null) yaw = faceYaw;
    if (!busy) {
      root.position.setFrom(p);
      root.scale.setValues(scale, scale, scale);
      root.shadowY = p.y;
    }
  }

  /// Per-frame idle, selection and blink animation.
  void update(double dt, double time) {
    _phase += dt;
    final breathe = 1 + 0.03 * math.sin(_phase * 2.4);
    var lift = hopLift;
    if (selectable && !busy) {
      lift += 0.09 * (math.sin(time * 7)).abs();
    }
    body.position.y = kPedestalHeight + lift;
    final sy = breathe * squash;
    final sxz = 1 / math.sqrt(sy);
    body.scale.setValues(sxz, sy, sxz);
    body.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), yaw + spin) *
        Quaternion.axisAngle(Vector3(0, 0, 1), 0.035 * math.sin(_phase * 1.3));

    // Selection ring + pedestal glow.
    ring.visible = selectable;
    pointer.visible = selectable && !busy;
    pointer.position.y = 1.02 + 0.06 * math.sin(time * 5.5);
    if (selectable) {
      final pulse = 0.5 + 0.5 * math.sin(time * 6);
      ring.opacity = 0.55 + 0.45 * pulse;
      ring.scale.setValues(1 + 0.12 * pulse, 1, 1 + 0.12 * pulse);
      pedestal.emissiveStrength = 0.12 + 0.18 * pulse;
    } else {
      pedestal.emissiveStrength = 0;
    }

    // Blink.
    _nextBlink -= dt;
    if (_nextBlink <= 0 && _blinkTimer < 0) {
      _blinkTimer = 0;
      _nextBlink = 2.2 + _random.nextDouble() * 3.5;
    }
    if (_blinkTimer >= 0) {
      _blinkTimer += dt;
      final t = _blinkTimer / 0.14;
      eyes.scale.y = t < 1 ? (1 - math.sin(t * math.pi) * 0.9) : 1;
      if (t >= 1) _blinkTimer = -1;
    }
  }

  // ---- Scripted animations ---------------------------------------------------

  /// One hop from the current position to [to]. Compress → rise → land.
  Future<void> hop(TweenRunner tweens, Vector3 to, Duration d, {double height = 0.42, double? endScale}) {
    final from = root.position.clone();
    final s0 = root.scale.x;
    final s1 = endScale ?? s0;
    final targetYaw = math.atan2(to.x - from.x, to.z - from.z);
    final startYaw = yaw;
    var dy = targetYaw - startYaw;
    while (dy > math.pi) {
      dy -= 2 * math.pi;
    }
    while (dy < -math.pi) {
      dy += 2 * math.pi;
    }
    final turn = (to - from).length > 0.01;
    busy = true;
    return tweens.run(d, (t) {
      // 0..0.18 anticipation squash, 0.18..0.9 airborne, 0.9..1 landing squash.
      if (turn) yaw = startYaw + dy * Easing.outCubic(math.min(1, t * 2.5));
      if (t < 0.18) {
        squash = 1 - 0.22 * (t / 0.18);
        root.position.setFrom(from);
      } else if (t < 0.9) {
        final u = (t - 0.18) / 0.72;
        squash = 1.12 - 0.12 * u;
        final p = from + (to - from) * Easing.inOutCubic(u);
        p.y += height * math.sin(math.pi * u);
        root.position.setFrom(p);
      } else {
        final u = (t - 0.9) / 0.1;
        squash = 0.84 + 0.16 * u;
        root.position.setFrom(to);
      }
      final s = s0 + (s1 - s0) * t;
      root.scale.setValues(s, s, s);
      root.shadowY = from.y + (to.y - from.y) * t;
      if (t >= 1) {
        squash = 1;
        busy = false;
      }
    });
  }

  /// Happy jump with a spin (six rolled / home reached / victory).
  Future<void> celebrate(TweenRunner tweens, Duration d, {int jumps = 1, bool spinAround = true}) {
    busy = true;
    final base = root.position.clone();
    return tweens.run(d, (t) {
      final local = (t * jumps) % 1.0;
      hopLift = 0.55 * math.sin(math.pi * local);
      squash = local < 0.1 ? 0.85 : (local > 0.9 ? 0.9 : 1.08);
      if (spinAround) spin = 2 * math.pi * Easing.inOutCubic(t);
      root.position.setFrom(base);
      if (t >= 1) {
        hopLift = 0;
        squash = 1;
        spin = 0;
        busy = false;
      }
    });
  }

  /// Surprised wobble, then flies back to its base slot in an arc.
  Future<void> captured(TweenRunner tweens, Vector3 basePos, Duration d) async {
    busy = true;
    final from = root.position.clone();
    final s0 = root.scale.x;
    await tweens.run(Duration(microseconds: d.inMicroseconds ~/ 3), (t) {
      squash = 1 + 0.25 * math.sin(t * math.pi * 3) * (1 - t);
      eyes.scale.setValues(1 + 0.4 * t, 1 + 0.4 * t, 1);
      spin = 0.4 * math.sin(t * math.pi * 4);
    });
    await tweens.run(d, (t) {
      final p = from + (basePos - from) * Easing.inOutCubic(t);
      p.y += 3.2 * math.sin(math.pi * t);
      root.position.setFrom(p);
      spin = 4 * math.pi * t;
      final s = s0 * (1 - 0.35 * math.sin(math.pi * t));
      root.scale.setValues(s, s, s);
      root.shadowY = from.y + (basePos.y - from.y) * t;
      if (t >= 1) {
        eyes.scale.setValues(1, 1, 1);
        squash = 1;
        spin = 0;
        busy = false;
        root.position.setFrom(basePos);
        root.scale.setValues(restScale, restScale, restScale);
      }
    });
  }

  /// Smoothly settles to the resting transform (after stacking changes).
  Future<void> settle(TweenRunner tweens, Duration d) {
    final from = root.position.clone();
    final s0 = root.scale.x;
    final to = restPosition.clone();
    final s1 = restScale;
    if ((from - to).length < 1e-3 && (s0 - s1).abs() < 1e-3) return Future.value();
    return tweens.run(d, (t) {
      final e = Easing.outCubic(t);
      root.position.setFrom(from + (to - from) * e);
      final s = s0 + (s1 - s0) * e;
      root.scale.setValues(s, s, s);
      root.shadowY = to.y;
    });
  }
}
