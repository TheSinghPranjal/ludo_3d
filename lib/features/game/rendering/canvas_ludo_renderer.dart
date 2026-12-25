import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../../characters/domain/character_catalog.dart';
import '../../characters/rendering/character_builder.dart';
import '../domain/board_geometry/board_geometry.dart';
import '../domain/board_geometry/classic_board.dart';
import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';
import '../domain/rules/rules_engine.dart';
import 'animation/tween_runner.dart';
import 'board_builder.dart';
import 'dice_builder.dart';
import 'effects.dart';
import 'engine/camera.dart';
import 'engine/rasterizer.dart';
import 'engine/scene.dart';
import 'environment_builder.dart';
import 'ludo_board_renderer.dart';
import 'token_actor.dart';

/// [LudoBoardRenderer] built on the in-house canvas 3D pipeline.
class CanvasLudoRenderer extends ChangeNotifier implements LudoBoardRenderer {
  CanvasLudoRenderer({ClassicBoardGeometry? geometry}) : geometry = geometry ?? ClassicBoardGeometry();

  final ClassicBoardGeometry geometry;
  final Scene scene = Scene();
  final OrbitCamera camera = OrbitCamera();
  final Rasterizer rasterizer = Rasterizer();
  final TweenRunner tweens = TweenRunner();
  final math.Random _random = math.Random();

  late RenderSetup _setup;
  late EffectsSystem _effects;
  final Map<TokenRef, TokenActor> _actors = {};
  final List<SceneNode> _clouds = [];
  SceneNode? _dice;

  /// Blinks over the yard of whoever's turn it is.
  SceneNode? _yardGlow;
  PlayerColor? _diceColor;
  bool _loaded = false;
  bool _disposed = false;

  double _time = 0;
  double _sinceRepaint = 0;
  double _zoom = 1;
  double _fitDistance = 22;
  Size _fitSize = Size.zero;
  EdgeInsets _insets = EdgeInsets.zero;
  double _shake = 0;
  bool _won = false;

  /// Victory/capture camera adjustments (blended onto the fitted camera).
  double _camDistanceFactor = 1;
  Vector3 _camTargetOffset = Vector3.zero();
  double _camElevationOffset = 0;

  bool get isLoaded => _loaded;
  AnimationConfig get animation => _setup.animation;

  Detail get _detail => switch (_setup.quality) {
        GraphicsQuality.low => Detail.low,
        GraphicsQuality.medium => Detail.medium,
        GraphicsQuality.high => Detail.high,
      };

  double get _idleFrameInterval => switch (_setup.quality) {
        GraphicsQuality.low => 1 / 20,
        GraphicsQuality.medium => 1 / 30,
        GraphicsQuality.high => 1 / 60,
      };

  static const double kElevation = 0.84;

  /// Steepest view used when the screen has height to spare. Beyond this the
  /// characters' faces are hard to see.
  static const double kMaxElevation = 1.06;
  double _fitElevation = kElevation;

  /// Edge length; fits between the four parked tokens of a base.
  static const double kDiceSize = 1.0;

  /// The die rests turned from the camera so three faces are visible.
  static const double _restYaw = 0.5;

