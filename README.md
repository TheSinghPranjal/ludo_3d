# Hoppy Ludo 3D

A 3D Ludo board game in Flutter with cute animated animal characters, a real 3D
board and dice, offline AI, Pass & Play, Wi-Fi Play (2–4 phones on one network), five themed worlds and a rules engine
with configurable house rules. Original art and name; inspired by the genre, not
copied from any existing game.

## Run

```bash
flutter pub get
flutter run                      # portrait phone or tablet
flutter test                     # rules, AI, server, controller, widget tests
flutter test test/visual         # writes rendered 3D frames to build/snapshots/
flutter test integration_test -d <device>   # end-to-end flow on a device
python3 tool/generate_audio.py   # regenerates the original sound effects
```

## Architecture

```
lib/
  app/                      theme, shared widgets, MaterialApp
  core/audio                SFX pools + music, haptics
  core/settings             persisted settings & stats (Riverpod + SharedPreferences)
  features/
    game/domain             pure Dart: board geometry, rules engine, dice, models, turn state machine
    game/application        GameController (turn flow), AI player, match config
    game/rendering          3D: engine/ (mesh, scene graph, camera, rasterizer),
                            board/dice/environment builders, token actors, effects,
                            LudoBoardRenderer interface + CanvasLudoRenderer
    game/presentation       game screen, HUD, overlays, match setup
    characters              12 character specs + procedural 3D character builder
    customization           board themes, dice skins, customise screen
    multiplayer             Wi-Fi Play: host (WebSocket server), client, UDP discovery, room screens
    home, settings, profile, leaderboard
test/unit, test/widget, test/integration, test/visual, integration_test/
```

* **Rules never live in widgets or the renderer.** `RulesEngine` is pure Dart and
  returns immutable `GameState`s. The controller commits each state *before*
  animating it, so backgrounding or interrupting an animation can't desync the game.
* **Dice:** the value is generated first by `FairDiceRoller` (secure RNG, same
  for humans and AI); the 3D die is then animated to land on exactly that face.
  A unit test and a runtime assertion check the visual face equals the value.
* **AI** reads only public state and picks among the engine's legal moves with
  weighted scoring (capture, safety, risk, progress, home, blockades).
  Difficulty changes decision quality only.

## Wi-Fi Play

One phone hosts and is the authority (rolls dice, validates moves); the
others join over the local network. See `docs/WIFI.md`.

## 3D rendering

The renderer sits behind `LudoBoardRenderer`. The current implementation,
`CanvasLudoRenderer`, is an in-house real-time 3D pipeline: meshes → scene graph →
perspective camera → per-vertex lighting (sun, hemisphere, rim, fog) →
normal-based back-face culling → depth-sorted triangles → batched
`Canvas.drawVertices` (GPU). Static layers are cached as a picture, so a frame
redraws only the characters, dice and effects. Everything is real geometry:
raised rounded tiles, a thick board slab, base yards, a central finish
structure, characters built from 3D primitives, and a die with modelled pips.

Why not `three_js` for v1: it needs native ANGLE/GL plugins that can't be
verified on every device from here, and it doesn't load skeletal animation from
GLB reliably. The in-house renderer has no native dependencies and runs
wherever Flutter does. GLB characters can be added later behind the same
interface (see `assets/README.md`).

Trade-offs: painter's-algorithm depth sorting (handled by layers, per-node
ordering and per-triangle draw priorities), no real-time shadow maps (soft blob
shadows instead), and no anti-aliasing on triangle edges.

## Status

See `docs/STATUS.md` for what is done, what was verified and what remains.
