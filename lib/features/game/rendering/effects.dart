import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

import 'engine/mesh.dart';
import 'engine/scene.dart';

class _Particle {
  _Particle(this.node);
  final SceneNode node;
  final Vector3 velocity = Vector3.zero();
  final Vector3 spinAxis = Vector3(0, 1, 0);
  double life = 0;
  double maxLife = 1;
  double spinSpeed = 0;
  double angle = 0;
  double gravity = 9;
  double baseScale = 1;
  bool get alive => life > 0;
}

/// Pooled particle effects (capture burst, sparkles, dust, confetti).
/// Nodes are created once and recycled; nothing is allocated per frame.
class EffectsSystem {
  EffectsSystem(this.parent, {int poolSize = 90}) {
    final rnd = math.Random(3);
    const palette = [0xFFFFD24D, 0xFFFF6B6B, 0xFF5CC8FF, 0xFF8CE06B, 0xFFFF9FD0, 0xFFFFFFFF];
    final meshes = [
      for (final c in palette) (MeshBuilder()..box(0.12, 0.02, 0.08, c)).build(),
    ];
    _sparkMesh = (MeshBuilder()..sphere(0.06, 0xFFFFE680, segments: 6, rings: 4)).build();
    _dustMesh = (MeshBuilder()..sphere(0.09, 0xFFF4EEE0, segments: 6, rings: 4)).build();
    _confettiMeshes = meshes;
    for (var i = 0; i < poolSize; i++) {
      final node = SceneNode(name: 'fx', layer: RenderLayer.overlay, unlit: true, doubleSided: true)..visible = false;
      parent.add(node);
      _pool.add(_Particle(node));
    }
    _rnd = rnd;
  }

  final SceneNode parent;
  final List<_Particle> _pool = [];
  late final Mesh _sparkMesh;
  late final Mesh _dustMesh;
  late final List<Mesh> _confettiMeshes;
  late final math.Random _rnd;

  bool get active => _pool.any((p) => p.alive);

  _Particle? _take() {
    for (final p in _pool) {
      if (!p.alive) return p;
    }
    return null;
  }

  void _spawn(Mesh mesh, Vector3 at, Vector3 vel, double life, {double gravity = 9, double scale = 1, double spin = 0}) {
    final p = _take();
    if (p == null) return;
    p.node
      ..mesh = mesh
      ..visible = true
      ..opacity = 1
      ..position.setFrom(at)
      ..scale.setValues(scale, scale, scale);
    p.velocity.setFrom(vel);
    p.life = life;
    p.maxLife = life;
    p.gravity = gravity;
    p.baseScale = scale;
    p.spinSpeed = spin;
    p.angle = _rnd.nextDouble() * 6;
    p.spinAxis
      ..setValues(_rnd.nextDouble() - 0.5, _rnd.nextDouble() - 0.5, _rnd.nextDouble() - 0.5)
      ..normalize();
  }

  /// Star burst at a capture.
  void captureBurst(Vector3 at) {
    for (var i = 0; i < 22; i++) {
      final a = _rnd.nextDouble() * 2 * math.pi;
      final s = 1.5 + _rnd.nextDouble() * 2;
      _spawn(_sparkMesh, at + Vector3(0, 0.4, 0), Vector3(math.cos(a) * s, 2.5 + _rnd.nextDouble() * 2.5, math.sin(a) * s),
          0.7 + _rnd.nextDouble() * 0.3,
          scale: 0.7 + _rnd.nextDouble() * 0.8);
    }
  }

  /// Sparkles when a token reaches home or a six is rolled.
  void sparkle(Vector3 at, {int count = 14}) {
    for (var i = 0; i < count; i++) {
      final a = _rnd.nextDouble() * 2 * math.pi;
      _spawn(_sparkMesh, at + Vector3(0, 0.6, 0), Vector3(math.cos(a) * 0.8, 2 + _rnd.nextDouble() * 1.5, math.sin(a) * 0.8),
          0.8,
          gravity: 3, scale: 0.6);
    }
  }

  /// Small dust puff on dice landing.
  void dust(Vector3 at) {
    for (var i = 0; i < 8; i++) {
      final a = i / 8 * 2 * math.pi;
      _spawn(_dustMesh, at, Vector3(math.cos(a) * 1.2, 0.4, math.sin(a) * 1.2), 0.45, gravity: 0, scale: 0.8);
    }
  }

  /// Confetti shower for victory.
  void confetti(Vector3 centre) {
    for (var i = 0; i < 70; i++) {
      final mesh = _confettiMeshes[i % _confettiMeshes.length];
      final p = centre + Vector3((_rnd.nextDouble() - 0.5) * 9, 6 + _rnd.nextDouble() * 3, (_rnd.nextDouble() - 0.5) * 9);
      _spawn(mesh, p, Vector3((_rnd.nextDouble() - 0.5) * 1.5, -1 - _rnd.nextDouble(), (_rnd.nextDouble() - 0.5) * 1.5),
          2.6 + _rnd.nextDouble(),
          gravity: 1.2, scale: 1.4, spin: 6 + _rnd.nextDouble() * 6);
    }
  }

  void update(double dt) {
    for (final p in _pool) {
      if (!p.alive) continue;
      p.life -= dt;
      if (p.life <= 0) {
        p.node.visible = false;
        continue;
      }
      p.velocity.y -= p.gravity * dt;
      p.node.position.addScaled(p.velocity, dt);
      final f = p.life / p.maxLife;
      p.node.opacity = math.min(1, f * 2.5);
      if (p.spinSpeed > 0) {
        p.angle += p.spinSpeed * dt;
        p.node.rotation = Quaternion.axisAngle(p.spinAxis, p.angle);
      } else {
        final s = p.baseScale * (0.4 + 0.6 * f);
        p.node.scale.setValues(s, s, s);
      }
    }
  }

  void clear() {
    for (final p in _pool) {
      p.life = 0;
      p.node.visible = false;
    }
  }
}