  static int _towardWhite(int argb, double t) {
    int ch(int s) => ((argb >> s) & 0xFF) + ((255 - ((argb >> s) & 0xFF)) * t).round();
    return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  /// Characters are a little larger than a tile, like toy figures.
  static const double kTokenScale = 1.45;

  static double azimuthFor(PlayerColor c) => switch (c) {
        PlayerColor.blue => 0,
        PlayerColor.red => -math.pi / 2,
        PlayerColor.green => math.pi,
        PlayerColor.yellow => math.pi / 2,
      };

  // ---------------------------------------------------------------------------
  // Loading

  @override
  Future<void> load(RenderSetup setup) async {
    _setup = setup;
    final t = setup.theme;
    scene.lighting
      ..skyTop = t.skyTop
      ..skyBottom = t.skyBottom
      ..fogColor = t.fog
      // Bright, evenly lit toys: soften the coloured bounce light.
      ..hemiGround = _towardWhite(t.hemiGround, 0.5)
      ..ambient = 0.62
      ..diffuse = 0.5
      ..sunColor = t.sun;
    scene.root.clear();
    _actors.clear();
    _clouds.clear();

    // Let the loading UI paint before heavy mesh generation.
    await Future<void>.delayed(const Duration(milliseconds: 16));
    final density = switch (setup.quality) {
      GraphicsQuality.low => 0.45,
      GraphicsQuality.medium => 0.8,
      GraphicsQuality.high => 1.0,
    };
    final env = EnvironmentBuilder(t, density: density).build();
    env.statics.forEach(scene.root.add);
    for (final c in env.clouds) {
      scene.root.add(c);
      _clouds.add(c);
    }
    await Future<void>.delayed(Duration.zero);
    for (final n in BoardBuilder(geometry, t).build(tileSegmentsHint: setup.quality == GraphicsQuality.low ? 0 : 1)) {
      scene.root.add(n);
    }
    await Future<void>.delayed(Duration.zero);

    // Characters
    for (final seat in setup.seats) {
      final spec = CharacterCatalog.byId(seat.characterId);
      final meshes = CharacterBuilder.build(spec, seat.color.argb, _detail);
      final ring = CharacterBuilder.selectionRing(seat.color.argb);
      for (var i = 0; i < geometry.tokensPerPlayer; i++) {
        final ref = TokenRef(seat.color, i);
        final actor = TokenActor(ref: ref, meshes: meshes, teamColor: seat.color.argb, ringMesh: ring, random: _random);
        _actors[ref] = actor;
        scene.root.add(actor.root);
      }
    }

    // Turn highlight, in a layer above the board and below the characters.
    _yardGlow = SceneNode(name: 'yardGlow', mesh: BoardBuilder.yardGlow(), layer: RenderLayer.sky, unlit: true)
      ..visible = false;
    scene.root.add(_yardGlow!);

    // Dice
    _dice = SceneNode(name: 'dice', mesh: DiceBuilder.build(setup.diceSkin, size: kDiceSize), shadowRadius: 0.52)
      ..emissiveStrength = 0.1;
    scene.root.add(_dice!);
    _effects = EffectsSystem(scene.root);

    camera
      ..azimuth = azimuthFor(setup.viewColor)
      ..elevation = kElevation;
    // Keep clouds on the far side of the board, in the visible sky.
    for (var i = 0; i < _clouds.length; i++) {
      final a = camera.azimuth + math.pi + (i / math.max(1, _clouds.length - 1) - 0.5) * 2.4;
      final d = 30 + _random.nextDouble() * 12;
      _clouds[i].position.setValues(math.sin(a) * d, 9 + _random.nextDouble() * 4, math.cos(a) * d);
    }
    _dice!.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), camera.azimuth + _restYaw);
    scene.markStaticDirty();
    _fitSize = Size.zero;
    _loaded = true;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Positions

  Vector3 _cellPos(CellId cell) {
    final w = geometry.getWorldPosition(cell);
    return Vector3(w.x, BoardBuilder.surfaceY(cell), w.z);
  }

  Vector3 _diceRest(PlayerColor c) {
    final centre = ClassicBoardGeometry.gridToWorld(geometry.baseCentre(c));
    return Vector3(centre.x, 0.22 + kDiceSize / 2, centre.z);
  }

  /// Computes resting position/scale for every token, separating tokens that
  /// share a cell so each one stays visible and tappable.
  Map<TokenRef, (Vector3, double)> _layout(GameState s) {
    final groups = <CellId, List<TokenRef>>{};
    for (final p in s.players) {
      for (var i = 0; i < p.tokens.length; i++) {
        final cell = geometry.cellForProgress(p.color, p.tokens[i], tokenIndex: i);
        (groups[cell] ??= []).add(TokenRef(p.color, i));
      }
    }
    final out = <TokenRef, (Vector3, double)>{};
    void put(TokenRef r, Vector3 p, double s) => out[r] = (p, s * kTokenScale);
    groups.forEach((cell, refs) {
      final centre = _cellPos(cell);
      final n = refs.length;
      if (cell.kind == CellKind.home) {
        for (var i = 0; i < n; i++) {
          final a = i / 4 * 2 * math.pi + math.pi / 4;
          put(refs[i], centre + Vector3(math.cos(a) * 0.22, 0, math.sin(a) * 0.22), 0.5);
        }
        return;
      }
      if (n == 1) {
        put(refs[0], centre, 1.0);
      } else if (n == 2) {
        // Offset along the screen-horizontal axis so both stay visible.
        final right = Vector3(math.cos(camera.azimuth), 0, -math.sin(camera.azimuth));
        put(refs[0], centre - right * 0.22, 0.74);
        put(refs[1], centre + right * 0.22, 0.74);
      } else {
        final r = n == 3 ? 0.22 : 0.25;
        for (var i = 0; i < n; i++) {
          final a = i / n * 2 * math.pi + camera.azimuth;
          put(refs[i], centre + Vector3(math.cos(a) * r, 0, math.sin(a) * r), n == 3 ? 0.62 : 0.55);
        }
      }
    });
    return out;
  }

