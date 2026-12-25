import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../core/settings/app_settings.dart';
import '../../characters/domain/character_catalog.dart';
import '../../game/rendering/preview_scene.dart';
import '../../home/presentation/widgets/home_art.dart';
import '../../home/presentation/widgets/home_components.dart';
import '../domain/board_themes.dart';
import 'theme_thumbnail.dart';

/// Scarf colours used for the menu renders of each character. In a match the
/// scarf always shows the player's team colour instead.
const Map<String, int> kMenuScarf = {
  'panda': 0xFF3FAE4A,
  'bear': 0xFFE53935,
  'rabbit': 0xFFE53935,
  'fox': 0xFF2F80ED,
  'lion': 0xFFE53935,
  'tiger': 0xFF3FAE4A,
  'crocodile': 0xFFFFC21E,
  'penguin': 0xFF2F80ED,
  'elephant': 0xFFE53935,
  'monkey': 0xFF3FAE4A,
  'snowman': 0xFFE53935,
  'dinosaur': 0xFFFFC21E,
};

int menuScarf(String id) => kMenuScarf[id] ?? 0xFFE53935;

/// Characters, board themes and dice skins with live 3D previews.
/// All cosmetics are free and never affect gameplay.
class CustomizeScreen extends ConsumerStatefulWidget {
  const CustomizeScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  ConsumerState<CustomizeScreen> createState() => _CustomizeScreenState();
}

class _CustomizeScreenState extends ConsumerState<CustomizeScreen> {
  late int _tab = widget.initialTab.clamp(0, 2);

