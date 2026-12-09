import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import 'game_audio.dart';
import 'game_world.dart';
import 'store_extensions.g.dart';

/// The game: its engine, set up for 3D, with the training course loaded.
final class FirstPersonGame {
  FirstPersonGame._(this.engine);

  /// The level the game starts on.
  static const String firstLevel = 'assets/scenes/level_01.scene.json';

  /// The game's controls.
  static const String inputAsset = 'assets/input/game.input.json';

  /// What the game teaches its engine: every component a level can contain
  /// (the engine's own are always there).
  ///
  /// [storeExtensions] is what the installed Asset Store items teach the
  /// engine (lib/game/store_extensions.g.dart, generated from
  /// just_store.lock.json): out of the box the first-person kit. A level
  /// that uses a component with no definition refuses to load, naming it —
  /// so a game that adds its own components adds an extension for them
  /// here.
  static const extensions = <ContextExtension>[
    ...storeExtensions,
    // The game's own: switches that open doors, pop-up targets
    // (game_world.dart).
    GameWorld.extension,
  ];

  /// What the engine knows ([extensions]) and runs: 3D graphics ([device]
  /// stands in for the GPU in tests), 3D physics on Jolt ([physics] stands
  /// in for it in tests; Jolt is built because pubspec.yaml asks) — and of
  /// the engine's own systems, the ones a 3D game uses.
  static EngineConfig config({Physics3DEngine? physics, GpuDevice? device}) => EngineConfig(
    extensions: extensions,
    services: [Graphics3D(device: device), Physics3D(engine: physics)],
    createPhysics: Physics2DEngine.pureDart,
    defaultSystems: const {
      DefaultSystem.input,
      DefaultSystem.audio,
      DefaultSystem.rendering,
      DefaultSystem.animation,
      DefaultSystem.timelines,
      DefaultSystem.sprites,
      DefaultSystem.cameras,
    },
  );

  /// The game's own systems, made for [engine]: the kit's — the controller,
  /// the camera's look and feel, the hands and the body, reaching into the
  /// world, combat — the course's switches, targets and effects, and the
  /// sounds the play makes. A system the game adds goes here.
  static List<System> systems(Engine engine) => [
    ...FirstPersonKit.systems(
      input: engine.input,
      camera: engine.camera.mainCamera,
      setViewmodelFieldOfView: (fov) {
        final graphics = engine.graphics3D;
        if (graphics != null && graphics.isStarted) graphics.sceneRenderer.viewmodelFieldOfView = fov;
      },
    ),
    ...GameWorld.systems(engine.camera.mainCamera),
    GameAudioSystem(engine.audio),
  ];

  /// Adds the game's own systems ([systems]) to the engine's standard ones.
  static void registerSystems(Engine engine) => systems(engine).forEach(engine.world.addSystem);

  /// Adds those of [systems] whose kind the engine's world does not have
  /// yet. The editor calls this after a hot reload, so a system just added
  /// to the game runs without a restart.
  static void addMissingSystems(Engine engine) {
    final running = {for (final s in engine.world.systems) s.runtimeType};
    for (final system in systems(engine)) {
      if (!running.contains(system.runtimeType)) engine.world.addSystem(system);
    }
  }

  /// Builds the engine, loads the controls and [level], and starts it
  /// (unless [run] is false: a test steps it itself, the editor starts it
  /// once it is attached). With [level] null no level is loaded: the
  /// editor opens scenes itself. [physics] and [device] stand in for Jolt
  /// and the GPU in tests.
  static Future<FirstPersonGame> start({
    String? level = firstLevel,
    Physics3DEngine? physics,
    GpuDevice? device,
    AssetBundle? bundle,
    bool run = true,
  }) async {
    final engine = Engine(config: config(physics: physics, device: device));
    await engine.initialize();
    engine.input.loadAsset(await loadControls(bundle ?? rootBundle));
    // A click on the game holds the mouse for looking (Windows), in the game
    // and in the editor's play-test alike; Escape lets go.
    engine.input.lockPointerOnClick = true;
    // The camera follows the player once per rendered frame, smooth at any
    // frame rate, and the hands with it.
    engine.camera.brain.updateMode = CameraUpdateMode.frame;
    registerSystems(engine);
    if (level != null) await SceneLoader.loadAsset(engine.world, level);
    if (run) engine.start();
    return FirstPersonGame._(engine);
  }

  /// Reads the controls ([inputAsset]).
  static Future<InputActionAsset> loadControls(AssetBundle bundle) async =>
      InputActionAsset.parse(await bundle.loadString(inputAsset));

  /// The running engine.
  final Engine engine;

  /// Why 3D isn't drawn here, or null when it is.
  String? get unsupportedReason => engine.graphics3D?.unsupportedReason;

  /// The player.
  Entity? get player => engine.world.findEntityByName('Player');

  /// The player's camera.
  Entity? get camera => engine.world.findEntityByName('Camera');

  /// Player settings the pause menu changes: they go on the camera, the
  /// hands and the controller.
  void applySettings(GameSettings s) {
    final cam = camera?.getComponent<FirstPersonCameraComponent>();
    if (cam != null) {
      cam
        ..sensitivity = s.sensitivity
        ..invertY = s.invertY
        ..headBob = s.headBob ? 1 : 0;
    }
    final vcam = camera?.getComponent<VirtualCameraComponent>();
    if (vcam != null) vcam.fieldOfView = s.fieldOfView;
    final control = player?.getComponent<FirstPersonControllerComponent>();
    if (control != null) control.crouchToggle = s.crouchToggle;
    final combat = player?.getComponent<FirstPersonCombatComponent>();
    if (combat != null) combat.aimToggle = s.aimToggle;
  }

  /// Stops the game and lets everything go.
  Future<void> dispose() => engine.dispose();
}

/// What a player may change: look sensitivity and direction, the field of
/// view, the head bob (some feel sick with it), and whether crouch and aim
/// toggle or are held.
@immutable
final class GameSettings {
  /// Settings; the defaults are the level's.
  const GameSettings({
    this.sensitivity = 1,
    this.invertY = false,
    this.fieldOfView = 1.25,
    this.headBob = true,
    this.crouchToggle = false,
    this.aimToggle = false,
  });

  final double sensitivity;
  final bool invertY;

  /// Vertical, radians.
  final double fieldOfView;
  final bool headBob;
  final bool crouchToggle;
  final bool aimToggle;

  /// These, with some changed.
  GameSettings copyWith({
    double? sensitivity,
    bool? invertY,
    double? fieldOfView,
    bool? headBob,
    bool? crouchToggle,
    bool? aimToggle,
  }) => GameSettings(
    sensitivity: sensitivity ?? this.sensitivity,
    invertY: invertY ?? this.invertY,
    fieldOfView: fieldOfView ?? this.fieldOfView,
    headBob: headBob ?? this.headBob,
    crouchToggle: crouchToggle ?? this.crouchToggle,
    aimToggle: aimToggle ?? this.aimToggle,
  );
}
