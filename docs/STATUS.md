# Project status (2026-11-22)

## Done and verified

| Area | Evidence |
| --- | --- |
| Rules engine: geometry, release, movement, wrap, lanes, safe squares, captures, stacking, blockades, exact finish, extra rolls, three-sixes, win | `test/unit/rules_engine_test.dart`, `board_geometry_test.dart` |
| AI (easy/medium/hard), never illegal, same dice | `test/unit/ai_and_simulation_test.dart` (14 full simulated games) |
| Wi-Fi Play over real sockets: lobby, full host + 2 guests + bot match ends identical on every device, guest drop → bot covers → reconnect, out-of-turn/stale requests rejected | `test/network/lan_match_test.dart` |
| Wi-Fi Play screens at phone width | `test/widget/lan_screens_test.dart` |
| Dice face shown always equals engine value | `test/unit/dice_orientation_test.dart`, runtime assert, `build/snapshots/dice_faces.png` |
| Game controller: full AI match, rapid taps, token selection, Pass & Play handover, resume mid-selection | `test/integration/game_controller_test.dart` |
| Game screen loads the 3D board and locks input while rolling | `test/widget/app_smoke_test.dart` |
| 3D output (board, 12 characters, 6 dice skins) | `flutter test test/visual` → `build/snapshots/*.png` |
| Real renderer: roll six → highlights → tap character on screen → move | `test/widget/real_renderer_flow_test.dart` |
| End-to-end on iOS Simulator (Impeller): menus → match → 7 rolls (3D dice + HUD), 5 token taps on the 3D board | `integration_test/app_flow_test.dart` |
| Renderer CPU cost per frame (debug JIT, Mac): low 5 ms, medium 8 ms, high 12 ms | `test/visual/frame_cost_test.dart` |
| Android debug APK builds | `flutter build apk --debug` |
| Android release bundle, signed with the upload key from `android/key.properties` | `flutter build appbundle --release --obfuscate --split-debug-info=symbols/<version>` (keep `symbols/` to read crash reports) |
| Light, dark and system appearance, switched live on every screen and in a match | `test/widget/dark_mode_test.dart` |
| iOS builds (no codesign) | `flutter build ios --no-codesign --debug` |

## Implemented, not yet verified on physical hardware

* Frame rate on real Android/iOS phones (renderer caches static layers; idle animation is throttled per quality preset).
* Wi-Fi Play between two physical phones (same Wi-Fi and hotspot), the iOS Local Network prompt, and room discovery on real networks.
* Haptics and audio playback on device. On the iOS Simulator used here, CoreAudio timed out (15 s per playback start), which blocked the main thread, so the E2E run was done with sound muted. Check audio on a real phone.

## Not done

* Internet multiplayer (left out on purpose; Wi-Fi Play only – see `docs/WIFI.md`).
* GLB character packs (procedural characters ship today).
* Localisation beyond English, analytics backend, iOS app icon (still the Flutter default).
* 5/6-player boards (geometry interface supports them; no layout built).
