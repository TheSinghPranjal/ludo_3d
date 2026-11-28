import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../../../core/settings/app_settings.dart';
import '../../characters/domain/character_catalog.dart';
import '../../customization/domain/board_themes.dart';
import '../application/match_config.dart';
import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';
import '../domain/rules/ludo_rules.dart';
import 'game_screen.dart';

class _SeatDraft {
  _SeatDraft({required this.name, required this.characterId, required this.controller});
  String name;
  String characterId;
  SeatController controller;
}

/// Player count, characters, team colours, human/AI and difficulty.
class MatchSetupScreen extends ConsumerStatefulWidget {
  const MatchSetupScreen({super.key, required this.mode});
  final MatchMode mode;

  @override
  ConsumerState<MatchSetupScreen> createState() => _MatchSetupScreenState();
}

class _MatchSetupScreenState extends ConsumerState<MatchSetupScreen> {
  int _players = 4;
  AiDifficulty _difficulty = AiDifficulty.medium;
  late RulesPreset _preset;
  late String _themeId;
  int _humanSeat = 0; // which colour the main player takes (vs computer)
  final Map<PlayerColor, _SeatDraft> _drafts = {};

  static const _defaultChars = ['panda', 'fox', 'lion', 'penguin'];

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider);
    _preset = s.rulesPreset;
    _themeId = s.boardThemeId;
    final pool = [s.characterId, ..._defaultChars.where((c) => c != s.characterId)];
    for (var i = 0; i < 4; i++) {
      final color = PlayerColor.values[i];
      final human = widget.mode == MatchMode.passAndPlay || i == 0;
      _drafts[color] = _SeatDraft(
        name: widget.mode == MatchMode.passAndPlay
            ? (i == 0 ? s.playerName : 'Player ${i + 1}')
            : (i == 0 ? s.playerName : '${CharacterCatalog.byId(pool[i]).name} AI'),
        characterId: pool[i],
        controller: human ? SeatController.human : SeatController.ai,
      );
    }
  }

  List<PlayerColor> get _colors => MatchConfig.colorsFor(_players);

  MatchConfig _buildConfig() {
    final settings = ref.read(settingsProvider);
    final colors = _colors;
    final seats = <PlayerSeat>[];
    for (var i = 0; i < colors.length; i++) {
      final c = colors[i];
      final d = _drafts[PlayerColor.values[i]]!;
      var controller = d.controller;
      var name = d.name.trim().isEmpty ? c.label : d.name.trim();
      if (widget.mode == MatchMode.vsComputer) {
        controller = i == _humanSeat ? SeatController.human : SeatController.ai;
        name = controller == SeatController.human
            ? settings.playerName
            : '${CharacterCatalog.byId(d.characterId).name} AI';
      }
      seats.add(PlayerSeat(
        color: c,
        name: name,
        controller: controller,
        characterId: d.characterId,
        difficulty: _difficulty,
      ));
    }
    return MatchConfig(
      mode: widget.mode,
      seats: seats,
      rules: LudoRules.forPreset(_preset, custom: settings.customRules),
      themeId: _themeId,
      diceSkinId: settings.diceSkinId,
    );
  }

  Future<void> _pickCharacter(int seatIndex) async {
    final draft = _drafts[PlayerColor.values[seatIndex]]!;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.meadow,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Choose a character', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  for (final c in CharacterCatalog.all)
                    InkWell(
                      onTap: () => Navigator.pop(context, c.id),
                      borderRadius: BorderRadius.circular(16),
                      child: Column(
                        children: [
                          CharacterAvatar(
                            characterId: c.id,
                            color: Color(_colors[seatIndex].argb),
                            size: 56,
                            active: c.id == draft.characterId,
                          ),
                          Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) setState(() => draft.characterId = picked);
  }

  @override
  Widget build(BuildContext context) {
    final vsAi = widget.mode == MatchMode.vsComputer;
    final colors = _colors;
    return MenuScaffold(
      title: vsAi ? 'Play with Computer' : 'Pass & Play',
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: BigButton(
          label: 'START MATCH',
          onPressed: () {
            ref.read(localStoreProvider).clearSavedMatch();
            Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => GameScreen(config: _buildConfig())));
          },
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          const SectionLabel('Players'),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 2, label: Text('2')),
              ButtonSegment(value: 3, label: Text('3')),
              ButtonSegment(value: 4, label: Text('4')),
            ],
            selected: {_players},
            onSelectionChanged: (v) => setState(() {
              _players = v.first;
              if (_humanSeat >= _players) _humanSeat = 0;
            }),
          ),
          SectionLabel(vsAi ? 'Seats · tap a seat to play as it, tap the avatar to change character' : 'Seats'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: vsAi ? 1.05 : 0.9,
            children: [
              for (var i = 0; i < colors.length; i++) _seatCard(i, colors[i], vsAi),
            ],
          ),
          if (vsAi) ...[
            const SectionLabel('AI difficulty'),
            SegmentedButton<AiDifficulty>(
              segments: const [
                ButtonSegment(value: AiDifficulty.easy, label: Text('Easy')),
                ButtonSegment(value: AiDifficulty.medium, label: Text('Medium')),
                ButtonSegment(value: AiDifficulty.hard, label: Text('Hard')),
              ],
              selected: {_difficulty},
              onSelectionChanged: (v) => setState(() => _difficulty = v.first),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('AI uses the same fair dice as you — difficulty only changes how well it chooses moves.',
                  style: TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w600, fontSize: 12.5)),
            ),
          ],
          const SectionLabel('Rules'),
          SegmentedButton<RulesPreset>(
            segments: const [
              ButtonSegment(value: RulesPreset.classic, label: Text('Classic')),
              ButtonSegment(value: RulesPreset.indianClassic, label: Text('Indian')),
              ButtonSegment(value: RulesPreset.custom, label: Text('Custom')),
            ],
            selected: {_preset},
            onSelectionChanged: (v) => setState(() => _preset = v.first),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              LudoRules.forPreset(_preset, custom: ref.watch(settingsProvider).customRules).describe().join(' · '),
              style: const TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
          ),
          const SectionLabel('Board'),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final t in BoardThemes.all)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                      selected: _themeId == t.id,
                      onSelected: (_) => setState(() => _themeId = t.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _seatCard(int i, PlayerColor color, bool vsAi) {
    final d = _drafts[PlayerColor.values[i]]!;
    final c = Color(color.argb);
    final isHuman = vsAi ? i == _humanSeat : true;
    return ChunkyCard(
      borderColor: c,
      onTap: vsAi ? () => setState(() => _humanSeat = i) : null,
      padding: const EdgeInsets.all(10),
      semanticLabel: '${color.label} seat',
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => _pickCharacter(i),
            child: CharacterAvatar(characterId: d.characterId, color: c, size: 62, active: isHuman),
          ),
          const SizedBox(height: 4),
          if (vsAi)
            Text(isHuman ? 'You · ${color.label}' : 'AI · ${color.label}',
                style: const TextStyle(fontWeight: FontWeight.w900))
          else
            SizedBox(
              height: 40,
              child: TextFormField(
                initialValue: d.name,
                textAlign: TextAlign.center,
                maxLength: 14,
                style: const TextStyle(fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  counterText: '',
                  isDense: true,
                  labelText: '${color.label} name',
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => d.name = v,
              ),
            ),
          Text(CharacterCatalog.byId(d.characterId).name,
              style: const TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w700, fontSize: 12)),
        ],
      ),
    );
  }
}
