import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/app/app.dart';
import 'package:ludo_3d/core/audio/audio_service.dart';
import 'package:ludo_3d/core/settings/app_settings.dart';
import 'package:ludo_3d/features/customization/presentation/customize_screen.dart';
import 'package:ludo_3d/features/game/application/match_config.dart';
import 'package:ludo_3d/features/game/domain/board_geometry/classic_board.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/domain/rules/rules_engine.dart';
import 'package:ludo_3d/features/game/presentation/game_overlays.dart';
import 'package:ludo_3d/features/game/presentation/game_screen.dart';
import 'package:ludo_3d/features/game/presentation/match_setup_screen.dart';
import 'package:ludo_3d/features/home/presentation/home_screen.dart';
import 'package:ludo_3d/features/home/presentation/mode_select_screen.dart';
import 'package:ludo_3d/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:ludo_3d/features/multiplayer/presentation/lan_screen.dart';
import 'package:ludo_3d/features/profile/presentation/profile_screen.dart';
import 'package:ludo_3d/features/settings/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every main screen must lay out without overflowing on small phones up to
/// large tablets, also with a larger system font.
void main() {
  final game = MatchConfig(
    mode: MatchMode.passAndPlay,
    rules: LudoRules.classic,
    seats: [
      for (final c in PlayerColor.values)
        PlayerSeat(color: c, name: 'Longest Name 16c', controller: SeatController.human, characterId: 'rabbit'),
    ],
  );
  final finished = RulesEngine(ClassicBoardGeometry())
      .newGame(game.seats, game.rules)
      .copyWith(finishOrder: PlayerColor.values);
  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'home with saved match': () => const HomeScreen(),
    'mode select': () => const ModeSelectScreen(),
    'setup vs computer': () => const MatchSetupScreen(mode: MatchMode.vsComputer),
    'setup pass and play': () => const MatchSetupScreen(mode: MatchMode.passAndPlay),
    'characters': () => const CustomizeScreen(initialTab: 0),
    'boards': () => const CustomizeScreen(initialTab: 1),
    'dice': () => const CustomizeScreen(initialTab: 2),
    'leaderboard': () => const LeaderboardScreen(),
    'leaderboard with records': () => const LeaderboardScreen(),
    'profile': () => const ProfileScreen(),
    'settings': () => const SettingsScreen(),
    'wifi': () => const LanScreen(),
    'game': () => GameScreen(config: game),
    'victory': () => Scaffold(
          body: VictoryOverlay(
            state: finished,
            standings: finished.players,
            finish: 57,
            onHome: () {},
            onAgain: () {},
          ),
        ),
    'handover': () => Scaffold(body: HandoverOverlay(player: finished.players.first, onReady: () {})),
    'game menu': () => Builder(
          builder: (context) => TextButton(
            onPressed: () => showGameMenu(context, rules: LudoRules.indianClassic),
            child: const Text('open menu'),
          ),
        ),
  };
  // Logical size, and top/bottom safe areas.
  const devices = <(Size, double, double)>[
    (Size(320, 568), 20, 0),
    (Size(360, 640), 24, 0),
    (Size(390, 844), 47, 34),
    (Size(430, 932), 59, 34),
    (Size(600, 960), 24, 0),
    (Size(744, 1133), 24, 20),
    (Size(820, 1180), 24, 20),
    (Size(1032, 1376), 24, 20),
  ];

  setUpAll(() async {
    final font = FontLoader('Nunito')..addFont(rootBundle.load('assets/fonts/Nunito.ttf'));
    await font.load();
  });

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name fits every screen size', (tester) async {
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.view.devicePixelRatio = 1;
      final problems = <String>[];
      final report = FlutterError.onError;
      late String where;
      FlutterError.onError = (d) =>
          d.toString().contains('overflowed') ? problems.add('$where: ${d.exceptionAsString()} ${RegExp(r'[\w/]+\.dart:\d+').firstMatch(d.toString())?[0]}') : report?.call(d);
      for (final (size, top, bottom) in devices) {
        for (final scale in [1.0, 1.3]) {
          where = '${size.width.toInt()}x${size.height.toInt()} text x$scale';
          tester.view.physicalSize = size;
          tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          SharedPreferences.setMockInitialValues({
            if (name.contains('saved')) 'savedMatch.v1': jsonEncode({'config': game.toJson()}),
            if (name.contains('records'))
              'stats.v1': '{"games":2400,"wins":1100,"captures":6300,"sixes":14000,"tokensHome":7100}',
            'settings.v1': '{"playerName":"Longest Name 16c"}',
          });
          final prefs = await SharedPreferences.getInstance();
          await tester.pumpWidget(ProviderScope(
            overrides: [
              localStoreProvider.overrideWithValue(LocalStore(prefs)),
              audioServiceProvider.overrideWithValue(AudioService(enabled: false)),
            ],
            child: HoppyLudoApp(home: build()),
          ));
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          if (name == 'game menu') {
            await tester.tap(find.text('open menu'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text('RESUME'), findsOneWidget);
          }
          if (name.contains('saved')) expect(find.text('Resume match'), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        }
      }
      FlutterError.onError = report;
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
