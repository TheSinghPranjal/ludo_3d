import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../../characters/domain/character_catalog.dart';
import '../../characters/rendering/character_builder.dart';
import '../../customization/domain/board_themes.dart';
import '../domain/board_geometry/classic_board.dart';
import 'board_builder.dart';
import 'dice_builder.dart';
import 'engine/camera.dart';
import 'engine/rasterizer.dart';
import 'engine/scene.dart';
import 'environment_builder.dart';

enum PreviewKind { character, dice, board }

/// Small live 3D view used by menus: a character turntable, a spinning die
/// or a miniature themed board. Uses the same engine as the match renderer.
class Preview3D extends StatefulWidget {
  const Preview3D.character(
      {super.key, required String this.characterId, this.teamColor = 0xFFD9463E, this.spin = true, this.stage = false, this.showcase = false})
      : kind = PreviewKind.character,
        diceSkin = null,
        theme = null;

  const Preview3D.dice({super.key, required DiceSkin this.diceSkin, this.spin = true})
      : kind = PreviewKind.dice,
        stage = false,
        showcase = false,
        characterId = null,
        teamColor = 0,
        theme = null;

  const Preview3D.board({super.key, required BoardTheme this.theme, this.spin = false})
      : kind = PreviewKind.board,
        stage = false,
        showcase = false,
        characterId = null,
        teamColor = 0,
        diceSkin = null;

  final PreviewKind kind;
  final String? characterId;
  final int teamColor;
  final DiceSkin? diceSkin;
  final BoardTheme? theme;
  final bool spin;

  /// Character only: hide the built-in pedestal and frame the character
  /// close up, for screens that paint their own stage underneath.
  final bool stage;

  /// Character only: smooth high-detail model under soft studio light, with
  /// its feet planted. The view spans [showcaseSpan] world units vertically,
  /// starting [showcaseFloor] below the feet; every character is scaled to be
  /// at most [showcaseHeight] tall so ears and hats are never clipped.
  final bool showcase;

  static const showcaseSpan = 0.92;
  static const showcaseFloor = 0.05;
  static const showcaseHeight = 0.79;

  /// Long-tailed characters pose at an angle so the tail shows.
  static const _showcaseTurn = {'crocodile': -0.42, 'dinosaur': -0.6};

  /// Scene pieces for a showcase character, shared with still portraits.
  static ({SceneLighting lighting, OrbitCamera camera, SceneNode root, SceneNode body, SceneNode eyes}) showcaseScene(
    String characterId,
    int teamColor,
  ) {
    final m = CharacterBuilder.build(CharacterCatalog.byId(characterId), teamColor, Detail.showcase);
    final eyes = SceneNode(mesh: m.eyes, position: Vector3(0, m.eyeY, 0));
    final body = SceneNode(mesh: m.body)..add(eyes);
    var top = 0.0;
    for (var i = 1; i < m.body.positions.length; i += 3) {
      top = math.max(top, m.body.positions[i]);
    }
    const distance = 3.0;
    return (
      lighting: SceneLighting(
        sunDirection: Vector3(-0.35, 0.75, 0.75),
        sunColor: 0xFFFFFAF0,
        ambient: 0.76,
        diffuse: 0.34,
        skyTop: 0x00000000,
        skyBottom: 0x00000000,
        fogColor: 0x00000000,
        fogMax: 0,
        hemiGround: 0xFFC4BFC6,
      ),
      camera: OrbitCamera(
        target: Vector3(0, showcaseSpan / 2 - showcaseFloor, 0),
        elevation: 0.08,
        distance: distance,
        fovY: 2 * math.atan(showcaseSpan / 2 / distance),
      ),
      root: SceneNode(scale: Vector3.all(math.min(1.0, showcaseHeight / top)))
        ..rotation = Quaternion.axisAngle(Vector3(0, 1, 0), _showcaseTurn[characterId] ?? 0)
        ..add(body),
      body: body,
      eyes: eyes,
    );
  }

  @override
  State<Preview3D> createState() => _Preview3DState();
}

class _Preview3DState extends State<Preview3D> with SingleTickerProviderStateMixin {
  final Scene _scene = Scene();
  final Rasterizer _raster = Rasterizer();
  late OrbitCamera _camera;
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  SceneNode? _subject;
  SceneNode? _bodyNode;
  SceneNode? _eyes;
  double _t = 0;
  Duration _last = Duration.zero;
  double _drag = 0;
  double _pixelRatio = 1;

  @override
  void initState() {
    super.initState();
    _build();
    _ticker = createTicker(_onTick);
    if (widget.spin || widget.kind == PreviewKind.character) _ticker.start();
  }

  @override
  void didUpdateWidget(covariant Preview3D old) {
    super.didUpdateWidget(old);
    if (old.characterId != widget.characterId ||
        old.diceSkin?.id != widget.diceSkin?.id ||
        old.theme?.id != widget.theme?.id ||
        old.teamColor != widget.teamColor ||
        old.stage != widget.stage ||
        old.showcase != widget.showcase) {
      _build();
      _frame.value++;
    }
  }

