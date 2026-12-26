// The game in a real window, drawing with Flutter GPU and running on Jolt:
//   flutter test integration_test -d windows
// It looks down the course with bare fists (build/fp_start.png), down at
// its own feet (build/fp_down.png), takes the pistol from the room's table
// and holds it (build/fp_pistol.png), aims down its sights at the range
// (build/fp_aim.png), and faces the sparring dummies (build/fp_dummies.png).
// Then the guns on the range: the tables, the bench and the barrels
// (build/fp_range.png), the rifle and the shotgun held, aimed, fired,
// loaded, looked over, cleared, fitted and struck with, a grenade thrown, a
// syringe used, a door pushed and a barrel blown up, a picture of each
// (build/fp_move_*.png).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_first_person_template/game/first_person_game.dart';
import 'package:just_first_person_template/main.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';
import 'package:just_graphics_engine/testing.dart';

/// The key of each move (assets/input/game.input.json), by its USB code.
const _keys = {
  'slot2': 0x0007001f, 'slot3': 0x00070020, 'slot4': 0x00070021, 'reload': 0x00070015, 'interact': 0x00070009, //
  'fireMode': 0x00070005, 'strike': 0x00070019, 'grenade': 0x0007000a, 'heal': 0x0007000b, 'attach': 0x0007001b, //
  'steady': 0x0007001d, 'checkRounds': 0x00070017, 'inspect': 0x0007000c, //
};

