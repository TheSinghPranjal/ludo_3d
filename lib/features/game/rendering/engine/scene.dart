import 'package:vector_math/vector_math_64.dart';

import 'mesh.dart';

/// Draw-order layers. Triangles are depth-sorted within a layer; layers are
/// drawn in this order. Static layers are cached in a picture.
enum RenderLayer {
  backdrop, // ground, hills (static)
  boardBase, // board slab (static)
  boardTiles, // tiles, yards, centre (static)
  decor, // trees, rocks, flowers (static)
  sky, // clouds (dynamic, drawn before actors)
  actors, // characters, dice, effects (dynamic)
  overlay, // effects that must appear on top (dynamic)
}

/// A node in the scene graph.
class SceneNode {
  SceneNode({
    this.name = '',
    this.mesh,
    Vector3? position,
    Quaternion? rotation,
    Vector3? scale,
    this.layer = RenderLayer.actors,
    this.unlit = false,
    this.doubleSided = false,
    this.shadowRadius = 0,
  })  : position = position ?? Vector3.zero(),
        rotation = rotation ?? Quaternion.identity(),
        scale = scale ?? Vector3.all(1);

  String name;
  Mesh? mesh;
  Vector3 position;
  Quaternion rotation;
  Vector3 scale;
  RenderLayer layer;
  bool visible = true;
  bool unlit;
  bool doubleSided;

  /// 0..1 multiplier applied to vertex alpha.
  double opacity = 1;

  /// Additive emissive colour (ARGB) scaled by [emissiveStrength].
  int emissive = 0xFFFFFFFF;
  double emissiveStrength = 0;

  /// Radius of a soft blob shadow drawn under this node on the ground plane.
  double shadowRadius;

  /// Ground height for this node's blob shadow.
  double shadowY = 0;

  SceneNode? parent;
  final List<SceneNode> children = [];

  /// Arbitrary payload (e.g. a TokenRef for picking).
  Object? userData;

  void add(SceneNode child) {
    child.parent?.children.remove(child);
    child.parent = this;
    children.add(child);
  }

  void remove(SceneNode child) {
    if (children.remove(child)) child.parent = null;
  }

  void clear() {
    for (final c in children) {
      c.parent = null;
    }
    children.clear();
  }

  Matrix4 get localMatrix => Matrix4.compose(position, rotation, scale);

  Matrix4 get worldMatrix {
    final local = localMatrix;
    final p = parent;
    return p == null ? local : (p.worldMatrix..multiply(local));
  }

  Vector3 get worldPosition => worldMatrix.getTranslation();

  /// Inherited visibility.
  bool get effectivelyVisible => visible && (parent?.effectivelyVisible ?? true);

  /// Inherited opacity.
  double get effectiveOpacity => opacity * (parent?.effectiveOpacity ?? 1);
}

/// Directional + hemisphere lighting and atmosphere for a scene.
class SceneLighting {
  SceneLighting({
    Vector3? sunDirection,
    this.sunColor = 0xFFFFF4E0,
    this.ambient = 0.46,
    this.diffuse = 0.62,
    this.skyTop = 0xFF8FD3F4,
    this.skyBottom = 0xFFE8F6FF,
    this.fogColor = 0xFFDDEFF6,
    this.fogStart = 26,
    this.fogEnd = 70,
    this.fogMax = 0.65,
    this.hemiSky = 0xFFFFFFFF,
    this.hemiGround = 0xFF8A9A6A,
  }) : sunDirection = (sunDirection ?? Vector3(-0.45, 0.82, 0.35))..normalize();

  final Vector3 sunDirection;
  int sunColor;
  double ambient;
  double diffuse;
  int skyTop;
  int skyBottom;
  int fogColor;
  double fogStart;
  double fogEnd;
  double fogMax;
  int hemiSky;
  int hemiGround;
}

class Scene {
  Scene({SceneLighting? lighting}) : lighting = lighting ?? SceneLighting();

  final SceneNode root = SceneNode(name: 'root');
  SceneLighting lighting;

  /// Bump when any static node changes so cached pictures are rebuilt.
  int staticVersion = 0;

  void markStaticDirty() => staticVersion++;
}
