// Writes the training course: assets/scenes/level_01.scene.json and
// assets/scenes/scenes.json. Components are saved through the engine's own
// definitions, so the file is exactly what the game and the editor read.
// Run it after changing it (it needs Flutter, hence the test runner):
//
//   flutter test tool/make_level.dart
//
// Once the level has been shaped in the editor, writing it again starts it
// over.
//
// Engine axes: metres, +Y down — so "up" is negative y. The ground's top is
// at y = 0; blocks are centred on their entity; the player, the door, the
// ladder and the targets stand on their origin. The player starts at the
// origin looking along +Z.
//
// The course, from the start: a low wall to vault (z 5), a ledge to climb
// (z 12) and stairs down; a tunnel to crouch or slide through (z 22);
// behind a gate a switch opens, the shooting range (z 34+): a rifle and a
// shotgun on one table, grenades, a syringe and shells on the other, a
// bench to rest the bipod on, barrels that blow up among the targets. Left: the
// physics yard (crates and balls to carry and throw) and a room behind a
// door with the pistol on its table. Right: a tower with an 8 m ladder
// (jumping off it hurts; a syringe lies at its foot), ledges to climb with
// a worn rifle on the last (it jams), and the sparring dummies on a wooden
// deck. A lean corner hides a target.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_first_person_template/game/game_world.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

final List<(String, String?, List<Component>)> _entities = [];

void _add(String name, List<Component> components, {String? parent}) => _entities.add((name, parent, components));

/// A block of [size] standing on [at] (its bottom there), drawn with
/// [model], of [surface].
void _block(String name, Vector3 at, Vector3 size, {String model = 'block', String? surface, double yaw = 0}) {
  final t = TransformComponent(position: Vector3(at.x, at.y - size.y / 2, at.z), scale: Vector3.copy(size));
  if (yaw != 0) t.setEuler(0, yaw, 0);
  _add(name, [
    t,
    ModelComponent(model: 'assets/models/$model.glb'),
    Collider3DComponent(size: Vector3(1, 1, 1)),
    if (surface != null) Surface3DComponent(surface: surface),
  ]);
}

/// A rotation turning +Z to [direction].
Quaternion _facing(Vector3 direction) {
  final d = Vector3.copy(direction)..normalize();
  final forward = Vector3(0, 0, 1);
  final axis = forward.cross(d);
  final angle = math.acos(forward.dot(d).clamp(-1.0, 1.0));
  return axis.length < 1e-9 ? Quaternion.identity() : Quaternion.axisAngle(axis..normalize(), angle);
}

void _player() {
  _add('Player', [
    TransformComponent(),
    CharacterBody3DComponent(radius: 0.35),
    FirstPersonControllerComponent(),
    FirstPersonInteractorComponent(),
    FirstPersonCombatComponent(items: ['fists'], reserve: 0, grenadeModel: 'assets/models/grenade.glb'),
    Health3DComponent(regenRate: 12, regenDelay: 4),
    InputComponent(),
    // The ears: at the player, facing like the camera.
    AudioListenerComponent(faceCamera: true),
  ]);
  // Its own body, seen looking down: head and arms hidden, a little behind
  // the eyes so they are never inside it.
  _add('Body', [
    TransformComponent(position: Vector3(0, 0, 0.14)),
    ModelComponent(model: 'assets/models/player.glb', castShadows: false),
    AnimationPlayerComponent(clip: 'idle'),
    FirstPersonBodyComponent(),
  ], parent: 'Player');
  // The whole figure's shadow.
  _add('Shadow', [
    TransformComponent(),
    ModelComponent(model: 'assets/models/player.glb', shadowOnly: true),
    AnimationPlayerComponent(clip: 'idle'),
    FirstPersonBodyComponent(hidden: []),
  ], parent: 'Player');
  _add('Camera', [
    TransformComponent(position: Vector3(0, -1.62, 0)),
    VirtualCameraComponent(
      follow: const EntityTarget.name('Player'),
      projection: CameraProjection.perspective,
      fieldOfView: 1.25,
      nearClip: 0.05,
      farClip: 400,
    ),
    FirstPersonComponent(eye: Vector3(0, -1.62, 0)),
    FirstPersonCameraComponent(),
  ]);
  // The hands, drawn over the world through their own lens.
  _add('Hands', [
    TransformComponent(position: Vector3(0, -1.62, 0)),
    ModelComponent(model: 'assets/models/fp_arms.glb', castShadows: false, layer: Model3DLayer.viewmodel),
    AnimationPlayerComponent(clip: 'fists_idle'),
    FirstPersonViewmodelComponent(),
  ]);
  _add('Muzzle Flash', [
    TransformComponent(position: Vector3(0, -1.5, 0.7)),
    Light3DComponent(kind: Light3DKind.point, intensity: 0, range: 7, color: const Color(0xFFFFC68A)),
  ]);
}

