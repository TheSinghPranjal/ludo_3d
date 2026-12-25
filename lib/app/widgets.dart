import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import 'tone.dart';
import '../core/audio/audio_service.dart';
import '../features/characters/domain/character_catalog.dart';
import '../features/characters/rendering/character_builder.dart';
import '../features/game/rendering/engine/camera.dart';
import '../features/game/rendering/engine/rasterizer.dart';
import '../features/game/rendering/engine/scene.dart';
import '../features/game/rendering/preview_scene.dart';
import 'theme.dart';

/// Rounded, slightly bouncy tappable card used across menus.
class ChunkyCard extends ConsumerStatefulWidget {
  const ChunkyCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.borderColor,
    this.padding = const EdgeInsets.all(16),
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final EdgeInsets padding;
  final String? semanticLabel;

  @override
  ConsumerState<ChunkyCard> createState() => _ChunkyCardState();
}

class _ChunkyCardState extends ConsumerState<ChunkyCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final color = widget.color ?? toneSurface(Colors.white);
    final borderColor = widget.borderColor ?? toneRim(AppColors.ink);
    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                ref.read(audioServiceProvider).play(Sfx.click);
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: widget.padding,
            decoration: BoxDecoration(
              color: enabled ? color : color.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: borderColor.withValues(alpha: enabled ? 1 : 0.35), width: 2),
              boxShadow: [
                BoxShadow(
                  color: borderColor.withValues(alpha: enabled ? 1 : 0.3),
                  offset: Offset(0, _down ? 1 : 4),
                ),
              ],
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Big primary call-to-action.
class BigButton extends ConsumerWidget {
  const BigButton({super.key, required this.label, required this.onPressed, this.color = AppColors.leaf, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ChunkyCard(
      onTap: onPressed,
      color: color,
      borderColor: Color.lerp(color, Colors.black, 0.45)!,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      semanticLabel: label,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, color: Colors.white, size: 26), const SizedBox(width: 10)],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style:
                      const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders a character portrait once with the 3D engine and caches it.
class CharacterPortraits {
  static final Map<String, Future<ui.Image>> _cache = {};

  /// Drops cached portraits (tests: futures must not outlive their test).
  static void clearCache() => _cache.clear();

  /// Smooth, softly lit portrait framed like [Preview3D]'s showcase view.
  static Future<ui.Image> showcase(String characterId, int teamColor, {int size = 480}) =>
      _cache.putIfAbsent('showcase|$characterId|$teamColor|$size', () async {
        final parts = Preview3D.showcaseScene(characterId, teamColor);
        final scene = Scene(lighting: parts.lighting)..root.add(parts.root);
        final rec = ui.PictureRecorder();
        final r = Rasterizer()..render(ui.Canvas(rec), ui.Size.square(size.toDouble()), scene, parts.camera);
        final img = await rec.endRecording().toImage(size, size);
        r.dispose();
        return img;
      });

  static Future<ui.Image> get(String characterId, int teamColor, {int size = 160, bool pedestal = true}) {
    final key = '$characterId|$teamColor|$size|$pedestal';
    return _cache.putIfAbsent(key, () async {
      final scene = Scene();
      scene.lighting
        ..skyTop = 0x00000000
        ..skyBottom = 0x00000000
        ..fogColor = 0x00000000
        ..fogMax = 0;
      final m = CharacterBuilder.build(CharacterCatalog.byId(characterId), teamColor, Detail.medium);
      final body = SceneNode(mesh: m.body, position: vm.Vector3(0, kPedestalHeight, 0))
        ..add(SceneNode(mesh: m.eyes, position: vm.Vector3(0, m.eyeY, 0)));
      scene.root.add(SceneNode(mesh: pedestal ? m.pedestal : null)..add(body));
      final cam = pedestal
          ? OrbitCamera(target: vm.Vector3(0, 0.6, 0), elevation: 0.2, distance: 1.55, fovY: 0.6)
          : OrbitCamera(target: vm.Vector3(0, 0.43, 0), elevation: 0.15, distance: 1.45, fovY: 0.6);
      final rec = ui.PictureRecorder();
      final r = Rasterizer();
      r.render(ui.Canvas(rec), ui.Size(size.toDouble(), size.toDouble()), scene, cam);
      final img = await rec.endRecording().toImage(size, size);
      r.dispose();
      return img;
    });
  }
}

/// Circular avatar with the character's 3D portrait and a team-colour ring.
class CharacterAvatar extends StatefulWidget {
  const CharacterAvatar({super.key, required this.characterId, required this.color, this.size = 48, this.active = false});
  final String characterId;
  final Color color;
  final double size;
  final bool active;

  @override
  State<CharacterAvatar> createState() => _CharacterAvatarState();
}

class _CharacterAvatarState extends State<CharacterAvatar> {
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CharacterAvatar old) {
    super.didUpdateWidget(old);
    if (old.characterId != widget.characterId || old.color != widget.color) _load();
  }

  void _load() {
    final id = widget.characterId;
    unawaited(CharacterPortraits.get(id, widget.color.toARGB32()).then((img) {
      if (mounted && id == widget.characterId) setState(() => _img = img);
    }));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: s,
      height: s,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color.lerp(widget.color, Colors.white, 0.75),
        border: Border.all(color: widget.color, width: widget.active ? 4 : 3),
        boxShadow: widget.active ? [BoxShadow(color: widget.color.withValues(alpha: 0.6), blurRadius: 12)] : null,
      ),
      child: ClipOval(
        child: _img == null
            ? Center(
                child: Text(CharacterCatalog.byId(widget.characterId).name[0],
                    style: TextStyle(fontWeight: FontWeight.w900, color: widget.color, fontSize: s * 0.4)))
            : RawImage(image: _img, fit: BoxFit.cover),
      ),
    );
  }
}

/// Simple screen scaffold with back button and title.
class MenuScaffold extends StatelessWidget {
  const MenuScaffold({super.key, required this.title, required this.child, this.actions, this.bottom});
  final String title;
  final Widget child;
  final List<Widget>? actions;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: actions,
        leading: Navigator.of(context).canPop()
            ? Padding(
                padding: const EdgeInsets.only(left: 8),
                child: IconButton.outlined(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              )
            : null,
      ),
      body: SafeArea(top: false, child: child),
      bottomNavigationBar: bottom == null ? null : SafeArea(child: bottom!),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}
