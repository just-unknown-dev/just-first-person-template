// The hands' clips and the sounds against what the kit does with them: each
// act's clip is in fp_arms.glb and as long as the act says, each clip that
// goes on is there, and every cue has a sound.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_first_person_template/game/game_audio.dart';

/// Every clip in the GLB at [path] and its seconds.
Map<String, double> _clipsOf(String path) {
  final bytes = File(path).readAsBytesSync();
  final length = ByteData.sublistView(bytes).getUint32(12, Endian.little);
  final json = jsonDecode(utf8.decode(bytes.sublist(20, 20 + length))) as Map<String, dynamic>;
  final accessors = json['accessors'] as List;
  return {
    for (final a in (json['animations'] as List).cast<Map<String, dynamic>>())
      a['name'] as String: [
        for (final s in a['samplers'] as List) (((accessors[s['input'] as int] as Map)['max'] as List).first as num).toDouble(),
      ].reduce(math.max),
  };
}

void main() {
  final clips = _clipsOf('assets/models/fp_arms.glb');
  final weapons = FirstPersonWeapons.all.values;
  final acts = [
    for (final w in weapons)
      ...[
        w.draw, w.ready, w.holster, w.reload, w.reloadEmpty, w.loadStart, w.loadShell, w.loadEnd, w.check, w.inspect,
        w.modeSwitch, w.suppress, w.unsuppress, w.bipodDown, w.bipodUp, ...w.clear, ...w.strikes, //
      ].nonNulls,
    FirstPersonWeapons.throwGrenade, FirstPersonWeapons.useSyringe,
    FirstPersonWeapons.press, FirstPersonWeapons.push, FirstPersonWeapons.grab, //
  ];

  test('every act is as long as its clip', () {
    for (final a in acts) {
      expect(clips, contains(a.clip));
      expect(a.length, closeTo(clips[a.clip]!, 0.02), reason: a.clip);
    }
  });

  test('every clip that goes on is there, and no clip is without a use', () {
    final used = {
      for (final a in acts) a.clip,
      for (final w in weapons) ...[w.idle, w.walk, w.sprint, w.fidget, w.aim, w.aimFire, ...w.fire].where((c) => c.isNotEmpty),
      // The player's own (FirstPersonViewmodelSystem).
      'interact', 'carry', 'carry_start', 'throw', 'mantle', 'ladder',
    };
    expect(clips.keys, containsAll(used));
    expect(clips.keys.toSet().difference(used), isEmpty);
  });

  test('every cue has a sound, and every sound a file', () {
    for (final a in acts) {
      for (final (_, cue) in a.cues) {
        expect(GameSounds.cues, contains(cue), reason: a.clip);
      }
    }
    for (final s in GameSounds.all) {
      expect(File(s).existsSync(), isTrue, reason: s);
    }
  });
}