void _world() {
  _add('Ground', [
    TransformComponent(),
    ModelComponent(model: 'assets/models/ground.glb'),
    Collider3DComponent(size: Vector3(80, 1, 110), offset: Vector3(0, 0.5, 15)),
    Surface3DComponent(surface: 'concrete'),
  ]);
  _add('Sun', [
    TransformComponent(position: Vector3(0, -20, 0))..setRotation(_facing(Vector3(0.4, 1, 0.6))),
    Light3DComponent(kind: Light3DKind.directional, intensity: 3.2, color: const Color(0xFFFFF4E0)),
  ]);
  _add('Sky', [EnvironmentComponent(fog: true, fogDensity: 0.006, fogStart: 40, exposure: 0.85)]);
  _add('Ambience', [
    AudioSourceComponent(clipPath: 'assets/audio/wind.wav', volume: 0.3, loop: true, channel: AudioChannel.ambient),
  ]);
  _add('Music', [AudioStreamComponent(path: 'assets/audio/music.wav', volume: 0.2)]);
  // Grass behind the start, to hear it underfoot.
  _block('Grass', Vector3(0, 0, -5), Vector3(8, 0.04, 6), model: 'grass', surface: 'grass');
}

void _movementLane() {
  // A low wall to vault (jump at it), a ledge to climb onto (jump against
  // it), stairs down, a tunnel to crouch through.
  _block('Vault Wall', Vector3(0, 0, 5), Vector3(4, 0.9, 0.3), model: 'block_coral');
  _block('Ledge', Vector3(0, 0, 12), Vector3(4, 1.5, 4), surface: 'concrete');
  for (var i = 0; i < 5; i++) {
    final h = 1.25 - i * 0.25;
    _block('Step ${i + 1}', Vector3(0, 0, 14.25 + i * 0.5), Vector3(4, h, 0.5));
  }
  for (final side in const [-1.0, 1.0]) {
    _block('Tunnel Wall ${side < 0 ? 'L' : 'R'}', Vector3(side * 1.15, 0, 23), Vector3(0.3, 2.6, 4), model: 'block_dark');
  }
  // Its roof's underside 1.3 m up: a crouch (1.2 m) or a slide fits.
  _block('Tunnel Roof', Vector3(0, -1.3, 23), Vector3(2.6, 0.3, 4), model: 'block_dark');
  // A metal strip to slide along (sprint, then crouch).
  _block('Slide Strip', Vector3(0, 0, 28.5), Vector3(2.4, 0.04, 6), model: 'metal', surface: 'metal');
}

