// The game headless: it boots without a GPU on real Jolt physics, with the
// player rig the kit expects (the hands in the viewmodel layer, the body
// under the player, the camera at the eyes); its controls have what the kit
// reads; on the touch controls the player walks the course and vaults its
// wall, takes the pistol from the room's table, shoots a target down on the
// range, punches a sparring dummy, and the switch opens the gate; on the
// range it takes the rifle and the shotgun, rests the bipod on the bench,
// throws a grenade and shoots a barrel — and it boots on the fake physics
// too.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_first_person_template/game/first_person_game.dart';
import 'package:just_first_person_template/game/game_world.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';
import 'package:just_physics_engine/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<FirstPersonGame> boot({Physics3DEngine? physics}) async {
    final game = await FirstPersonGame.start(physics: physics, run: false);
    addTearDown(game.dispose);
    // The shared actions: every device, the on-screen controls included.
    game.player!.getComponent<InputComponent>()!.playerIndex = -1;
    return game;
  }

  /// Fixed steps, each followed by a rendered frame (the camera, the look,
  /// the hands).
  void step(FirstPersonGame game, {int frames = 60}) {
    for (var i = 0; i < frames; i++) {
      game.engine.input.update(1 / 60);
      game.engine.world
        ..update(1 / 60)
        ..frame(1 / 60, 1);
    }
  }

  void tap(FirstPersonGame game, String button) {
    final screen = game.engine.input.onScreen;
    screen.setButton(button, true);
    step(game, frames: 1);
    screen.setButton(button, false);
    step(game, frames: 1);
  }

  Vector3 at(FirstPersonGame game) => game.player!.getComponent<TransformComponent>()!.position;

  /// Puts the player at [x], [z] on the ground, looking along [yaw] and
  /// [pitch].
  void place(FirstPersonGame game, double x, double z, {double yaw = 0, double pitch = 0}) {
    final t = game.player!.getComponent<TransformComponent>()!;
    t.position.setValues(x, -0.05, z);
    t.settlePrevious();
    game.camera!.getComponent<FirstPersonComponent>()!
      ..yaw = yaw
      ..pitch = pitch;
    step(game, frames: 20);
  }

  test('it boots without a GPU, on Jolt, the player rig as the kit expects', () async {
    final game = await boot();
    expect(game.unsupportedReason, isNotNull, reason: 'no Flutter GPU in a plain test');
    expect(game.engine.physics3D!.engine, isA<JoltPhysicsEngine>());
    step(game);
    final player = game.player!;
    expect(player.getComponent<CharacterBody3DComponent>()!.isGrounded, isTrue);
    expect(at(game).y, closeTo(0, 0.05));
    final hands = game.engine.world.findEntityByName('Hands')!;
    expect(hands.getComponent<ModelComponent>()!.layer, Model3DLayer.viewmodel);
    expect(hands.getComponent<ModelComponent>()!.castShadows, isFalse);
    final body = game.engine.world.findEntityByName('Body')!;
    expect(body.getComponent<ParentComponent>()!.parentId, player.id);
    expect(game.engine.world.findEntityByName('Shadow')!.getComponent<ModelComponent>()!.shadowOnly, isTrue);
    // The camera at the eyes, and the hands with it.
    final eye = game.engine.camera.mainCamera;
    expect(eye.position.dy, closeTo(-1.62, 0.05));
    expect(hands.getComponent<TransformComponent>()!.position.y, closeTo(-1.62, 0.1));
  });

  test('the controls have every action the kit and the camera read', () async {
    final asset = await FirstPersonGame.loadControls(rootBundle);
    for (final name in [
      'move', 'jump', 'sprint', 'crouch', 'leanLeft', 'leanRight', 'interact', 'fire', 'aim', 'reload',
      'nextItem', 'slot1', 'slot2', 'slot3', 'slot4', 'strike', 'grenade', 'heal', 'fireMode', 'attach', 'steady',
      'checkRounds', 'inspect', LookActions.pointer, LookActions.stick,
    ]) {
      expect(asset.findAction('player/$name'), isNotNull, reason: name);
    }
  });

  test('the touch stick walks the player down the course, and a jump vaults the wall', () async {
    final game = await boot();
    step(game, frames: 20);
    final screen = game.engine.input.onScreen..setStick('moveStick', const Offset(0, -1));
    step(game, frames: 55);
    expect(at(game).z, greaterThan(3), reason: 'forward is +Z');
    // Up against the wall.
    step(game, frames: 25);
    var vaulted = false;
    game.engine.world.events.on<FirstPersonMantled3DEvent>((e) => vaulted = e.vault);
    tap(game, 'jump');
    step(game, frames: 60);
    screen.setStick('moveStick', Offset.zero);
    expect(vaulted, isTrue);
    expect(at(game).z, greaterThan(5.5), reason: 'over the wall at z 5');
  });

  test('the pistol is taken from the table, and shoots a range target down', () async {
    final game = await boot();
    // In the room, facing the table (the pistol on it, 1.5 m away along −X).
    place(game, -11, 17, yaw: -math.pi / 2, pitch: -0.5);
    final reach = game.player!.getComponent<FirstPersonInteractorComponent>()!;
    expect(reach.prompt, 'Take Pistol');
    tap(game, 'use');
    step(game, frames: 110);
    final combat = game.player!.getComponent<FirstPersonCombatComponent>()!;
    expect(combat.items, ['fists', 'pistol']);
    expect(combat.weapon.id, 'pistol');
    expect(combat.state, FirstPersonCombatState.ready);
    // On the range, the first target 8 m ahead (its face at chest height).
    final target = game.engine.world.findEntityByName('Target 1')!;
    final tp = target.getComponent<TransformComponent>()!.position;
    place(game, tp.x, tp.z - 8, pitch: -math.atan2(1.62 - 1.45, 8));
    final health = target.getComponent<Health3DComponent>()!;
    for (var i = 0; i < 4 && !health.isDead; i++) {
      tap(game, 'fire');
      step(game, frames: 15);
    }
    expect(health.isDead, isTrue, reason: 'two hits take 60');
    step(game, frames: 30);
    expect(target.getComponent<PopUpTarget3DComponent>()!.fallen, greaterThan(0.9), reason: 'it fell back');
  });

  test('fists hurt a sparring dummy, which flinches', () async {
    final game = await boot();
    final dummy = game.engine.world.findEntityByName('Dummy 1')!;
    final d = dummy.getComponent<TransformComponent>()!.position;
    place(game, d.x, d.z - 1.0, pitch: -0.25);
    final hurt = <double>[];
    game.engine.world.events.on<Damaged3DEvent>((e) => hurt.add(e.amount));
    tap(game, 'fire');
    step(game, frames: 30);
    expect(hurt, [FirstPersonWeapon.fists.damage]);
    expect(dummy.getComponent<HitReaction3DComponent>()!.reacting, greaterThan(0));
  });

  test('the switch opens the gate to the range', () async {
    final game = await boot();
    final gate = game.engine.world.findEntityByName('Gate')!.getComponent<Door3DComponent>()!;
    expect(gate.locked, isTrue);
    // Before the switch, beside the gate.
    place(game, 1.6, 30.6, pitch: -0.3);
    expect(game.player!.getComponent<FirstPersonInteractorComponent>()!.prompt, 'Open the gate');
    tap(game, 'use');
    step(game, frames: 60);
    expect(gate.locked, isFalse);
    expect(gate.open, isTrue);
    expect(gate.angle.abs(), greaterThan(1.5));
  });

  /// What the player's [InputComponent] reads, pressed once: a key.
  void key(FirstPersonGame game, PhysicalKeyboardKey key) {
    const logical = LogicalKeyboardKey.unidentified;
    final keys = game.engine.input.keyboard;
    keys.handleKeyEvent(KeyDownEvent(physicalKey: key, logicalKey: logical, timeStamp: Duration.zero));
    step(game, frames: 1);
    keys.handleKeyEvent(KeyUpEvent(physicalKey: key, logicalKey: logical, timeStamp: Duration.zero));
    step(game, frames: 1);
  }

  test('the guns are taken from the range, the bipod rests on its bench', () async {
    final game = await boot();
    final combat = game.player!.getComponent<FirstPersonCombatComponent>()!;
    final reach = game.player!.getComponent<FirstPersonInteractorComponent>()!;
    // Facing the gun table from its left end: the shotgun nearer the gate.
    place(game, -4.4, 34.1, pitch: -0.62);
    expect(reach.prompt, 'Take Shotgun');
    tap(game, 'use');
    step(game, frames: 130);
    expect(combat.weapon.id, 'shotgun');
    game.camera!.getComponent<FirstPersonComponent>()!.pitch = -0.52;
    step(game, frames: 5);
    expect(reach.prompt, 'Take Rifle');
    tap(game, 'use');
    step(game, frames: 130);
    expect(combat.weapon.id, 'rifle');
    expect(combat.items, ['fists', 'shotgun', 'rifle']);
    expect(combat.state, FirstPersonCombatState.ready);
    expect(combat.canSteady, isFalse);
    place(game, 0, 36.35);
    expect(combat.canSteady, isTrue, reason: 'at the bench');
    key(game, PhysicalKeyboardKey.keyZ);
    step(game, frames: 80);
    expect(combat.steadied, isTrue);
    key(game, PhysicalKeyboardKey.keyX);
    step(game, frames: 180);
    expect(combat.isSuppressed, isTrue);
  });

  test('a grenade from the supply table, and a barrel shot among the targets', () async {
    final game = await boot();
    final combat = game.player!.getComponent<FirstPersonCombatComponent>()!;
    place(game, 4.05, 34.1, pitch: -0.57);
    expect(game.player!.getComponent<FirstPersonInteractorComponent>()!.prompt, 'Take grenades');
    tap(game, 'use');
    step(game, frames: 60);
    expect(combat.grenades, 2);
    final bangs = <Exploded3DEvent>[];
    game.engine.world.events.on<Exploded3DEvent>(bangs.add);
    place(game, -2.5, 34, pitch: -0.1);
    tap(game, 'grenade');
    step(game, frames: 45);
    expect(game.engine.world.findEntityByName('Grenade')!.getComponent<ModelComponent>()!.model, 'assets/models/grenade.glb');
    step(game, frames: 150);
    expect(bangs, hasLength(1));
    expect(combat.grenades, 1);
    // The barrel takes the target beside it down.
    combat
      ..items = ['fists', 'pistol']
      ..current = 1
      ..loaded['pistol'] = 12;
    place(game, 3.4, 40, pitch: -math.atan2(1.62 - 0.5, 7));
    step(game, frames: 60);
    for (var i = 0; i < 3 && bangs.length < 2; i++) {
      tap(game, 'fire');
      step(game, frames: 15);
    }
    expect(bangs, hasLength(2));
    expect(game.engine.world.findEntityByName('Barrel 1'), isNull);
    expect(game.engine.world.findEntityByName('Target 2')!.getComponent<Health3DComponent>()!.isDead, isTrue);
  });

  test('the worn rifle on the last ledge jams', () async {
    final game = await boot();
    final t = game.player!.getComponent<TransformComponent>()!;
    t.position.setValues(12.5, -1.8, 8.25);
    t.settlePrevious();
    game.camera!.getComponent<FirstPersonComponent>()!.pitch = -1.1;
    step(game, frames: 20);
    expect(game.player!.getComponent<FirstPersonInteractorComponent>()!.prompt, 'Take the worn rifle');
    tap(game, 'use');
    step(game, frames: 60);
    expect(game.player!.getComponent<FirstPersonCombatComponent>()!.wear['rifle'], 0.12);
  });

  test('it boots on the fake physics as well', () async {
    final game = await boot(physics: FakePhysics3DEngine());
    step(game, frames: 30);
    expect(game.player, isNotNull);
  });
}
