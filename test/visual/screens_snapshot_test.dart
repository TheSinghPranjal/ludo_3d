// Renders menu screens to PNGs in build/snapshots/ for visual comparison
// with the design mockups. Run: flutter test test/visual/screens_snapshot_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/app/app.dart';
import 'package:ludo_3d/app/widgets.dart';
import 'package:ludo_3d/core/audio/audio_service.dart';
import 'package:ludo_3d/core/settings/app_settings.dart';
import 'package:ludo_3d/features/customization/presentation/customize_screen.dart';
import 'package:ludo_3d/features/game/application/match_config.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/presentation/game_overlays.dart';
import 'package:ludo_3d/features/game/presentation/game_screen.dart';
import 'package:ludo_3d/features/game/presentation/match_setup_screen.dart';
import 'package:ludo_3d/features/home/presentation/home_screen.dart';
import 'package:ludo_3d/features/home/presentation/mode_select_screen.dart';
import 'package:ludo_3d/features/game/domain/board_geometry/classic_board.dart';
import 'package:ludo_3d/features/game/domain/rules/rules_engine.dart';
import 'package:ludo_3d/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:ludo_3d/features/multiplayer/presentation/lan_screen.dart';
import 'package:ludo_3d/features/profile/presentation/profile_screen.dart';
import 'package:ludo_3d/features/settings/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  final nunito = FontLoader('Nunito')..addFont(rootBundle.load('assets/fonts/Nunito.ttf'));
  await nunito.load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'mode_select': () => const ModeSelectScreen(),
    'customize': () => const CustomizeScreen(initialTab: 0),
    'customize_boards': () => const CustomizeScreen(initialTab: 1),
    'match_setup': () => const MatchSetupScreen(mode: MatchMode.vsComputer),
    'game': () => GameScreen(
          config: MatchConfig(
            mode: MatchMode.vsComputer,
            rules: LudoRules.classic,
            seats: const [
              PlayerSeat(color: PlayerColor.red, name: 'Player', controller: SeatController.human, characterId: 'rabbit'),
              PlayerSeat(color: PlayerColor.green, name: 'Panda AI', controller: SeatController.ai, characterId: 'panda'),
              PlayerSeat(color: PlayerColor.yellow, name: 'Fox AI', controller: SeatController.ai, characterId: 'fox'),
              PlayerSeat(color: PlayerColor.blue, name: 'Lion AI', controller: SeatController.ai, characterId: 'lion'),
            ],
          ),
        ),
  };
  screens['settings'] = () => const SettingsScreen();
  screens['settings_ipad'] = () => const SettingsScreen();
  screens['customize_dino'] = () => const CustomizeScreen();
  screens['customize_dice'] = () => const CustomizeScreen(initialTab: 2);
  screens['customize_ipad'] = () => const CustomizeScreen();
  screens['customize_boards_ipad'] = () => const CustomizeScreen(initialTab: 1);
  screens['customize_dice_ipad'] = () => const CustomizeScreen(initialTab: 2);
  for (final suffix in ['', '_ipad']) {
    screens['leaderboard$suffix'] = () => const LeaderboardScreen();
    screens['leaderboard_records$suffix'] = () => const LeaderboardScreen();
    screens['profile$suffix'] = () => const ProfileScreen();
  }
  // Waiting for the player to pick a token, with the arrows and turn clock.
  for (final suffix in ['', '_ipad']) {
    screens['game_select$suffix'] = () {
      final config = (screens['game']!() as GameScreen).config;
      final engine = RulesEngine(ClassicBoardGeometry());
      final s = engine.newGame(config.seats, config.rules);
      final players = [s.players.first.copyWith(tokens: [4, 17, -1, -1]), ...s.players.skip(1)];
      return GameScreen(config: config, resumeState: engine.applyRoll(s.copyWith(players: players), 6).state);
    };
  }
  // Two players are done; the other two play for third place.
  for (final suffix in ['', '_ipad']) {
    screens['game_places$suffix'] = () {
      final config = (screens['game']!() as GameScreen).config;
      final engine = RulesEngine(ClassicBoardGeometry());
      final s = engine.newGame(config.seats, config.rules);
      final home = List.filled(4, engine.finish);
      return GameScreen(
        config: config,
        resumeState: s.copyWith(
          players: [
            for (final p in s.players)
              p.color == PlayerColor.green || p.color == PlayerColor.blue ? p.copyWith(tokens: home) : p,
          ],
          finishOrder: [PlayerColor.blue, PlayerColor.green],
        ),
      );
    };
  }
  screens['game_menu'] = screens['game']!;
  screens['game_menu_ipad'] = screens['game']!;
  screens['game_ipad'] = screens['game']!;
  screens['home_ipad'] = () => const HomeScreen();
  screens['home_resume'] = () => const HomeScreen();
  screens['home_resume_ipad'] = () => const HomeScreen();
  screens['pass_play'] = () => const MatchSetupScreen(mode: MatchMode.passAndPlay);
  screens['match_setup_ipad'] = () => const MatchSetupScreen(mode: MatchMode.vsComputer);
  screens['pass_play_ipad'] = () => const MatchSetupScreen(mode: MatchMode.passAndPlay);
  // Every screen again in dark mode, plus the ones only checked there.
  screens['wifi_dark'] = () => const LanScreen();
  screens['privacy_dark'] = () => const SettingsScreen();
  screens['victory_dark'] = () {
    final config = (screens['game']!() as GameScreen).config;
    final state = RulesEngine(ClassicBoardGeometry())
        .newGame(config.seats, config.rules)
        .copyWith(finishOrder: PlayerColor.values);
    return Scaffold(
      body: VictoryOverlay(state: state, standings: state.players, finish: 57, onHome: () {}, onAgain: () {}),
    );
  };
  for (final name in [
    'home', 'mode_select', 'customize', 'customize_boards', 'customize_dice', 'match_setup', 'pass_play', 'settings',
    'leaderboard', 'leaderboard_records', 'profile', 'game', 'game_menu', //
  ]) {
    screens['${name}_dark'] = screens[name]!;
  }
  for (final e in screens.entries) {
    testWidgets('snapshot ${e.key}', (tester) async {
      final ipad = e.key.endsWith('_ipad');
      tester.view.physicalSize = ipad ? const Size(2064, 2752) : const Size(1170, 2532);
      tester.view.devicePixelRatio = ipad ? 2 : 3;
      tester.view.padding = ipad ? const FakeViewPadding(top: 48, bottom: 40) : const FakeViewPadding(top: 141, bottom: 102);
      addTearDown(tester.view.reset);
      await tester.runAsync(_loadFonts);
      CharacterPortraits.clearCache();
      SharedPreferences.setMockInitialValues({
        if (e.key.contains('records'))
          'stats.v1': '{"games":24,"wins":11,"captures":63,"sixes":140,"tokensHome":71}',
        if (e.key.contains('resume')) 'savedMatch.v1': '{}',
        if (e.key.endsWith('_dark')) 'settings.v1': '{"themeMode":"dark"}',
        if (e.key == 'customize_dino') 'settings.v1': '{"characterId":"dinosaur"}',
      });
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(LocalStore(prefs)),
            audioServiceProvider.overrideWithValue(AudioService(enabled: false)),
          ],
          child: HoppyLudoApp(home: e.value()),
        ),
      ));
      // Let async portraits / images resolve.
      for (var i = 0; i < (e.key.startsWith('game') ? 40 : 6); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        // Game frames add up to a moment when the turn highlight is lit.
        await tester.pump(Duration(milliseconds: e.key.startsWith('game') ? 26 : 16));
      }
      for (final el in find.byType(Image).evaluate()) {
        await tester.runAsync(() => precacheImage((el.widget as Image).image, el));
      }
      if (e.key.startsWith('game_menu')) {
        await tester.tap(find.byIcon(Icons.menu_rounded));
        await tester.pump();
      }
      if (e.key == 'privacy_dark') {
        await tester.ensureVisible(find.text('Privacy'));
        await tester.tap(find.text('Privacy'));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('build/snapshots/screen_${e.key}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 16));
    });
  }
}
