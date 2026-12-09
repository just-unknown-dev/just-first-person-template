// The game headless: it boots without a GPU on real Jolt physics, with the
// player rig the kit expects (the hands in the viewmodel layer, the body
// under the player, the camera at the eyes); its controls have what the kit
// reads; on the touch controls the player walks the course and vaults its
// wall, takes the pistol from the room's table, shoots a target down on the
// range, punches a sparring dummy, and the switch opens the gate — and it
// boots on the fake physics too.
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
      'nextItem', 'slot1', 'slot2', LookActions.pointer, LookActions.stick,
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
    step(game, frames: 50);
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

  test('it boots on the fake physics as well', () async {
    final game = await boot(physics: FakePhysics3DEngine());
    step(game, frames: 30);
    expect(game.player, isNotNull);
  });
}