void _range() {
  // A wall across the way with a gate in it; a switch beside it opens it.
  _block('Range Wall L', Vector3(-3.6, 0, 32), Vector3(6, 3, 0.3), model: 'block_dark');
  _block('Range Wall R', Vector3(3.6, 0, 32), Vector3(6, 3, 0.3), model: 'block_dark');
  _block('Gate Lintel', Vector3(0, -2.2, 32), Vector3(1.2, 0.8, 0.3), model: 'block_dark');
  _add('Gate', [
    TransformComponent(position: Vector3(-0.5, 0, 32)),
    ModelComponent(model: 'assets/models/door.glb'),
    Collider3DComponent(size: Vector3(1, 2.1, 0.08), offset: Vector3(0.5, -1.05, 0)),
    RigidBody3DComponent(bodyType: Body3DType.kinematic),
    Door3DComponent(locked: true, openAngle: 1.7),
    Surface3DComponent(surface: 'metal'),
  ]);
  _add('Gate Switch', [
    TransformComponent(position: Vector3(1.6, -1.25, 31.8)),
    ModelComponent(model: 'assets/models/button.glb'),
    Collider3DComponent(size: Vector3(0.3, 0.3, 0.1)),
    Interactable3DComponent(prompt: 'Open the gate', once: true),
    OpensDoor3DComponent(door: 'Gate'),
  ]);
  // Targets at 8, 14 and 22 m, falling back when shot down.
  const targets = [(-2.5, 40.0), (1.5, 46.0), (-0.5, 54.0), (3.0, 54.0)];
  for (var i = 0; i < targets.length; i++) {
    final (x, z) = targets[i];
    _add('Target ${i + 1}', [
      TransformComponent(position: Vector3(x, 0, z)),
      ModelComponent(model: 'assets/models/target.glb'),
      Collider3DComponent(size: Vector3(0.9, 1.9, 0.12), offset: Vector3(0, -0.95, 0)),
      RigidBody3DComponent(bodyType: Body3DType.kinematic),
      Health3DComponent(max: 60),
      PopUpTarget3DComponent(),
    ]);
  }
  // Barrels among them that blow up when shot to pieces.
  for (final (i, (x, z)) in const [(3.4, 47.0), (-2.3, 53.0)].indexed) {
    _add('Barrel ${i + 1}', [
      TransformComponent(position: Vector3(x, -0.45, z)),
      ModelComponent(model: 'assets/models/barrel.glb'),
      Collider3DComponent(shape: Collider3DShape.cylinder, radius: 0.3, height: 0.9),
      RigidBody3DComponent(mass: 40),
      Health3DComponent(max: 50),
      Grenade3DComponent(fuse: 0),
      Surface3DComponent(surface: 'metal'),
    ]);
  }
  // The firing line: a bench at the height a bipod rests on, the guns on a
  // table to its left, what else is carried on one to its right.
  _block('Firing Bench', Vector3(0, 0, 37), Vector3(3.2, 1.12, 0.45), model: 'wood', surface: 'wood');
  _table('Gun Table', Vector3(-4.4, 0, 35.2));
  _gun('Rifle', 'rifle', Vector3(-4.25, -0.93, 35.36), yaw: math.pi / 2, ammo: 90);
  _gun('Shotgun', 'shotgun', Vector3(-4.25, -0.95, 35.02), yaw: math.pi / 2, ammo: 18);
  _table('Supply Table', Vector3(4.4, 0, 35.2));
  for (final (i, x) in const [4.05, 4.3].indexed) {
    _add('Grenades ${i + 1}', [
      TransformComponent(position: Vector3(x, -0.936, 35.15)),
      ModelComponent(model: 'assets/models/grenade.glb'),
      Collider3DComponent(size: Vector3(0.16, 0.2, 0.16)),
      RigidBody3DComponent(bodyType: Body3DType.static),
      ItemPickup3DComponent(item: '', ammo: 0, grenades: 2),
    ]);
  }
  _syringe('Range Syringe', Vector3(4.75, -0.917, 35.15));
  _block('Backstop', Vector3(0, 0, 60), Vector3(14, 4, 0.5), model: 'block_dark');
  // Ammunition by the firing line.
  _ammo('Range Ammo', Vector3(-1.5, 0, 34.5));
}

void _table(String name, Vector3 at) => _add(name, [
  TransformComponent(position: at),
  ModelComponent(model: 'assets/models/table.glb'),
  Collider3DComponent(size: Vector3(1.4, 0.9, 0.7), offset: Vector3(0, -0.45, 0)),
]);

/// A gun lying on its side at [at], its barrel turned [yaw], with [ammo];
/// [jams] of its shots jam it, 0–1.
void _gun(String name, String id, Vector3 at, {double yaw = 0, required int ammo, double jams = 0, String prompt = ''}) =>
    _add(name, [
      TransformComponent(position: at)..setEuler(0, yaw, math.pi / 2),
      ModelComponent(model: 'assets/models/$id.glb'),
      Collider3DComponent(size: id == 'pistol' ? Vector3(0.12, 0.2, 0.26) : Vector3(0.12, 0.3, 0.86)),
      RigidBody3DComponent(bodyType: Body3DType.static),
      ItemPickup3DComponent(item: id, ammo: ammo, jamChance: jams, prompt: prompt),
    ]);

void _syringe(String name, Vector3 at) => _add(name, [
  TransformComponent(position: at)..setEuler(math.pi / 2, 0, 0),
  ModelComponent(model: 'assets/models/syringe.glb'),
  Collider3DComponent(size: Vector3(0.16, 0.2, 0.16)),
  RigidBody3DComponent(bodyType: Body3DType.static),
  ItemPickup3DComponent(item: '', ammo: 0, syringes: 1),
]);

