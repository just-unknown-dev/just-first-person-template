// Writes the game's particle effects into assets/particles/: the editor's
// presets, to change in its particle window. Run it to start them over (it
// needs Flutter, hence the test runner):
//
//   flutter test tool/make_effects.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine_editor/particles.dart';

void main() {
  test('writes the particle effects', () {
    Directory('assets/particles').createSync(recursive: true);
    for (final (name, preset) in [('muzzle_flash', ParticlePreset.muzzleFlash), ('explosion', ParticlePreset.explosion)]) {
      File('assets/particles/$name.particles.json').writeAsStringSync(preset.file.encode());
    }
  });
}