  @override
  void syncState(GameState state, {bool animate = false}) {
    if (!_loaded) return;
    final layout = _layout(state);
    layout.forEach((ref, v) {
      final actor = _actors[ref];
      if (actor == null) return;
      if (animate && !actor.busy) {
        actor.restPosition = v.$1.clone();
        actor.restScale = v.$2;
        actor.settle(tweens, animation.scaled(220));
      } else {
        actor.placeAt(v.$1, scale: v.$2, faceYaw: camera.azimuth);
      }
    });
    _diceColor ??= state.currentPlayer.color;
    if (_dice != null && !tweens.isAnimating) {
      _dice!.position.setFrom(_diceRest(_diceColor!));
      // A match resumed (or resynced) after a roll shows that roll.
      final value = state.diceValue;
      if (value != null && DiceBuilder.topValue(_dice!.rotation) != value) {
        _dice!.rotation =
            Quaternion.axisAngle(Vector3(0, 1, 0), camera.azimuth + _restYaw) * DiceBuilder.faceUp(value);
      }
    }
    _requestFrame();
  }

  // ---------------------------------------------------------------------------
  // Dice

  @override
  Future<void> moveDiceTo(PlayerColor color) async {
    final dice = _dice;
    if (dice == null || _diceColor == color) {
      _diceColor = color;
      return;
    }
    _diceColor = color;
    final from = dice.position.clone();
    final to = _diceRest(color);
    await tweens.run(animation.scaled(380), (t) {
      final e = Easing.inOutCubic(t);
      final p = from + (to - from) * e;
      p.y += 2.0 * math.sin(math.pi * t);
      dice.position.setFrom(p);
    });
    dice.shadowY = 0.22;
  }

  @override
  Future<void> rollDice(int value, PlayerColor color) async {
    final dice = _dice;
    if (dice == null) return;
    if (_diceColor != color) await moveDiceTo(color);
    final rest = _diceRest(color);
    final towardCentre = (-rest.clone()..y = 0)..normalize();
    final start = rest + towardCentre * 1.6 + Vector3(0, 2.4, 0);
    final yaw = Quaternion.axisAngle(Vector3(0, 1, 0), camera.azimuth + _restYaw + (_random.nextDouble() - 0.5) * 0.3);
    final finalRot = yaw * DiceBuilder.faceUp(value);
    final a1 = (2 + _random.nextInt(2)) * 2 * math.pi + _random.nextDouble();
    final a2 = (1 + _random.nextInt(2)) * 2 * math.pi + _random.nextDouble();
    final a3 = _random.nextDouble() * 2 * math.pi;
    final ax2 = Vector3(0, 0, 1);
    final ax3 = Vector3(0, 1, 0);
    dice.shadowY = 0.22;
    var landed = false;
    await tweens.run(animation.diceRoll, (t) {
      // Rotation: unwinds to the exact final orientation at t = 1.
      final e = Easing.outCubic(t);
      final rem = 1 - e;
      dice.rotation = finalRot *
          Quaternion.axisAngle(Vector3(1, 0, 0), a1 * rem) *
          Quaternion.axisAngle(ax2, a2 * rem) *
          Quaternion.axisAngle(ax3, a3 * rem);
      // Position: arc in, then bounce.
      final h = Easing.outBounce(t);
      final p = start + (rest - start) * Easing.outCubic(math.min(1, t * 1.4));
      p.y = start.y + (rest.y - start.y) * h;
      dice.position.setFrom(p);
      if (!landed && t > 0.36) {
        landed = true;
        _effects.dust(Vector3(rest.x, 0.24, rest.z));
      }
    });
    dice.rotation = finalRot;
    dice.position.setFrom(rest);
    assert(DiceBuilder.topValue(finalRot) == value, 'Dice visual must match engine result');
  }

  // ---------------------------------------------------------------------------
  // Moves