void _ammo(String name, Vector3 at) => _add(name, [
  TransformComponent(position: Vector3(at.x, at.y - 0.09, at.z)),
  ModelComponent(model: 'assets/models/ammo.glb'),
  Collider3DComponent(size: Vector3(0.3, 0.18, 0.2)),
  RigidBody3DComponent(bodyType: Body3DType.static),
  ItemPickup3DComponent(item: '', ammo: 24),
]);

void _yard() {
  // Crates and balls to pick up (F), carry, and throw (left click).
  for (var row = 0; row < 2; row++) {
    for (var i = 0; i < 3; i++) {
      _add('Crate ${row * 3 + i + 1}', [
        TransformComponent(position: Vector3(-8 + i * 0.7, -0.3 - row * 0.6, 6)),
        ModelComponent(model: 'assets/models/crate.glb'),
        Collider3DComponent(size: Vector3(0.6, 0.6, 0.6)),
        RigidBody3DComponent(mass: 8),
        Grabbable3DComponent(),
        Surface3DComponent(surface: 'wood'),
      ]);
    }
  }
  for (var i = 0; i < 3; i++) {
    _add('Ball ${i + 1}', [
      TransformComponent(position: Vector3(-6 - i * 1.2, -0.3, 3)),
      ModelComponent(model: 'assets/models/ball.glb'),
      Collider3DComponent(shape: Collider3DShape.sphere, radius: 0.3),
      RigidBody3DComponent(mass: 3, restitution: 0.5),
      Grabbable3DComponent(),
    ]);
  }
}

void _room() {
  // A room 6 m square (x −15…−9, z 14…20), its door in the east wall.
  const h = 3.0;
  _block('Room Wall N', Vector3(-12, 0, 20), Vector3(6.3, h, 0.3), model: 'block');
  _block('Room Wall S', Vector3(-12, 0, 14), Vector3(6.3, h, 0.3), model: 'block');
  _block('Room Wall W', Vector3(-15, 0, 17), Vector3(0.3, h, 6), model: 'block');
  _block('Room Wall E1', Vector3(-9, 0, 15.25), Vector3(0.3, h, 2.5), model: 'block');
  _block('Room Wall E2', Vector3(-9, 0, 18.75), Vector3(0.3, h, 2.5), model: 'block');
  _block('Room Lintel', Vector3(-9, -2.2, 17), Vector3(0.3, 0.8, 1), model: 'block');
  _block('Room Roof', Vector3(-12, -h, 17), Vector3(6.6, 0.25, 6.6), model: 'block_dark');
  _block('Room Floor', Vector3(-12, 0, 17), Vector3(5.7, 0.04, 5.7), model: 'wood', surface: 'wood');
  // Its door: the hinge at the south side of the opening, the door along +Z.
  _add('Room Door', [
    TransformComponent(position: Vector3(-9, 0, 16.5))..setEuler(0, -math.pi / 2, 0),
    ModelComponent(model: 'assets/models/door.glb'),
    Collider3DComponent(size: Vector3(1, 2.1, 0.08), offset: Vector3(0.5, -1.05, 0)),
    RigidBody3DComponent(bodyType: Body3DType.kinematic),
    Door3DComponent(),
    Surface3DComponent(surface: 'wood'),
  ]);
  _add('Room Light', [
    TransformComponent(position: Vector3(-12, -2.6, 17)),
    Light3DComponent(kind: Light3DKind.point, intensity: 9, range: 9, color: const Color(0xFFFFE3C0)),
  ]);
  _table('Table', Vector3(-12.5, 0, 17));
  _gun('Pistol', 'pistol', Vector3(-12.5, -0.93, 17), yaw: 0.6, ammo: 36);
  _ammo('Room Ammo', Vector3(-14.2, 0, 19.2));
}