  void _cycle(int delta) {
    final n = ref.read(settingsProvider.notifier);
    final s = ref.read(settingsProvider);
    int step(int i, int len) => (i + delta) % len;
    switch (_tab) {
      case 0:
        const all = CharacterCatalog.all;
        final i = math.max(0, all.indexWhere((c) => c.id == s.characterId));
        n.update((x) => x.copyWith(characterId: all[step(i, all.length)].id));
      case 1:
        final all = BoardThemes.all;
        final i = math.max(0, all.indexWhere((t) => t.id == s.boardThemeId));
        n.update((x) => x.copyWith(boardThemeId: all[step(i, all.length)].id));
      default:
        final all = DiceSkin.all;
        final i = math.max(0, all.indexWhere((d) => d.id == s.diceSkinId));
        n.update((x) => x.copyWith(diceSkinId: all[step(i, all.length)].id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final pad = MediaQuery.paddingOf(context);
    final screen = MediaQuery.sizeOf(context);
    // Tablets follow the 1089 x 1445 mockup; phones use a 390-wide column.
    final wide = screen.width / screen.height > 0.62;
    final u = math.min(screen.width / 1089, screen.height / 1445);
    final cw = wide ? 806 * u : math.min(screen.width, 480.0);
    final k = wide ? 1.45 * u : (cw / 390).clamp(0.75, 1.3).toDouble();
    final side = wide ? 0.0 : 14 * k;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: toneBackdrop(const Color(0xFF6DB83F)),
        body: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/home_bg.jpg',
                color: toneImageTint,
                colorBlendMode: BlendMode.srcATop,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
              ),
            ),
            Positioned.fill(
              child: Center(
                child: SizedBox(
                  width: cw,
                  child: Column(
                    children: [
                      SizedBox(height: wide ? 20 * u : pad.top + 2 * k),
                      SizedBox(
                        width: wide ? 730 * u : cw - 20 * k,
                        child: SignHeader(k: wide ? k * 0.9 : k, title: 'Customize'),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: side),
                        child: Row(
                          children: [
                            for (final (i, label, icon, flex) in [
                              (0, 'Characters', Icons.pets_rounded, 28),
                              (1, 'Boards', Icons.grid_view_rounded, 25),
                              (2, 'Dice', Icons.casino_rounded, 23),
                            ]) ...[
                              if (i > 0) SizedBox(width: (wide ? 11 : 8) * k),
                              Expanded(
                                flex: flex,
                                child: _TabPill(
                                  label: label,
                                  icon: icon,
                                  selected: _tab == i,
                                  k: k,
                                  onTap: () => setState(() => _tab = i),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_tab == 1) ...[
                        SizedBox(height: 18 * k),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: side),
                          child: _BoardPreviewFrame(
                            theme: BoardThemes.byId(s.boardThemeId),
                            height: math.min(cw * 0.56, screen.height * 0.3),
                            k: k,
                          ),
                        ),
                        SizedBox(height: 8 * k),
                        Expanded(child: _boardList(s, k, side, pad.bottom)),
                      ] else ...[
                        SizedBox(
                          height: wide ? 482 * u : math.min(300 * k, screen.height * 0.34),
                          child: _Stage(tab: _tab, settings: s, k: k, onCycle: _cycle),
                        ),
                        SizedBox(height: 6 * k),
                        Expanded(
                          child: _tab == 0
                              ? _characterGrid(s, k, side, wide, pad.bottom)
                              : _diceGrid(s, k, side, wide, pad.bottom),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Top padding leaves room for the selected card's tick.
  EdgeInsets _gridPad(double k, double side, double bottom) => EdgeInsets.fromLTRB(side, 11 * k, side, bottom + 24 * k);

  Widget _characterGrid(AppSettings s, double k, double side, bool wide, double bottom) {
    final n = ref.read(settingsProvider.notifier);
    return GridView.count(
      padding: _gridPad(k, side, bottom),
      crossAxisCount: 4,
      mainAxisSpacing: 12 * k,
      crossAxisSpacing: (wide ? 14 : 10) * k,
      childAspectRatio: wide ? 0.96 : 0.8,
      children: [
        for (final c in CharacterCatalog.all)
          _ChoiceCard(
            label: c.name,
            labelSize: (wide ? 18.5 : 15) * k,
            selected: s.characterId == c.id,
            k: k,
            onTap: () => n.update((x) => x.copyWith(characterId: c.id)),
            child: Transform.scale(
              scale: 1.1,
              child: Portrait(characterId: c.id, teamColor: menuScarf(c.id), fit: BoxFit.contain, showcase: true),
            ),
          ),
      ],
    );
  }

  Widget _boardList(AppSettings s, double k, double side, double bottom) {
    final n = ref.read(settingsProvider.notifier);
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(side, 6 * k, side, bottom + 24 * k),
      itemCount: BoardThemes.all.length,
      separatorBuilder: (_, _) => SizedBox(height: 12 * k),
      itemBuilder: (context, i) {
        final t = BoardThemes.all[i];
        return _ThemeCard(
          theme: t,
          selected: s.boardThemeId == t.id,
          k: k,
          onTap: () => n.update((x) => x.copyWith(boardThemeId: t.id)),
        );
      },
    );
  }

  Widget _diceGrid(AppSettings s, double k, double side, bool wide, double bottom) {
    final n = ref.read(settingsProvider.notifier);
    return GridView.count(
      padding: _gridPad(k, side, bottom),
      crossAxisCount: 3,
      mainAxisSpacing: 12 * k,
      crossAxisSpacing: (wide ? 14 : 10) * k,
      childAspectRatio: 0.9,
      children: [
        for (final d in DiceSkin.all)
          _ChoiceCard(
            label: d.name,
            labelSize: (wide ? 18.5 : 15) * k,
            selected: s.diceSkinId == d.id,
            k: k,
            onTap: () => n.update((x) => x.copyWith(diceSkinId: d.id)),
            child: Center(
              child: _FlatDie(body: Color(d.body), pip: Color(d.pip), size: (wide ? 84 : 54) * k),
            ),
          ),
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.k,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final double k;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(22 * k);
    const base = Color(0xFF11115A);
    final ink = selected ? base : toneInk(base);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Semantics(
        selected: selected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 48 * k,
          padding: EdgeInsets.symmetric(horizontal: 8 * k),
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: selected
                  ? const [Color(0xFFFFE680), Color(0xFFFFC928), Color(0xFFF5A812)]
                  : [
                      toneSurface(const Color(0xFFEAF6FF)),
                      toneSurface(const Color(0xFFC5E3FA)),
                      toneSurface(const Color(0xFFA9D3F5)),
                    ],
            ),
            border: Border.all(color: selected ? const Color(0xFFFFF4B8) : toneRim(Colors.white), width: 2.5),
            boxShadow: [
              BoxShadow(
                color: selected ? const Color(0xFFD08A10) : toneSurface(const Color(0xFF7FA9CC)),
                offset: const Offset(0, 4),
              ),
              if (selected) BoxShadow(color: const Color(0xFFFFD84A).withValues(alpha: 0.7), blurRadius: 12),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22 * k, color: selected ? const Color(0xFF8A3A0A) : ink),
              SizedBox(width: 6 * k),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 17 * k, color: ink),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Big framed live 3D preview of the selected board theme.
class _BoardPreviewFrame extends StatelessWidget {
  const _BoardPreviewFrame({required this.theme, required this.height, required this.k});
  final BoardTheme theme;
  final double height;
  final double k;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(28 * k);
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: Colors.white, width: 4 * k),
        boxShadow: [
          BoxShadow(color: const Color(0xFFFFF6B0).withValues(alpha: 0.6), blurRadius: 16),
          BoxShadow(color: Colors.black.withValues(alpha: 0.3), offset: const Offset(0, 8), blurRadius: 12),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24 * k),
        child: Preview3D.board(theme: theme),
      ),
    );
  }
}

/// Wide board-theme row: painted thumbnail, name and description.
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.theme, required this.selected, required this.k, required this.onTap});
  final BoardTheme theme;
  final bool selected;
  final double k;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const base = Color(0xFF14213D);
    final ink = selected ? base : toneInk(base);
    final r = BorderRadius.circular(24 * k);
    final h = 100 * k;
    return Pressable(
      onTap: onTap,
      semanticLabel: theme.name,
      child: Semantics(
        selected: selected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: h,
          padding: EdgeInsets.all(7 * k),
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: selected
                  ? const [Color(0xFFFFF3B0), Color(0xFFFFE27A), Color(0xFFFFD54A)]
                  : [
                      toneSurface(Colors.white),
                      toneSurface(const Color(0xFFF2F5F7)),
                      toneSurface(const Color(0xFFE6ECEF)),
                    ],
            ),
            border: Border.all(
              color: selected ? const Color(0xFFFFC928) : toneRim(Colors.white),
              width: selected ? 3.5 : 3,
            ),
            boxShadow: [
              BoxShadow(
                color: selected ? const Color(0xFFD9A21C) : toneSurface(const Color(0xFFB4C2C8)),
                offset: const Offset(0, 5),
              ),
              if (selected) BoxShadow(color: const Color(0xFFFFE066).withValues(alpha: 0.8), blurRadius: 16),
              BoxShadow(color: Colors.black.withValues(alpha: 0.15), offset: const Offset(0, 9), blurRadius: 8),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: h * 1.35,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18 * k),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16 * k),
                  child: CustomPaint(painter: ThemeThumbnailPainter(theme.kind), child: const SizedBox.expand()),
                ),
              ),
              SizedBox(width: 14 * k),
              Expanded(
                child: ShrinkToFit(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          theme.name,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.w900,
                            fontSize: 19 * k,
                            color: ink,
                          ),
                        ),
                      ),
                      SizedBox(height: 3 * k),
                      Text(
                        themeDescription(theme.kind),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontWeight: FontWeight.w600,
                          fontSize: 13 * k,
                          color: ink,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (selected)
                Container(
                  width: 36 * k,
                  height: 36 * k,
                  margin: EdgeInsets.only(left: 6 * k, right: 4 * k),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF4FC85A), Color(0xFF1E8A2E)],
                    ),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.25), offset: const Offset(0, 3), blurRadius: 4),
                    ],
                  ),
                  child: Icon(Icons.check_rounded, color: Colors.white, size: 22 * k),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Marquee stage with the selected character or die, arrows and name plate.