  @override
  Future<void> animateMove(MoveResult result, {void Function(MoveFx fx)? onFx}) async {
    final actor = _actors[result.move.token];
    if (actor == null) return;
    final color = result.move.token.color;
    final layout = _layout(result.state);
    final finalPos = layout[result.move.token]!;

    if (result.move.isRelease) {
      onFx?.call(MoveFx.hop);
      await actor.hop(tweens, finalPos.$1, animation.release, height: 0.9, endScale: finalPos.$2);
      onFx?.call(MoveFx.land);
    } else {
      for (var i = 0; i < result.path.length; i++) {
        final last = i == result.path.length - 1;
        final cell = geometry.cellForProgress(color, result.path[i]);
        final target = last ? finalPos.$1 : _cellPos(cell);
        onFx?.call(MoveFx.hop);
        await actor.hop(tweens, target, animation.hopPerTile,
            endScale: last ? finalPos.$2 : kTokenScale);
        onFx?.call(MoveFx.land);
      }
    }

    if (result.captured.isNotEmpty) {
      onFx?.call(MoveFx.capture);
      _effects.captureBurst(actor.root.position);
      _shake = 0.25;
      final futures = <Future<void>>[];
      for (final c in result.captured) {
        final victim = _actors[c];
        if (victim == null) continue;
        final home = layout[c]!;
        victim.restPosition = home.$1.clone();
        victim.restScale = home.$2;
        futures.add(victim.captured(tweens, home.$1, animation.capture));
      }
      await Future.wait(futures);
    }

    if (result.finishedToken) {
      onFx?.call(MoveFx.home);
      _effects.sparkle(actor.root.position, count: 18);
      await actor.celebrate(tweens, animation.celebrate);
    }

    await _turnToCamera(actor);
    syncState(result.state, animate: true);
  }