World world(FirstPersonGame game) => game.engine.world;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the course, the hands, the body, the pistol and the dummies are drawn', (tester) async {
    final game = (await tester.runAsync(() => FirstPersonGame.start()))!;
    final service = game.engine.graphics3D!;
    expect(service.isSupported, isTrue, reason: service.unsupportedReason);
    await tester.runAsync(() async {
      for (final e in game.engine.world.query([ModelComponent])) {
        await service.models.load(e.getComponent<ModelComponent>()!.model);
      }
    });
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: FirstPersonApp(game: game)));
    final player = game.player!..getComponent<InputComponent>()!.playerIndex = -1;
    final eyes = game.camera!.getComponent<FirstPersonComponent>()!;

    Future<void> wait(int frames) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> shot(String name) async {
      await tester.runAsync(() async => service.sceneRenderer.lastFrame);
      await tester.pump(const Duration(milliseconds: 16));
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = (await tester.runAsync(() => boundary.toImage()))!;
      final png = (await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.png)))!;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        File('build/$name.png').writeAsBytesSync(png.buffer.asUint8List());
      }
      final px = (await tester.runAsync(() => readPixels(image)))!;
      // ignore: avoid_print
      print('SHOT $name ${image.width}x${image.height} centre ${px.atFraction(0.5, 0.5)} '
          'low right ${px.atFraction(0.72, 0.85)} ${service.renderer.stats}');
    }

    void place(double x, double z, {double yaw = 0, double pitch = 0}) {
      final t = player.getComponent<TransformComponent>()!;
      t.position.setValues(x, -0.05, z);
      t.settlePrevious();
      eyes
        ..yaw = yaw
        ..pitch = pitch;
    }

    await wait(60);
    await shot('fp_start');
    expect(service.renderer.stats.instances, greaterThan(10));

    eyes.pitch = -1.2;
    await wait(30);
    await shot('fp_down');

    // In the room, the pistol taken from the table.
    place(-11, 17, yaw: -math.pi / 2, pitch: -0.5);
    await wait(30);
    game.engine.input.onScreen.setButton('use', true);
    await wait(2);
    game.engine.input.onScreen.setButton('use', false);
    await wait(120);
    final combat = player.getComponent<FirstPersonCombatComponent>()!;
    expect(combat.weapon.id, 'pistol');
    place(0, 34, pitch: -0.02);
    await wait(40);
    await shot('fp_pistol');

    game.engine.input.onScreen.setButton('aim', true);
    await wait(40);
    await shot('fp_aim');
    game.engine.input.onScreen.setButton('aim', false);

    place(12, 21, pitch: -0.12);
    await wait(40);
    await shot('fp_dummies');

    // The range, and every move with the guns: the moment asked for of
    // each, the act's own clock giving when.
    place(0, 33.2, pitch: -0.3);
    combat
      ..current = 0
      ..items = ['fists', 'pistol', 'rifle', 'shotgun']
      ..readied.addAll(['rifle', 'shotgun'])
      ..loaded.addAll({'pistol': 12, 'rifle': 30, 'shotgun': 6})
      ..grenades = 3
      ..syringes = 2;
    await wait(30);
    await shot('fp_range');

    Future<void> until(bool Function() done, String what, {int most = 400}) async {
      for (var i = 0; i < most && !done(); i++) {
        await wait(1);
      }
      expect(done(), isTrue, reason: what);
    }

    /// Presses the key of the action [name] for two frames.
    Future<void> press(String name) async {
      final key = PhysicalKeyboardKey(_keys[name]!);
      const logical = LogicalKeyboardKey.unidentified;
      final keys = game.engine.input.keyboard;
      keys.handleKeyEvent(KeyDownEvent(physicalKey: key, logicalKey: logical, timeStamp: Duration.zero));
      await wait(2);
      keys.handleKeyEvent(KeyUpEvent(physicalKey: key, logicalKey: logical, timeStamp: Duration.zero));
    }

    /// Has [action] done and a picture of it [at] seconds in, then waits
    /// until the hands are free.
    Future<void> move(String action, String name, double at) async {
      await press(action);
      await until(() => combat.doing != FirstPersonDoing.nothing && combat.actTime >= at, '$name at $at');
      await shot('fp_move_$name');
      await until(() => combat.doing == FirstPersonDoing.nothing, '$name over', most: 900);
    }

    Future<void> hold(String slot, String id) async {
      await press(slot);
      await until(() => combat.weapon.id == id && combat.state == FirstPersonCombatState.ready, id);
      await wait(20);
    }

    place(0.2, 34.2, pitch: -0.02);
    await hold('slot3', 'rifle');
    await shot('fp_move_rifle');
    game.engine.input.onScreen.setButton('fire', true);
    await until(() => combat.rounds < 30, 'the rifle fires');
    await shot('fp_move_rifle_fire');
    game.engine.input.onScreen.setButton('fire', false);
    await wait(30);
    game.engine.input.onScreen.setButton('aim', true);
    await wait(40);
    await shot('fp_move_rifle_aim');
    game.engine.input.onScreen.setButton('aim', false);
    await wait(30);
    await move('reload', 'rifle_reload', 1.2);
    combat.loaded['rifle'] = 0;
    await move('reload', 'rifle_reload_empty', 1.55);
    await move('checkRounds', 'rifle_check', 1.0);
    await move('fireMode', 'rifle_mode', 0.3);
    await move('inspect', 'rifle_inspect', 1.6);
    combat.jams['rifle'] = 1;
    await wait(20);
    await shot('fp_move_rifle_jam');
    await move('reload', 'rifle_clear', 1.3);
    await move('attach', 'rifle_suppress', 1.3);
    await wait(20);
    await shot('fp_move_rifle_quiet');
    await move('strike', 'rifle_strike', 0.3);
    var bangs = 0;
    world(game).events.on<Exploded3DEvent>((_) => bangs++);
    await move('grenade', 'grenade_throw', 0.26);
    await until(() => bangs > 0, 'the grenade gone off');
    await wait(3);
    await shot('fp_move_explosion');
    player.getComponent<Health3DComponent>()!.current = 40;
    await move('heal', 'heal', 1.2);
    place(0, 36.35, pitch: -0.05);
    await wait(30);
    await shot('fp_move_bench');
    await move('steady', 'rifle_bipod', 0.55);
    await wait(20);
    await shot('fp_move_rifle_steadied');

    place(0.2, 34.2, pitch: -0.02);
    await wait(90);
    await hold('slot4', 'shotgun');
    await shot('fp_move_shotgun');
    game.engine.input.onScreen.setButton('fire', true);
    await until(() => combat.rounds < 6, 'the shotgun fires');
    game.engine.input.onScreen.setButton('fire', false);
    await shot('fp_move_shotgun_fire');
    await wait(40);
    game.engine.input.onScreen.setButton('aim', true);
    await wait(40);
    await shot('fp_move_shotgun_aim');
    game.engine.input.onScreen.setButton('aim', false);
    combat.loaded['shotgun'] = 4;
    await wait(20);
    await press('reload');
    await until(() => combat.doing == FirstPersonDoing.loadShell && combat.actTime >= 0.25, 'a shell in');
    await shot('fp_move_shotgun_shell');
    await until(() => combat.doing == FirstPersonDoing.nothing, 'loaded', most: 900);
    await move('strike', 'shotgun_strike', 0.34);

    // The pistol's own.
    await hold('slot2', 'pistol');
    await move('checkRounds', 'pistol_check', 0.8);
    combat.loaded['pistol'] = 0;
    await move('reload', 'pistol_reload_empty', 0.9);
    await move('inspect', 'pistol_inspect', 1.2);

    // A door pushed with the free hand, the pistol still up.
    place(-7.9, 17, yaw: -math.pi / 2, pitch: -0.1);
    await wait(30);
    await press('interact');
    await wait(3);
    await shot('fp_move_door');

    // A barrel among the targets.
    final target = world(game).findEntityByName('Barrel 1') ?? world(game).findEntityByName('Barrel 2')!;
    final t = target.getComponent<TransformComponent>()!.position;
    target.getComponent<Health3DComponent>()!.current = 1;
    place(t.x, t.z - 6, pitch: -math.atan2(1.62 - 0.5, 6));
    await wait(40);
    final before = bangs;
    game.engine.input.onScreen.setButton('fire', true);
    await wait(2);
    game.engine.input.onScreen.setButton('fire', false);
    await until(() => bangs > before, 'the barrel shot', most: 60);
    await wait(3);
    await shot('fp_move_barrel');

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(game.dispose);
  });
}
