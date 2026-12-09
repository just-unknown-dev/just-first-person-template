// The game in a real window, drawing with Flutter GPU and running on Jolt:
//   flutter test integration_test -d windows
// It looks down the course with bare fists (build/fp_start.png), down at
// its own feet (build/fp_down.png), takes the pistol from the room's table
// and holds it (build/fp_pistol.png), aims down its sights at the range
// (build/fp_aim.png), and faces the sparring dummies (build/fp_dummies.png).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_first_person_template/game/first_person_game.dart';
import 'package:just_first_person_template/main.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';
import 'package:just_graphics_engine/testing.dart';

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
    await wait(60);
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

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(game.dispose);
  });
}