  Future<void> _turnToCamera(TokenActor a) {
    final start = a.yaw;
    var d = camera.azimuth - start;
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d < -math.pi) {
      d += 2 * math.pi;
    }
    if (d.abs() < 0.01) return Future.value();
    return tweens.run(animation.scaled(160), (t) => a.yaw = start + d * Easing.outCubic(t));
  }

  @override
  void setSelectableTokens(Set<TokenRef> tokens) {
    _actors.forEach((ref, a) => a.selectable = tokens.contains(ref));
    _requestFrame();
  }

  @override
  Future<void> celebrateSix(PlayerColor color) async {
    final list = _actors.values.where((a) => a.ref.color == color && !a.busy).toList();
    _effects.sparkle(_diceRest(color), count: 10);
    await Future.wait([for (final a in list) a.celebrate(tweens, animation.scaled(420), spinAround: false)]);
  }

  @override
  Future<void> celebratePlace(PlayerColor color) async {
    _effects.confetti(Vector3.zero());
    final all = _actors.values.where((a) => a.ref.color == color).toList();
    await Future.wait([for (final a in all) a.celebrate(tweens, animation.scaled(1200), jumps: 2)]);
  }

  /// Screen position of a yard's centre, or null before the first frame.
  Offset? yardScreenPosition(PlayerColor color) {
    if (!_loaded || _fitSize == Size.zero) return null;
    final c = ClassicBoardGeometry.gridToWorld(geometry.baseCentre(color));
    return camera.project(Vector3(c.x, 0.2, c.z));
  }

  @override
  Future<void> playVictory(PlayerColor color) async {
    _won = true;
    _yardGlow?.visible = false;
    final homeCentre = _cellPos(CellId.home(color));
    _effects.confetti(Vector3.zero());
    final d0 = _camDistanceFactor;
    final t0 = _camTargetOffset.clone();
    final targetOffset = Vector3(homeCentre.x * 0.6, 0, homeCentre.z * 0.6);
    unawaited(tweens.run(animation.scaled(1100), (t) {
      final e = Easing.inOutCubic(t);
      _camDistanceFactor = d0 + (0.62 - d0) * e;
      _camTargetOffset = t0 + (targetOffset - t0) * e;
      _camElevationOffset = -0.1 * e;
    }));
    final all = _actors.values.where((a) => a.ref.color == color).toList();
    await Future.wait([for (final a in all) a.celebrate(tweens, animation.scaled(1400), jumps: 3)]);
  }

  // ---------------------------------------------------------------------------
  // Picking

  @override
  TokenRef? pickToken(Offset position) {
    if (!_loaded) return null;
    final ray = camera.screenRay(position);
    TokenRef? best;
    var bestT = double.infinity;
    for (final a in _actors.values) {
      if (!a.selectable) continue;
      final s = a.root.scale.x;
      final centre = a.root.position + Vector3(0, 0.38 * s, 0);
      final t = ray.intersectsWithSphere(Sphere.centerRadius(centre, 0.55 * s + 0.1));
      if (t != null && t < bestT) {
        bestT = t;
        best = a.ref;
      }
    }
    if (best != null) return best;
    // Fallback: generous screen-space radius so small tokens stay tappable.
    var bestD = 46.0;
    for (final a in _actors.values) {
      if (!a.selectable) continue;
      final p = camera.project(a.root.position + Vector3(0, 0.35 * a.root.scale.x, 0));
      if (p == null) continue;
      final d = (p - position).distance;
      if (d < bestD) {
        bestD = d;
        best = a.ref;
      }
    }
    return best;
  }

  /// Tokens currently highlighted for selection (for tests/accessibility).
  Set<TokenRef> get selectableTokens => {for (final a in _actors.values) if (a.selectable) a.ref};

  /// Screen position of a token's body centre, or null if off-screen.
  Offset? screenPositionOf(TokenRef ref) {
    final a = _actors[ref];
    if (a == null) return null;
    return camera.project(a.root.position + Vector3(0, 0.38 * a.root.scale.x, 0));
  }

  /// Screen position of the dice.
  Offset? get diceScreenPosition => _dice == null ? null : camera.project(_dice!.position);

  @override
  bool hitDice(Offset position) {
    final dice = _dice;
    if (dice == null) return false;
    final ray = camera.screenRay(position);
    if (ray.intersectsWithSphere(Sphere.centerRadius(dice.position, 0.75)) != null) return true;
    final p = camera.project(dice.position);
    return p != null && (p - position).distance < 40;
  }

  // ---------------------------------------------------------------------------
  // Camera

  @override
  double get zoom => _zoom;

  @override
  set zoom(double value) {
    _zoom = value.clamp(0.85, 1.6);
    _requestFrame();
  }

  @override
  void setViewportInsets(EdgeInsets insets) {
    if (insets == _insets) return;
    _insets = insets;
    _fitSize = Size.zero;
    _requestFrame();
  }

  /// Finds a camera distance and vertical offset so the whole board fits
  /// between HUD insets on any screen size/orientation.
  void _fitCamera(Size size) {
    final pts = <Vector3>[
      for (final x in [-8.4, 8.4])
        for (final z in [-8.4, 8.4])
          for (final y in [-0.6, 0.9]) Vector3(x, y, z),
    ];
    final availTop = _insets.top + 6;
    final availBottom = size.height - _insets.bottom - 6;
    final availH = math.max(80.0, availBottom - availTop);
    final availW = size.width - 12;

    Rect bounds() {
      var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
      for (final p in pts) {
        final s = camera.project(p);
        if (s == null) return const Rect.fromLTRB(-1e9, -1e9, 1e9, 1e9);
        minX = math.min(minX, s.dx);
        maxX = math.max(maxX, s.dx);
        minY = math.min(minY, s.dy);
        maxY = math.max(maxY, s.dy);
      }
      return Rect.fromLTRB(minX, minY, maxX, maxY);
    }

    camera.ndcOffsetY = 0;
    camera.target = Vector3.zero();

    /// Closest distance at which the board fits, seen from [elevation].
    double closest(double elevation) {
      camera.elevation = elevation;
      var lo = 8.0, hi = 90.0;
      for (var i = 0; i < 24; i++) {
        final mid = (lo + hi) / 2;
        camera.distance = mid;
        camera.update(size);
        final b = bounds();
        if (b.width <= availW && b.height <= availH) {
          hi = mid;
        } else {
          lo = mid;
        }
      }
      camera.distance = hi;
      camera.update(size);
      return hi;
    }

    // Once the board spans the full width, looking down more steeply is what
    // makes it larger: tilt until it fills the free height too.
    var elevation = kElevation;
    var hi = closest(elevation);
    while (elevation + 0.02 <= kMaxElevation && bounds().height < availH - 2) {
      final next = closest(elevation + 0.02);
      if (bounds().width < availW - 2) break; // height is now the limit
      elevation += 0.02;
      hi = next;
    }
    hi = closest(elevation);
    _fitElevation = elevation;
    // Centre vertically within the available area.
    final desired = (availTop + availBottom) / 2;
    for (var i = 0; i < 3; i++) {
      final b = bounds();
      final delta = (b.center.dy - desired) / size.height * 2;
      camera.ndcOffsetY += delta;
      camera.update(size);
      final after = bounds();
      if ((after.center.dy - desired).abs() > (b.center.dy - desired).abs()) {
        camera.ndcOffsetY -= 2 * delta;
        camera.update(size);
      }
    }
    _fitDistance = hi;
    _fitSize = size;
  }

  void _applyCamera(Size size) {
    if (size != _fitSize) _fitCamera(size);
    final shakeX = _shake > 0 ? math.sin(_time * 60) * _shake * 0.25 : 0.0;
    camera
      ..distance = _fitDistance / _zoom * _camDistanceFactor
      ..target = _camTargetOffset + Vector3(shakeX, 0, 0)
      ..elevation = _fitElevation + _camElevationOffset;
    // Fog follows the camera so the board itself is never washed out.
    scene.lighting
      ..fogStart = _fitDistance * 1.15
      ..fogEnd = _fitDistance * 3.2;
  }

  // ---------------------------------------------------------------------------
  // Frame loop

  bool _frameRequested = true;
  void _requestFrame() => _frameRequested = true;

  /// Advances animation time; called by the view's ticker.
  void tick(double dt) {
    if (!_loaded || _disposed) return;
    dt = dt.clamp(0, 0.1);
    _time += dt;
    tweens.tick(dt);
    _effects.update(dt);
    if (_shake > 0) _shake = math.max(0, _shake - dt);
    for (final a in _actors.values) {
      a.update(dt, _time);
      a.faceCamera(camera.azimuth, camera.elevation, lean: camera.elevation - kElevation);
    }
    final glow = _yardGlow, turn = _diceColor;
    if (glow != null && turn != null && !_won) {
      final centre = ClassicBoardGeometry.gridToWorld(geometry.baseCentre(turn));
      glow
        ..visible = true
        ..position.setValues(centre.x, 0, centre.z)
        ..opacity = 0.5 + 0.5 * math.sin(_time * 2 * math.pi);
    }
    final right = Vector3(math.cos(camera.azimuth), 0, -math.sin(camera.azimuth));
    for (final c in _clouds) {
      c.position.addScaled(right, (c.userData as double) * dt);
      if (c.position.dot(right) > 40) c.position.addScaled(right, -80);
    }
    _sinceRepaint += dt;
    final busy = tweens.isAnimating || _effects.active || _shake > 0 || _frameRequested;
    if (busy || _sinceRepaint >= _idleFrameInterval) {
      _sinceRepaint = 0;
      _frameRequested = false;
      notifyListeners();
    }
  }

  /// Set by the view from MediaQuery so baked layers stay sharp.
  set pixelRatio(double v) => rasterizer.pixelRatio = v;

  void paint(Canvas canvas, Size size) {
    if (!_loaded) return;
    _applyCamera(size);
    rasterizer.render(canvas, size, scene, camera);
  }

  @override
  Widget buildView({Key? key, ValueChanged<Offset>? onTap}) => LudoSceneView(key: key, renderer: this, onTap: onTap);

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    tweens.finishAll();
    rasterizer.dispose();
    super.dispose();
  }
}