class _Stage extends StatelessWidget {
  const _Stage({required this.tab, required this.settings, required this.k, required this.onCycle});
  final int tab;
  final AppSettings settings;
  final double k;
  final void Function(int delta) onCycle;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final name = switch (tab) {
      0 => CharacterCatalog.byId(s.characterId).name,
      _ => DiceSkin.byId(s.diceSkinId).name,
    };
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final stageW = w * 0.42;
        final stageH = stageW * 0.36;
        final stageTop = h - stageH - 4 * k;
        // The character stands on the stage and reaches up to the tabs.
        final feetY = stageTop + stageH * 0.17;
        final unit = (feetY - 5 * k) / Preview3D.showcaseHeight;
        final viewH = unit * Preview3D.showcaseSpan;
        final arrow = 56 * k;
        Widget arrowAt(double dx, {required bool left}) => Positioned(
          left: w / 2 + dx - arrow / 2,
          top: h * 0.49 - arrow / 2,
          child: ArrowButton(left: left, gold: true, size: arrow, onTap: () => onCycle(left ? -1 : 1)),
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: (w - stageW) / 2,
              top: stageTop,
              width: stageW,
              height: stageH,
              child: const CustomPaint(painter: StagePainter(rays: true)),
            ),
            if (tab == 0)
              Positioned(
                left: (w - viewH) / 2,
                width: viewH,
                top: feetY + unit * Preview3D.showcaseFloor - viewH,
                height: viewH,
                child: Preview3D.character(
                  characterId: s.characterId,
                  teamColor: menuScarf(s.characterId),
                  spin: false,
                  showcase: true,
                ),
              )
            else
              Positioned(
                left: (w - stageW) / 2,
                width: stageW,
                top: 12 * k,
                height: feetY,
                child: Preview3D.dice(diceSkin: DiceSkin.byId(s.diceSkinId)),
              ),
            arrowAt(-w * 0.285, left: true),
            arrowAt(w * 0.285, left: false),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: Container(
                  constraints: BoxConstraints(minWidth: stageW * 0.83),
                  padding: EdgeInsets.symmetric(horizontal: 20 * k, vertical: 2 * k),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22 * k),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFE8202A), Color(0xFFC40D16), Color(0xFFA00810)],
                    ),
                    border: Border.all(color: const Color(0xFFFFC83A), width: 2.4 * k),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        offset: Offset(0, 3 * k),
                        blurRadius: 5 * k,
                      ),
                    ],
                  ),
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: outlinedText(25 * k, shadow: const Color(0xFF5E0408)),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.label,
    required this.labelSize,
    required this.selected,
    required this.k,
    required this.onTap,
    required this.child,
  });
  final String label;
  final double labelSize;
  final bool selected;
  final double k;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(22 * k);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Semantics(
        selected: selected,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  borderRadius: r,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: selected
                        ? const [Color(0xFFFFE680), Color(0xFFFFC928), Color(0xFFF5A812)]
                        : [
                            toneSurface(Colors.white),
                            toneSurface(const Color(0xFFFFFBF2)),
                            toneSurface(const Color(0xFFFBF3E2)),
                          ],
                  ),
                  border: Border.all(color: selected ? const Color(0xFFFFF4B8) : toneRim(Colors.white), width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: selected ? const Color(0xFFD08A10) : toneSurface(const Color(0xFFD9C492)),
                      offset: const Offset(0, 5),
                    ),
                    if (selected) BoxShadow(color: const Color(0xFFFFD84A).withValues(alpha: 0.8), blurRadius: 14),
                    BoxShadow(color: Colors.black.withValues(alpha: 0.15), offset: const Offset(0, 8), blurRadius: 8),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(6 * k, 8 * k, 6 * k, 6 * k),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16 * k),
                        color: selected ? Colors.white.withValues(alpha: 0.18) : toneSurface(const Color(0xFFFAEBCF)),
                      ),
                      child: child,
                    ),
                  ),
                  SizedBox(height: 4 * k),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontWeight: FontWeight.w900,
                        fontSize: labelSize,
                        height: 1.2,
                        color: selected ? const Color(0xFF11115A) : toneInk(const Color(0xFF11115A)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Positioned(
                top: -8 * k,
                right: -6 * k,
                child: Container(
                  width: 30 * k,
                  height: 30 * k,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [Color(0xFF2FA63C), Color(0xFF0E7A1E)]),
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                  child: Icon(Icons.check_rounded, color: Colors.white, size: 20 * k),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Front-facing die showing five, in a skin's colours.
class _FlatDie extends StatelessWidget {
  const _FlatDie({required this.body, required this.pip, required this.size});
  final Color body;
  final Color pip;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.22),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(body, Colors.white, 0.35)!, body, Color.lerp(body, Colors.black, 0.25)!],
      ),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), offset: const Offset(0, 4), blurRadius: 5)],
    ),
    child: Stack(
      children: [
        for (final a in const [
          Alignment(-0.55, -0.55),
          Alignment(0.55, -0.55),
          Alignment.center,
          Alignment(-0.55, 0.55),
          Alignment(0.55, 0.55),
        ])
          Align(
            alignment: a,
            child: Container(
              width: size * 0.18,
              height: size * 0.18,
              decoration: BoxDecoration(shape: BoxShape.circle, color: pip),
            ),
          ),
      ],
    ),
  );
}
