# First-person template

A first-person 3D game on `just_game_engine`: a training course to run, slide, climb, carry, punch and shoot through, as the engine's default character, seeing its own hands, legs and shadow.

- **Hands** (`assets/models/fp_arms.glb`): the default character's arms and hands, cut out in Blender (`Assets/jge_default/_tools/fp_arms.py`), with first-person clips and the pistol on a bone of its own. They are drawn in the engine's **viewmodel layer** (`ModelComponent(layer: Model3DLayer.viewmodel)`): after the world and over it, through a lens of their own (`FirstPersonViewmodelComponent.fieldOfView`), so they never sink into a wall and keep their shape whatever the camera's field of view. They sway behind the view's turns, trail the body's moves, jolt on landing, bob with the feet and draw in near a wall.
- **Body** (hybrid first person): the whole character under the player (`Body`, a child of `Player`), its head and arms hidden by a pose step (`FirstPersonBodyComponent`), walking and running with it — look down and see your legs. A second copy (`Shadow`) is drawn only into the shadow maps (`ModelComponent.shadowOnly`), so the whole figure casts its shadow.
- **Movement** (`FirstPersonControllerComponent`, `just_first_person_kit`): walk, sprint on stamina, crouch (hold or toggle), slide from a run (faster downhill), jump with coyote time and a buffered press; jump against a ledge to climb onto it, or against a low wall to vault it (also caught mid-air with jump held); climb ladders (`Ladder3DComponent`: forward up, back down, jump lets go); lean round corners (Q/E, cut short by walls); footsteps by what is underfoot (`Surface3DComponent`: concrete, grass, wood, metal); fall far enough and it hurts.
- **Camera** (`FirstPersonCameraComponent` on the engine's `FirstPersonComponent` rig): mouse and stick look, eye height by stance and smoothed over steps and stairs, head bob in step with the footfalls, a dip on landing, a tilt into strafes, a lean's roll and offset, a wider view at a sprint or a slide, narrower aimed, recoil that mostly comes back.
- **Interaction** (`FirstPersonInteractorComponent`): what you look at within reach says what using it would do. Doors open away from you (`Door3DComponent`), pickups give weapons and rounds (`ItemPickup3DComponent`), crates and balls are picked up, carried, put down and thrown (`Grabbable3DComponent`), switches tell the game (`Interactable3DComponent`; the gate's switch opens it, `OpensDoor3DComponent` in `lib/game/game_world.dart`).
- **Combat** (`FirstPersonCombatComponent`): fists (a jab, then a cross) and the sample pistol (hitscan, twelve rounds, aim down sights, spread that grows on the move, recoil, reloads, a click when empty), switched by slot. `Health3DComponent` for the player (it heals after a while; dying puts it back at the start) and the targets; the sparring dummies flinch (`HitReaction3DComponent`), go limp as ragdolls when beaten, and get up. Range targets fall back when shot down and stand again (`PopUpTarget3DComponent`). Shots leave marks; the pistol flashes.
- **HUD** (`lib/game/game_view.dart`): a crosshair that widens as aim strays (a dot while carrying, gone when aimed down sights), the prompt, health and stamina, rounds and slots, a mark when a blow or a shot lands (coral when it finishes something), a red edge when hurt. **Esc** pauses: sensitivity, field of view, invert, head bob on or off, toggle crouch and toggle aim.
- **Sound** (`lib/game/game_audio.dart`, every sound made by `tool/make_sounds.dart`): steps by surface, jumps, landings, slides, climbs, blows, shots and what they hit, reloads, doors, switches, pickups, throws, being hurt, knocks; wind and music.

## The course

From the start, ahead: a low wall to vault, a ledge to climb and stairs down, a tunnel to crouch or slide through, a metal strip to slide along, and a gate whose switch opens the shooting range. Left: the physics yard (crates and balls) and a room behind a door with the pistol on its table. Right: a tower with an 8 m ladder (jumping off the top hurts; the step beside it is safe), ledges at knee, waist and chest height, and three sparring dummies on a wooden deck. A lean corner hides a target.

## Controls

| | Keyboard and mouse | Gamepad | Touch |
|---|---|---|---|
| Move | WASD or arrows | left stick | left stick |
| Look | mouse (click first) | right stick | right stick |
| Jump (against a ledge: climb, vault) | Space | A / Cross | JUMP |
| Sprint | Left Shift | left stick press | RUN |
| Crouch (at a run: slide) | C or Left Ctrl | B / Circle | CROUCH |
| Lean | Q / E | d-pad left / right | |
| Use, pick up, put down | F | right shoulder | USE |
| Punch, fire, throw | left click | right trigger | FIRE |
| Aim down sights | right click | left trigger | AIM |
| Reload | R | X / Square | RELOAD |
| Switch | 1, 2 or Tab | Y / Triangle | SWAP |
| Pause | Esc | Start | |

## Run

```
flutter run -d windows                              # the game
flutter run -d <android device>
flutter run -t lib/main_editor.dart -d windows      # the game with the editor
```

With the `just` tool (`ju` is the same): `just game run`, `just game run --editor`, `just game build windows`, `just check`.

Flutter GPU is switched on in each runner (`windows/runner/main.cpp`, `linux/runner/my_application.cc`, the Android manifest, the iOS and macOS `Info.plist`s); the web draws with WebGL 2 and needs nothing. Where 3D can't be drawn — a phone with neither Vulkan nor OpenGL ES 3, a browser without WebGL 2 — the game shows why instead.

## The editor

`lib/main_editor.dart` is the authoring entry point: the game with `just_game_engine_editor` over it, desktop only. Open `level_01` from the start card or the Scenes panel. The kit's module (`FirstPersonModule`) puts crates, doors, ladders, switches, the pistol, ammunition, targets and sparring dummies in the viewport menu and the Level Designer ("First Person"), with their icons in the scene tree. **F1** hides and shows the editor.

The editor never ships: `lib/main.dart` never imports it (`test/release_imports_test.dart`), `lib/main_editor.dart` is the game outside a debug build (`test/main_editor_release_gate_test.dart`), the editor packages are dev dependencies, and after a release build `dart run tool/check_release_build.dart --platform windows` checks the build itself.

## The Asset Store

The shop button under the editor's transform tools (top right of the viewport), or Ctrl+Shift+G, opens the Asset Store; `just store ...` is the same in a terminal. The first-party packages are **linked** items (checkouts found through `pubspec_overrides.yaml`): the editor, the store's core, the Animator, Rig Studio and `just_first_person_kit`. Items register through two generated files — never edit them: `lib/game/store_extensions.g.dart` and `lib/editor/store_modules.g.dart`. After changing the lockfile by hand: `dart run just_asset_store:just_plugin store generate`.

## Where things are

| | |
|---|---|
| `lib/main.dart` | the app: starts the game, shows it or the fallback screen |
| `lib/main_editor.dart` | the editor over the game (debug builds; the game otherwise) |
| `lib/editor/editor_wiring.dart` | the editor's modules, wired again after each hot reload |
| `lib/game/first_person_game.dart` | the engine set up for 3D, its systems, the level loaded, the player's settings |
| `lib/game/game_view.dart` | the view, the HUD, the pause menu, the fallback screen |
| `lib/game/game_world.dart` | the game's own components: switches that open doors, pop-up targets; shot marks and the muzzle flash |
| `lib/game/game_audio.dart` | the play's sounds |
| `assets/scenes/level_01.scene.json` | the course (written by `tool/make_level.dart`: running it again starts it over) |
| `assets/input/game.input.json` | the controls |
| `assets/models/` | the course's models (`tool/make_models.dart`) and the character's: `player.glb`, `fp_arms.glb`, `pistol.glb`, built in Blender from `Assets/jge_default` and copied in |
| `assets/audio/` | the sounds (`tool/make_sounds.dart`) |

Make the assets again after changing the tools:

```
dart run tool/make_models.dart
dart run tool/make_sounds.dart
flutter test tool/make_level.dart
```

The hands and their clips:

```
blender -b Assets/jge_default/player/player.blend --factory-startup --python Assets/jge_default/_tools/fp_arms.py -- Assets/jge_default/fp
```

then copy `fp/fp_arms.glb` and `fp/pistol.glb` into `assets/models/`. `fp/review/` gets a strip of each clip as the eyes see it.

## Tests

```
flutter test --concurrency=2                  # headless on Jolt: the player rig, the controls, walking and vaulting,
                                              # the pistol taken and a target shot down, a dummy punched, the gate opened;
                                              # the release checks and the store files
flutter test integration_test -d windows      # a real window: build/fp_start.png, fp_down.png, fp_pistol.png,
                                              # fp_aim.png, fp_dummies.png
```

The kit's own tests (`JustGameEngine/just_game_engine_workspace/plugins/just_first_person_kit`) cover moving, ledges, ladders, leaning, doors, pickups, carrying, fists, the pistol, falls and respawns on Jolt.

## Platforms

Windows is tested. Android, iOS, macOS and Linux build from the same code but have not been tried. The web build plays in Chrome on Windows; other browsers have not been tried. On a touch screen the game draws its controls (`OnScreenControls`): the left stick moves, the right stick looks, with FIRE, AIM, JUMP, CROUCH, RUN, USE, RELOAD and SWAP.