/// Hosts a [CanvasLudoRenderer]: drives its ticker, paints it, forwards taps
/// and pinch-zoom.
class LudoSceneView extends StatefulWidget {
  const LudoSceneView({super.key, required this.renderer, this.onTap, this.enableZoom = true});

  final CanvasLudoRenderer renderer;
  final ValueChanged<Offset>? onTap;
  final bool enableZoom;

  @override
  State<LudoSceneView> createState() => _LudoSceneViewState();
}

class _LudoSceneViewState extends State<LudoSceneView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _zoomStart = 1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final dt = (elapsed - _last).inMicroseconds / 1e6;
      _last = elapsed;
      widget.renderer.tick(dt);
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.renderer.pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => widget.onTap?.call(d.localPosition),
      onScaleStart: widget.enableZoom ? (_) => _zoomStart = widget.renderer.zoom : null,
      onScaleUpdate: widget.enableZoom
          ? (d) {
              if (d.pointerCount >= 2) widget.renderer.zoom = _zoomStart * d.scale;
            }
          : null,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ScenePainter(widget.renderer),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.renderer) : super(repaint: renderer);
  final CanvasLudoRenderer renderer;

  @override
  void paint(Canvas canvas, Size size) => renderer.paint(canvas, size);

  @override
  bool shouldRepaint(covariant _ScenePainter oldDelegate) => oldDelegate.renderer != renderer;
}
