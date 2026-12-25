import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/app/app.dart';
import 'package:ludo_3d/core/audio/audio_service.dart';
import 'package:ludo_3d/core/settings/app_settings.dart';
import 'package:ludo_3d/features/game/application/match_config.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/presentation/game_screen.dart';
import 'package:ludo_3d/features/home/presentation/home_screen.dart';
import 'package:ludo_3d/features/home/presentation/mode_select_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Widget> app(Widget home) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(LocalStore(prefs)),
      audioEnabledProvider.overrideWithValue(false),
    ],
    child: HoppyLudoApp(home: home),
  );
}

Future<void> frames(WidgetTester tester, int n) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('home screen shows main menu and navigates to mode select', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await app(const HomeScreen()));
    await frames(tester, 5);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('Wi-Fi Play'), findsOneWidget);
    expect(find.text('Pass & Play'), findsOneWidget);
    await tester.tap(find.text('PLAY'));
    await frames(tester, 30);
    expect(find.text('Play with Computer'), findsOneWidget);
    expect(find.text('Pass & Play'), findsOneWidget);
    await tester.tap(find.text('Play with Computer'));
    await frames(tester, 30);
    expect(find.text('START MATCH'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
  });

  testWidgets('pause menu: music and effects can be muted, restored and lowered', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final config = MatchConfig(
      mode: MatchMode.passAndPlay,
      rules: LudoRules.classic,
      seats: const [
        PlayerSeat(color: PlayerColor.red, name: 'Me', controller: SeatController.human, characterId: 'panda'),
        PlayerSeat(color: PlayerColor.yellow, name: 'You', controller: SeatController.human, characterId: 'fox'),
      ],
    );
    await tester.pumpWidget(await app(GameScreen(config: config)));
    await frames(tester, 30);
    final scope = ProviderScope.containerOf(tester.element(find.byType(GameScreen)));
    AppSettings settings() => scope.read(settingsProvider);
    final audio = scope.read(audioServiceProvider);

    await tester.tap(find.byIcon(Icons.menu_rounded));
    await frames(tester, 30);
    expect(find.text('Paused'), findsOneWidget);
    final before = settings().musicVolume;
    await tester.tap(find.byTooltip('Turn off music'));
    await frames(tester, 3);
    expect(settings().musicVolume, 0);
    expect(audio.musicVolume, 0, reason: 'applies at once');
    expect(settings().sfxVolume, greaterThan(0));
    await tester.tap(find.byTooltip('Turn on music'));
    await frames(tester, 3);
    expect(settings().musicVolume, before);

    final slider = tester.getRect(find.byType(Slider).first);
    await tester.tapAt(Offset(slider.left + slider.width * 0.2, slider.center.dy));
    await frames(tester, 3);
    expect(audio.musicVolume, closeTo(0.2, 0.051));

    await tester.tap(find.text('RESUME'));
    await frames(tester, 30);
    expect(find.text('Paused'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('game screen loads the 3D board, rolls on tap and locks input while rolling', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final config = MatchConfig(
      mode: MatchMode.vsComputer,
      rules: LudoRules.classic,
      seats: const [
        PlayerSeat(color: PlayerColor.red, name: 'Me', controller: SeatController.human, characterId: 'panda'),
        PlayerSeat(color: PlayerColor.yellow, name: 'Fox AI', controller: SeatController.ai, characterId: 'fox'),
      ],
    );
    await tester.pumpWidget(await app(GameScreen(config: config)));
    await frames(tester, 60);
    expect(find.text('ROLL'), findsOneWidget);
    expect(find.textContaining('Roll the dice'), findsOneWidget);
    await tester.tap(find.text('ROLL'));
    await frames(tester, 3);
    expect(find.text('ROLL'), findsNothing, reason: 'input locked while the dice rolls');
    await frames(tester, 200);
    expect(find.textContaining('rolled'), findsWidgets);
    // Leave the screen cleanly (renderer + controller disposal).
    await tester.pumpWidget(const SizedBox());
    await frames(tester, 2);
  });

  testWidgets('settings screen shows rules and quality presets', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await app(const HomeScreen()));
    await frames(tester, 3);
    await tester.tap(find.byTooltip('Settings'));
    await frames(tester, 30);
    expect(find.text('Graphics quality'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Roll a 6 to bring a token out'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Classic'), findsOneWidget);
    expect(find.textContaining('Roll a 6 to bring a token out'), findsOneWidget);
  });

  testWidgets('profile saves the edited name; leaderboard shows it and starts a match', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await app(const HomeScreen()));
    await frames(tester, 3);
    await tester.tap(find.text('Profile'));
    await frames(tester, 30);
    expect(find.text('6/16'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Asha The Great Ludo Champion');
    await frames(tester, 3);
    expect(find.text('16/16'), findsOneWidget, reason: 'names are limited to 16 characters');
    await tester.enterText(find.byType(TextField), 'Asha');
    await frames(tester, 3);
    await tester.tap(find.byTooltip('Back'));
    await frames(tester, 30);
    await tester.tap(find.text('Leaderboard'));
    await frames(tester, 30);
    expect(find.text('Asha'), findsWidgets);
    expect(find.text('No leaderboard data yet!'), findsOneWidget);
    await tester.ensureVisible(find.text('Play Now'));
    await frames(tester, 3);
    await tester.tap(find.text('Play Now'));
    await frames(tester, 30);
    expect(find.byType(ModeSelectScreen), findsOneWidget);
  });
}