void _tower() {
  // A tower 8 m tall with a ladder up its near face; a step half way.
  _block('Tower', Vector3(8, 0, 12), Vector3(3, 8, 3), model: 'block_dark', surface: 'metal');
  _add('Ladder', [
    TransformComponent(position: Vector3(8, 0, 10.45)),
    ModelComponent(model: 'assets/models/ladder_8.glb'),
    Collider3DComponent(size: Vector3(0.8, 8.3, 0.6), offset: Vector3(0, -4.15, -0.25)),
    RigidBody3DComponent(bodyType: Body3DType.static, isSensor: true),
    Ladder3DComponent(),
    Surface3DComponent(surface: 'metal'),
  ]);
  _block('Tower Step', Vector3(10.5, 0, 12), Vector3(2, 3.5, 3), model: 'block');
  // Ledges to climb: knee, waist, chest high.
  _block('Climb 1', Vector3(12.5, 0, 5), Vector3(2, 0.7, 2), model: 'block_coral');
  _block('Climb 2', Vector3(12.5, 0, 7), Vector3(2, 1.2, 2), model: 'block_coral');
  _block('Climb 3', Vector3(12.5, 0, 9), Vector3(2, 1.75, 2), model: 'block_coral');
  // On the highest, a rifle that has seen better days.
  _gun('Worn Rifle', 'rifle', Vector3(12.5, -1.78, 9), yaw: 1.2, ammo: 60, jams: 0.12, prompt: 'Take the worn rifle');
  // For who jumps off the tower.
  _syringe('Tower Syringe', Vector3(10.0, -0.02, 9.8));
}

void _dummies() {
  _block('Deck', Vector3(12, 0, 26), Vector3(8, 0.08, 8), model: 'wood', surface: 'wood');
  const spots = [(10.0, 25.0), (12.5, 27.0), (14.5, 24.5)];
  for (var i = 0; i < spots.length; i++) {
    final (x, z) = spots[i];
    _add('Dummy ${i + 1}', [
      TransformComponent(position: Vector3(x, -0.08, z)),
      ModelComponent(
        model: 'assets/models/player.glb',
        materials: {
          'JGE_Coral': 'assets/materials/enemy_charcoal.material.json',
          'JGE_Light': 'assets/materials/enemy_coral.material.json',
        },
      ),
      AnimationPlayerComponent(clip: 'combat_idle'),
      Collider3DComponent(shape: Collider3DShape.capsule, radius: 0.32, height: 1.2, offset: Vector3(0, -0.9, 0)),
      RigidBody3DComponent(bodyType: Body3DType.kinematic),
      Health3DComponent(max: 90),
      HitReaction3DComponent(),
      Ragdoll3DComponent(mass: 75, getUpSeconds: 0.9),
    ]);
  }
}

void _leanCorner() {
  // A wall to lean out from behind (Q/E), a target past it.
  _block('Lean Wall', Vector3(-4, 0, 26), Vector3(3, 2.6, 0.3), model: 'block');
  _block('Lean Wall Side', Vector3(-2.65, 0, 27.4), Vector3(0.3, 2.6, 2.5), model: 'block');
  _add('Lean Target', [
    TransformComponent(position: Vector3(-8, 0, 30)),
    ModelComponent(model: 'assets/models/target.glb'),
    Collider3DComponent(size: Vector3(0.9, 1.9, 0.12), offset: Vector3(0, -0.95, 0)),
    RigidBody3DComponent(bodyType: Body3DType.kinematic),
    Health3DComponent(max: 60),
    PopUpTarget3DComponent(),
  ]);
}

void main() {
  test('writes the level and the play order', () {
    final context = EngineContext()
      ..install(Graphics3D())
      ..install(Physics3D())
      ..install(FirstPersonKit.extension)
      ..install(GameWorld.extension);
    _player();
    _world();
    _movementLane();
    _range();
    _yard();
    _room();
    _tower();
    _dummies();
    _leanCorner();
    final scene = {
      'version': SceneFormat.current,
      'name': 'level_01',
      'mode': '3d',
      'entities': [
        for (final (name, parent, components) in _entities)
          {
            'name': name,
            'parentName': parent,
            'components': [for (final c in components) context.definitions.encode(c)!],
          },
      ],
    };
    const encoder = JsonEncoder.withIndent('  ');
    Directory('assets/scenes').createSync(recursive: true);
    File('assets/scenes/level_01.scene.json').writeAsStringSync('${encoder.convert(scene)}\n');
    File('assets/scenes/scenes.json').writeAsStringSync('${encoder.convert({'scenes': ['level_01']})}\n');

    // What was written loads, the body under the player.
    final world = World(context: context)..initialize();
    addTearDown(world.dispose);
    final loaded = SceneLoader.load(
      world,
      jsonDecode(File('assets/scenes/level_01.scene.json').readAsStringSync()) as Map<String, dynamic>,
    );
    expect(loaded, hasLength(_entities.length));
    final body = world.findEntityByName('Body')!;
    expect(body.getComponent<ParentComponent>()?.parentId, world.findEntityByName('Player')!.id);
  });
}
