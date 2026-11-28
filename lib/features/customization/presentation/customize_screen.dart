import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';
import '../../characters/domain/character_catalog.dart';
import '../../game/rendering/preview_scene.dart';
import '../domain/board_themes.dart';

/// Characters, board themes and dice skins with live 3D previews.
/// All cosmetics are free and never affect gameplay.
class CustomizeScreen extends ConsumerStatefulWidget {
  const CustomizeScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  ConsumerState<CustomizeScreen> createState() => _CustomizeScreenState();
}

class _CustomizeScreenState extends ConsumerState<CustomizeScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this, initialIndex: widget.initialTab);

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    return MenuScaffold(
      title: 'Customize',
      child: Column(
        children: [
          TabBar(
            controller: _tabs,
            labelStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 15),
            indicatorColor: AppColors.leaf,
            labelColor: AppColors.ink,
            tabs: const [Tab(text: 'Characters'), Tab(text: 'Boards'), Tab(text: 'Dice')],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              height: 230,
              decoration: BoxDecoration(
                color: AppColors.meadowDeep,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.ink, width: 2),
              ),
              clipBehavior: Clip.antiAlias,
              child: switch (_tabs.index) {
                0 => Preview3D.character(characterId: s.characterId),
                1 => Preview3D.board(theme: BoardThemes.byId(s.boardThemeId)),
                _ => Preview3D.dice(diceSkin: DiceSkin.byId(s.diceSkinId)),
              },
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                GridView.count(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  crossAxisCount: 4,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.8,
                  children: [
                    for (final c in CharacterCatalog.all)
                      _Choice(
                        selected: s.characterId == c.id,
                        label: c.name,
                        onTap: () => notifier.update((x) => x.copyWith(characterId: c.id)),
                        child: CharacterAvatar(characterId: c.id, color: AppColors.leaf, size: 58),
                      ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final t in BoardThemes.all)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ChunkyCard(
                          onTap: () => notifier.update((x) => x.copyWith(boardThemeId: t.id)),
                          color: s.boardThemeId == t.id ? AppColors.sun : Colors.white,
                          padding: const EdgeInsets.all(10),
                          semanticLabel: t.name,
                          child: Row(children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(t.skyTop), Color(t.ground)],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(t.name, style: Theme.of(context).textTheme.titleMedium)),
                            if (s.boardThemeId == t.id) const Icon(Icons.check_circle_rounded, color: AppColors.leaf),
                          ]),
                        ),
                      ),
                    const Text('Themes change the scenery, materials and lighting only — the board layout and rules are identical.',
                        style: TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w600)),
                  ],
                ),
                GridView.count(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.1,
                  children: [
                    for (final d in DiceSkin.all)
                      _Choice(
                        selected: s.diceSkinId == d.id,
                        label: d.name,
                        onTap: () => notifier.update((x) => x.copyWith(diceSkinId: d.id)),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Color(d.body),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.ink, width: 1.5),
                          ),
                          child: Center(
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: Color(d.pip)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.label, required this.onTap, required this.child});
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: selected ? AppColors.sun : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? AppColors.ink : AppColors.line, width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              child,
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
