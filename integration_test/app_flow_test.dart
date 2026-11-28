// End-to-end flow on a real device/simulator:
//   flutter test integration_test -d <device>
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ludo_3d/app/app.dart';
import 'package:ludo_3d/core/settings/app_settings.dart';
import 'package:ludo_3d/features/game/rendering/canvas_ludo_renderer.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Run every frame the app schedules, like a real device does.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('menu → match vs computer → roll, select tokens by tapping the 3D board', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs);
    await store.saveSettings(const AppSettings(autoMoveSingleOption: false, musicVolume: 0, sfxVolume: 0, vibration: false));
    await tester.pumpWidget(ProviderScope(
      overrides: [localStoreProvider.overrideWithValue(store)],
      child: const HoppyLudoApp(),
    ));
    await tester.pump(const Duration(seconds: 3)); // splash
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5))
        .catchError((_) => 0);
    await tester.tap(find.text('PLAY'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Play with Computer'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('START MATCH'));
    await tester.pump(const Duration(seconds: 3));

    final renderer = tester.widget<LudoSceneView>(find.byType(LudoSceneView)).renderer;
    var rolls = 0;
    var selections = 0;
    final end = DateTime.now().add(const Duration(seconds: 75));
    while (DateTime.now().isBefore(end) && (rolls < 12 || selections < 3)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (find.text('ROLL').evaluate().isNotEmpty) {
        // Tap the 3D dice itself every other time, the HUD button otherwise.
        final dicePos = renderer.diceScreenPosition;
        if (rolls.isEven && dicePos != null) {
          await tester.tapAt(dicePos);
        } else {
          await tester.tap(find.text('ROLL'));
        }
        rolls++;
      } else if (renderer.selectableTokens.isNotEmpty) {
        final pos = renderer.screenPositionOf(renderer.selectableTokens.first);
        if (pos != null) {
          await tester.tapAt(pos);
          selections++;
        }
      }
    }
    debugPrint('E2E: rolls=$rolls selections=$selections triangles=${renderer.rasterizer.lastTriangleCount}');
    expect(rolls, greaterThan(3));
  });
}
