import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/app/app.dart';
import 'package:ludo_3d/app/theme.dart';
import 'package:ludo_3d/app/tone.dart';
import 'package:ludo_3d/core/audio/audio_service.dart';
import 'package:ludo_3d/core/settings/app_settings.dart';
import 'package:ludo_3d/features/customization/presentation/customize_screen.dart';
import 'package:ludo_3d/features/game/application/match_config.dart';
import 'package:ludo_3d/features/game/domain/models/game_state.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';
import 'package:ludo_3d/features/game/domain/rules/ludo_rules.dart';
import 'package:ludo_3d/features/game/presentation/game_screen.dart';
import 'package:ludo_3d/features/game/presentation/match_setup_screen.dart';
import 'package:ludo_3d/features/home/presentation/home_screen.dart';
import 'package:ludo_3d/features/home/presentation/mode_select_screen.dart';
import 'package:ludo_3d/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:ludo_3d/features/multiplayer/presentation/lan_screen.dart';
import 'package:ludo_3d/features/profile/presentation/profile_screen.dart';
import 'package:ludo_3d/features/settings/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// Counts its state's lifetime and paints a toned colour from a const widget.
class _Probe extends StatefulWidget {
  const _Probe();
  static int created = 0;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    _Probe.created++;
  }

  @override
  Widget build(BuildContext context) => ColoredBox(key: const Key('probe'), color: toneSurface(Colors.white));
}

Future<SharedPreferences> _pump(WidgetTester tester, Widget home, [Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(LocalStore(prefs)),
        audioServiceProvider.overrideWithValue(AudioService(enabled: false)),
      ],
      child: HoppyLudoApp(home: home),
    ),
  );
  await tester.pump();
  return prefs;
}

Color _probe(WidgetTester tester) => tester.widget<ColoredBox>(find.byKey(const Key('probe'))).color;

void main() {
  test('light mode returns every colour untouched', () {
    for (final c in [Colors.white, AppColors.ink, AppColors.meadow, const Color(0xFFB9DAFB)]) {
      expect(surfaceFor(c, dark: false), c);
      expect(inkFor(c, dark: false), c);
      expect(rimFor(c, dark: false), c);
    }
  });

  test('dark text stays readable on dark surfaces', () {
    const surfaces = [
      Colors.white, AppColors.meadow, AppColors.meadowDeep, Color(0xFFFFD45A), Color(0xFFFFDA70), Color(0xFF9DEBD8),
      Color(0xFFB2CEFA), Color(0xFFFFB6C4), Color(0xFFFBE8CE), Color(0xFFA9D6FA), Color(0xFFC9AEFB), //
    ];
    const inks = [
      AppColors.ink, AppColors.inkSoft, AppColors.leaf, AppColors.leafDark, Color(0xFF0C0A4E), Color(0xFF0B6B1A),
      Color(0xFF11115A), Color(0xFF13801C), Color(0xFF1140B8), Color(0xFF8A8680), Color(0xFFB3261E), //
    ];
    for (final s in surfaces) {
      for (final i in inks) {
        expect(
          _contrast(surfaceFor(s, dark: true), inkFor(i, dark: true)),
          greaterThanOrEqualTo(4.5),
          reason: '$i on $s',
        );
      }
    }
  });

  test('the choice is saved, and unknown values fall back to System', () {
    expect(const AppSettings().themeMode, ThemeMode.system);
    for (final m in ThemeMode.values) {
      expect(AppSettings.fromJson(const AppSettings().copyWith(themeMode: m).toJson()).themeMode, m);
    }
    expect(AppSettings.fromJson({'themeMode': 'sepia'}).themeMode, ThemeMode.system);
  });

  testWidgets('System follows the phone at once and keeps widget state', (tester) async {
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    _Probe.created = 0;
    await _pump(tester, const _Probe());
    expect(_probe(tester), Colors.white);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    expect(_probe(tester), surfaceFor(Colors.white, dark: true));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pump();
    expect(_probe(tester), Colors.white);
    expect(_Probe.created, 1);
  });

  testWidgets('a saved choice wins over the phone setting', (tester) async {
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _pump(tester, const _Probe(), {'settings.v1': '{"themeMode":"light"}'});
    expect(_probe(tester), Colors.white);
    expect(Theme.of(tester.element(find.byType(_Probe))).brightness, Brightness.light);
  });

  testWidgets('Settings switches Light, Dark and System', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final prefs = await _pump(tester, const SettingsScreen());
    Brightness shown() => Theme.of(tester.element(find.byType(SettingsScreen))).brightness;
    for (final (label, dark) in [('Dark', true), ('Light', false), ('Dark', true), ('System', false)]) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pump();
      expect(shown(), dark ? Brightness.dark : Brightness.light, reason: label);
      expect(isDarkTone, dark, reason: label);
      expect(LocalStore(prefs).loadSettings().themeMode.name, label.toLowerCase());
    }
  });

  final match = MatchConfig(
    mode: MatchMode.passAndPlay,
    rules: LudoRules.classic,
    seats: const [
      PlayerSeat(color: PlayerColor.red, name: 'A', controller: SeatController.human, characterId: 'rabbit'),
      PlayerSeat(color: PlayerColor.yellow, name: 'B', controller: SeatController.human, characterId: 'fox'),
    ],
  );
  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'mode select': () => const ModeSelectScreen(),
    'match setup': () => const MatchSetupScreen(mode: MatchMode.passAndPlay),
    'customize': () => const CustomizeScreen(),
    'leaderboard': () => const LeaderboardScreen(),
    'profile': () => const ProfileScreen(),
    'settings': () => const SettingsScreen(),
    'wifi': () => const LanScreen(),
    'a running match': () => GameScreen(config: match),
  };
  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('switching the theme on $name keeps the screen alive', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await _pump(tester, build());
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      final states = tester.allStates.where((s) => s.widget.runtimeType == build().runtimeType).toList();
      for (final b in [Brightness.dark, Brightness.light]) {
        tester.platformDispatcher.platformBrightnessTestValue = b;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(isDarkTone, b == Brightness.dark);
      }
      expect(tester.allStates.where((s) => s.widget.runtimeType == build().runtimeType), states);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 16));
    });
  }

  testWidgets('a match survives a theme switch after START MATCH and after Restart', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await _pump(tester, const MatchSetupScreen(mode: MatchMode.passAndPlay));
    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> switchTheme() async {
      final before = tester.state(find.byType(GameScreen));
      for (final b in [Brightness.dark, Brightness.light]) {
        tester.platformDispatcher.platformBrightnessTestValue = b;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(tester.state(find.byType(GameScreen)), same(before));
      }
    }

    await tester.tap(find.text('START MATCH'));
    await settle();
    await switchTheme();
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await settle();
    Color sheet() => tester
        .widget<Material>(find.descendant(of: find.byType(BottomSheet), matching: find.byType(Material)).first)
        .color!;
    expect(sheet(), AppColors.meadow);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    expect(sheet(), surfaceFor(AppColors.meadow, dark: true));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pump();
    await tester.tap(find.text('Restart'));
    await settle();
    await switchTheme();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 16));
  });
}