  void _build() {
    _scene.root.clear();
    _scene.lighting
      ..skyTop = 0x00000000
      ..skyBottom = 0x00000000
      ..fogColor = 0x00000000
      ..fogMax = 0;
    switch (widget.kind) {
      case PreviewKind.character when widget.showcase:
        final (lighting: lighting, camera: camera, root: root, body: body, eyes: eyes) = Preview3D.showcaseScene(
          widget.characterId!,
          widget.teamColor,
        );
        _scene.lighting = lighting;
        _camera = camera;
        _bodyNode = body;
        _eyes = eyes;
        _scene.root.add(root);
        _subject = root;
      case PreviewKind.character:
        final m = CharacterBuilder.build(CharacterCatalog.byId(widget.characterId!), widget.teamColor, Detail.high);
        final root = SceneNode(mesh: widget.stage ? null : m.pedestal, shadowRadius: widget.stage ? 0 : 0.34);
        _bodyNode = SceneNode(mesh: m.body, position: Vector3(0, kPedestalHeight, 0));
        _eyes = SceneNode(mesh: m.eyes, position: Vector3(0, m.eyeY, 0));
        _bodyNode!.add(_eyes!);
        root.add(_bodyNode!);
        _scene.root.add(root);
        _subject = root;
        _camera = widget.stage
            ? OrbitCamera(target: Vector3(0, 0.44, 0), elevation: 0.16, distance: 1.6, fovY: 0.55)
            : OrbitCamera(target: Vector3(0, 0.42, 0), elevation: 0.32, distance: 2.6, fovY: 0.55);
      case PreviewKind.dice:
        // Soft light from the viewer's side keeps every visible face readable.
        _scene.lighting.sunDirection
          ..setValues(-0.4, 0.8, 0.6)
          ..normalize();
        _scene.lighting
          ..ambient = 0.7
          ..diffuse = 0.4
          ..hemiGround = 0xFFD8D4DC;
        final node = SceneNode(mesh: DiceBuilder.build(widget.diceSkin!), shadowRadius: 0.5, position: Vector3(0, 0.6, 0));
        _scene.root.add(node);
        _subject = node;
        _camera = OrbitCamera(target: Vector3(0, 0.55, 0), elevation: 0.5, distance: 3.4, fovY: 0.6);
      case PreviewKind.board:
        final theme = widget.theme!;
        _scene.lighting
          ..skyTop = theme.skyTop
          ..skyBottom = theme.skyBottom
          ..fogColor = theme.fog
          ..fogMax = 0.5
          ..fogStart = 30
          ..fogEnd = 60
          ..hemiGround = theme.hemiGround;
        final env = EnvironmentBuilder(theme, density: 0.5).build();
        env.statics.forEach(_scene.root.add);
        for (final n in BoardBuilder(ClassicBoardGeometry(), theme).build(tileSegmentsHint: 0)) {
          _scene.root.add(n);
        }
        _camera = OrbitCamera(elevation: 0.75, distance: 30, fovY: 0.62, azimuth: -0.6);
        _subject = null;
    }
    _scene.markStaticDirty();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    _t += dt;
    final s = _subject;
    if (s != null) {
      final yaw = (widget.spin ? _t * 0.6 : math.sin(_t * 0.7) * (widget.showcase ? 0.18 : 0.35)) +
          (widget.showcase ? Preview3D._showcaseTurn[widget.characterId] ?? 0 : 0) +
          _drag;
      if (widget.kind == PreviewKind.dice) {
        s.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), yaw) * Quaternion.axisAngle(Vector3(1, 0, 1)..normalize(), 0.5);
        s.position.y = 0.6 + 0.08 * math.sin(_t * 2);
      } else {
        s.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), yaw);
        final body = _bodyNode!;
        if (!widget.showcase) {
          final hop = math.max(0.0, math.sin(_t * 2.2));
          body.position.y = kPedestalHeight + 0.08 * hop * hop;
        }
        final breathe = 1 + (widget.showcase ? 0.012 : 0.03) * math.sin(_t * 3);
        body.scale.setValues(1 / math.sqrt(breathe), breathe, 1 / math.sqrt(breathe));
        final blink = (_t % 3.2) < 0.13;
        _eyes!.scale.y = blink ? 0.12 : 1;
      }
    }
    _frame.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _raster.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return GestureDetector(
      onHorizontalDragUpdate: widget.kind == PreviewKind.board ? null : (d) => _drag += d.delta.dx * 0.02,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _PreviewPainter(this),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.state) : super(repaint: state._frame);
  final _Preview3DState state;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (state.widget.kind == PreviewKind.board) {
      // Fit board to the thumbnail.
      final aspect = size.width / size.height;
      state._camera.distance = aspect < 1 ? 30 / aspect : 27;
    }
    state._raster.pixelRatio = state._pixelRatio;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    state._raster.render(canvas, size, state._scene, state._camera);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter old) => true;
}
