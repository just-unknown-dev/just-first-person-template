// Writes the game's sounds into assets/audio/: every one synthesised here,
// so the template carries no audio file nobody can make again.
//
//   dart run tool/make_sounds.dart
//
// 16-bit PCM WAV, which every platform's audio decodes. The sounds placed
// in 3-D are mono (a point has one channel); the music and the wind are
// stereo. A loop ends exactly where it starts — its filters, echoes and
// tails carry round from the end to the beginning — so it repeats without
// a click. The same code always makes the same files.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const _rate = 44100;
const _lowRate = 22050; // the music and the wind: soft sounds, half the size

void main() {
  Directory('assets/audio').createSync(recursive: true);
  // Footsteps, three of each surface (Surface3DComponent.surface).
  for (var i = 0; i < 3; i++) {
    _write('step_grass_${i + 1}', [_footstep(i)], peak: 0.45);
    _write('step_concrete_${i + 1}', [_step(i, thump: 95, centre: 2600, q: 1.2, ring: 0)], peak: 0.45);
    _write('step_wood_${i + 1}', [_step(i, thump: 130, centre: 900, q: 2.5, ring: 0.25)], peak: 0.5);
    _write('step_metal_${i + 1}', [_step(i, thump: 110, centre: 3200, q: 6, ring: 0.6)], peak: 0.45);
  }
  _write('jump', [_jump()], peak: 0.5);
  _write('land', [_land()], peak: 0.8);
  _write('slide', [_slide()], peak: 0.55);
  _write('mantle', [_mantle()], peak: 0.55);
  _write('respawn', [_respawn()], peak: 0.65);
  _write('impact', [_impact()], peak: 0.8);
  _write('punch_whoosh', [_whoosh(0.16, 900, 3200, seed: 80)], peak: 0.5);
  _write('throw', [_whoosh(0.3, 500, 2200, seed: 81)], peak: 0.55);
  _write('punch_hit', [_punchHit()], peak: 0.85);
  _write('gunshot', [_gunshot()], peak: 0.9);
  _write('gunshot_rifle', [_gunshot(seed: 141, seconds: 0.75, boom: 120, crack: 0.006, weight: 0.9, tail: 0.17)], peak: 0.85);
  _write('gunshot_shotgun', [_gunshot(seed: 142, seconds: 1.2, boom: 78, crack: 0.013, weight: 1.6, tail: 0.32)], peak: 0.95);
  _write('gunshot_quiet', [_quietShot()], peak: 0.55);
  _write('explosion', [_explosion()], peak: 0.98);
  _write('dry_click', [_click(0.06, 4200, seed: 90)], peak: 0.5);
  // What the hands do to a gun, each on its own: a clip's cues play them
  // as they happen (WeaponCue3DEvent).
  _write('mag_out', [_mix(0.22, [(0, _click(0.08, 2600, seed: 150), 0.7), (0.05, _whoosh(0.15, 900, 1700, seed: 155), 0.35)])], peak: 0.5);
  _write('mag_in', [_mix(0.2, [(0, _click(0.1, 1900, seed: 151), 1.0), (0.035, _click(0.08, 900, seed: 152), 0.7)])], peak: 0.65);
  _write('slide_back', [_mix(0.14, [(0, _whoosh(0.07, 2600, 3800, seed: 156), 0.4), (0.05, _click(0.07, 3400, seed: 153), 0.9)])], peak: 0.55);
  _write('slide_home', [_mix(0.14, [(0, _click(0.09, 2300, seed: 154), 1.0), (0.012, _click(0.06, 1200, seed: 157), 0.6)])], peak: 0.65);
  _write('bolt_back', [_mix(0.18, [(0, _whoosh(0.09, 1700, 2700, seed: 158), 0.5), (0.07, _click(0.09, 2500, seed: 159), 1.0)])], peak: 0.6);
  _write('bolt_home', [_mix(0.2, [(0, _click(0.1, 1700, seed: 162), 1.0), (0.014, _click(0.09, 750, seed: 163), 0.8)])], peak: 0.7);
  _write('shell_in', [_mix(0.18, [(0, _whoosh(0.08, 1200, 2200, seed: 164), 0.35), (0.06, _click(0.09, 1500, seed: 165), 1.0)])], peak: 0.55);
  _write('tap', [_mix(0.14, [(0, _click(0.1, 700, seed: 166), 1.0), (0.004, _click(0.05, 2100, seed: 167), 0.4)])], peak: 0.6);
  _write('selector', [_click(0.05, 3900, seed: 168)], peak: 0.45);
  _write('screw', [_screw()], peak: 0.35);
  _write('cloth', [_cloth(0.32)], peak: 0.3);
  _write('pin', [_mix(0.3, [(0, _click(0.05, 5200, seed: 169), 0.8), (0.07, _chime(const [3520.0]), 0.25)])], peak: 0.4);
  _write('inject', [_mix(0.5, [(0, _click(0.04, 1300, seed: 171), 0.5), (0.03, _whoosh(0.42, 5200, 2600, seed: 172), 0.6)])], peak: 0.4);
  _write('draw', [_draw()], peak: 0.5);
  _write('bullet_hit', [_bulletHit()], peak: 0.7);
  _write('door_open', [_door(opening: true)], peak: 0.6);
  _write('door_close', [_door(opening: false)], peak: 0.75);
  _write('button', [_chime(const [880.0, 1174.66])], peak: 0.6);
  _write('pickup', [_chime(const [659.25, 987.77, 1318.51])], peak: 0.6);
  _write('hurt', [_hurt()], peak: 0.75);
  _write('wind', _wind(), rate: _lowRate, peak: 0.5, loop: true);
  _write('music', _music(), rate: _lowRate, peak: 0.7, loop: true);
}

// ── The sounds ─────────────────────────────────────────────────────────────

/// A step on grass and earth: a soft thump, then a crunch, heel then toe.
Float64List _footstep(int variant) {
  final r = math.Random(10 + variant);
  final out = _buffer(0.2);
  final thump = 70.0 + r.nextDouble() * 25;
  final centre = 600.0 + r.nextDouble() * 500;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    // The heel's weight: a low sine that drops as it dies.
    out[i] = math.sin(2 * math.pi * thump * t * (1 - t * 1.5)) *
        math.exp(-t / 0.035) *
        0.8;
  }
  final crunch = _svf(_noise(out.length, r), centre, 1.6, _BandPass());
  final toe = (0.035 + r.nextDouble() * 0.02) * _rate;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final heel = _ar(t, 0.002, 0.03);
    final ts = (i - toe) / _rate;
    final toeEnv = ts < 0 ? 0.0 : _ar(ts, 0.002, 0.045) * 0.7;
    out[i] += crunch[i] * (heel + toeEnv) * 1.4;
  }
  return out;
}

/// A short breath of air going up, with a light rising tone.
Float64List _jump() {
  final r = math.Random(20);
  final out = _buffer(0.28);
  final air = _noise(out.length, r);
  final band = _BandPass();
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final sweep = 350 + 1600 * (t / 0.28);
    final env = _ar(t, 0.03, 0.12);
    out[i] = band.next(air[i], sweep, 1.2) * env * 1.2;
    phase += (230 + 260 * t / 0.28) / _rate;
    out[i] += math.sin(2 * math.pi * phase) * env * 0.18;
  }
  return out;
}

/// Feet coming down: a deep thud and a scatter of earth.
Float64List _land() {
  final r = math.Random(30);
  final out = _buffer(0.4);
  final dust = _onePoleLow(_noise(out.length, r), 900);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = math.sin(2 * math.pi * 58 * t * (1 - t)) * math.exp(-t / 0.08) +
        dust[i] * _ar(t, 0.003, 0.09) * 1.3;
  }
  return out;
}

/// Coming back: a swell that rises and shimmers, then is gone.
Float64List _respawn() {
  final r = math.Random(60);
  final out = _buffer(0.9);
  final air = _noise(out.length, r);
  final band = _BandPass();
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final env = math.pow(math.sin(math.pi * math.min(1.0, t / 0.9)), 1.6).toDouble();
    phase += (320 + 700 * t / 0.9) / _rate;
    final shimmer = 0.6 + 0.4 * math.sin(2 * math.pi * 14 * t);
    out[i] = (math.sin(2 * math.pi * phase) * 0.5 +
            math.sin(2 * math.pi * phase * 2.01) * 0.2) *
        env *
        shimmer;
    out[i] += band.next(air[i], 1200 + 2400 * t / 0.9, 2.5) * env * 0.5;
  }
  return out;
}

/// Something solid bumping into something: a short wooden knock.
Float64List _impact() {
  final r = math.Random(70);
  final out = _buffer(0.25);
  final knock = _svf(_noise(out.length, r), 520, 3, _BandPass());
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = math.sin(2 * math.pi * 115 * t) * math.exp(-t / 0.04) * 0.9 +
        math.sin(2 * math.pi * 287 * t) * math.exp(-t / 0.025) * 0.35 +
        knock[i] * _ar(t, 0.001, 0.03) * 1.5;
  }
  return out;
}

/// A step on a hard surface: a thump, the sole's slap through a band-pass
/// at [centre], and [ring] of a metallic or hollow ring.
Float64List _step(int variant, {required double thump, required double centre, required double q, required double ring}) {
  final r = math.Random(200 + variant + centre ~/ 10);
  final out = _buffer(0.22);
  final slap = _svf(_noise(out.length, r), centre * (0.9 + r.nextDouble() * 0.2), q, _BandPass());
  final f = thump * (0.9 + r.nextDouble() * 0.2);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = math.sin(2 * math.pi * f * t) * math.exp(-t / 0.03) * 0.7 +
        slap[i] * _ar(t, 0.001, 0.025) * 1.6 +
        (math.sin(2 * math.pi * centre * 0.53 * t) + math.sin(2 * math.pi * centre * 0.81 * t)) *
            math.exp(-t / 0.07) *
            ring *
            0.25;
  }
  return out;
}

/// Sliding along the floor: a long scrape that fades as it slows.
Float64List _slide() {
  final r = math.Random(110);
  final out = _buffer(0.7);
  final grit = _noise(out.length, r);
  final band = _BandPass();
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = band.next(grit[i], 1800 - 1100 * t / 0.7, 0.9) * _ar(t, 0.02, 0.28) * 1.2;
  }
  return out;
}

/// Hauling up onto a ledge: hands slap down, then a soft heave.
Float64List _mantle() {
  final r = math.Random(120);
  final out = _buffer(0.6);
  final slap = _svf(_noise(out.length, r), 1400, 1.5, _BandPass());
  final heave = _svf(_noise(out.length, r), 450, 0.8, _BandPass());
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final second = t - 0.04;
    out[i] = slap[i] * (_ar(t, 0.001, 0.02) + (second < 0 ? 0 : _ar(second, 0.001, 0.02))) * 1.5 +
        heave[i] * math.pow(math.sin(math.pi * math.min(1.0, t / 0.6)), 2).toDouble() * 0.5;
  }
  return out;
}

/// Air pushed aside: band-passed noise sweeping from [from] to [to] Hz.
Float64List _whoosh(double seconds, double from, double to, {required int seed}) {
  final r = math.Random(seed);
  final out = _buffer(seconds);
  final air = _noise(out.length, r);
  final band = _BandPass();
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate, u = t / seconds;
    out[i] = band.next(air[i], from + (to - from) * u, 1.4) * math.sin(math.pi * u) * 1.3;
  }
  return out;
}

/// A blow landing: a body thud and a sharp slap.
Float64List _punchHit() {
  final r = math.Random(130);
  final out = _buffer(0.3);
  final slap = _svf(_noise(out.length, r), 2200, 1.1, _BandPass());
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = math.sin(2 * math.pi * 75 * t * (1 - t * 2)) * math.exp(-t / 0.06) + slap[i] * _ar(t, 0.0005, 0.018) * 2.2;
  }
  return out;
}

/// A shot: a crack dying over [crack] s, a low boom from [boom] Hz and as
/// heavy as [weight], and a tail off the walls dying over [tail] s. The
/// pistol's by default.
Float64List _gunshot({
  int seed = 140,
  double seconds = 0.9,
  double boom = 95,
  double crack = 0.008,
  double weight = 1.1,
  double tail = 0.22,
}) {
  final r = math.Random(seed);
  final out = _buffer(seconds);
  final snap = _noise(out.length, r);
  final walls = _onePoleLow(_noise(out.length, r), 1400);
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    phase += (boom - 50 * boom / 95 * math.min(1.0, t / 0.15)) / _rate;
    out[i] = snap[i] * _ar(t, 0.0003, crack) * 1.6 +
        math.sin(2 * math.pi * phase) * math.exp(-t / 0.09) * weight +
        walls[i] * _ar(t, 0.004, tail) * 1.4;
  }
  return out;
}

/// A shot through a suppressor: a soft puff, and the bolt.
Float64List _quietShot() {
  final r = math.Random(143);
  final puff = _onePoleLow(_noise((0.3 * _rate).round(), r), 1100);
  for (var i = 0; i < puff.length; i++) {
    final t = i / _rate;
    puff[i] = puff[i] * _ar(t, 0.001, 0.035) * 2 + math.sin(2 * math.pi * 140 * t) * math.exp(-t / 0.03) * 0.5;
  }
  return _mix(0.3, [(0, puff, 1.0), (0.03, _click(0.08, 2300, seed: 144), 0.45)]);
}

/// A grenade, or a barrel: a crack, a boom that falls away, and a long
/// rumble with debris in it.
Float64List _explosion() {
  final r = math.Random(145);
  final out = _buffer(2.4);
  final crack = _noise(out.length, r);
  final rumble = _onePoleLow(_onePoleLow(_noise(out.length, r), 420), 420);
  final grit = _svf(_noise(out.length, r), 1800, 1, _BandPass());
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    phase += (30 + 48 * math.exp(-t / 0.12)) / _rate;
    // Debris: grains that come and go.
    final fall = t < 0.25 ? 0.0 : math.pow(math.sin(2 * math.pi * 11 * t + 3 * math.sin(2 * math.pi * 1.7 * t)).abs(), 12) * math.exp(-(t - 0.25) / 0.45);
    out[i] = crack[i] * _ar(t, 0.0005, 0.03) * 1.3 +
        math.sin(2 * math.pi * phase) * math.exp(-t / 0.35) * 1.5 +
        rumble[i] * _ar(t, 0.01, 0.6) * 5 +
        grit[i] * fall * 0.35;
  }
  return out;
}

/// Something screwed on or off: a run of fine clicks.
Float64List _screw() => _mix(0.34, [
  for (var i = 0; i < 9; i++) (i * 0.034, _click(0.03, 3000 + 140.0 * (i % 3), seed: 180 + i), 0.6 + 0.4 * math.sin(math.pi * i / 8)),
]);

/// A sleeve moving: a soft rustle.
Float64List _cloth(double seconds) {
  final r = math.Random(161);
  final out = _buffer(seconds);
  final cloth = _svf(_noise(out.length, r), 1100, 0.7, _BandPass());
  for (var i = 0; i < out.length; i++) {
    final u = i / out.length;
    out[i] = cloth[i] * math.sin(math.pi * u) * (0.7 + 0.3 * math.sin(2 * math.pi * 3.2 * u));
  }
  return out;
}

/// [sounds] over [seconds], each starting at its own second, at its own
/// level.
Float64List _mix(double seconds, List<(double start, Float64List sound, double level)> sounds) {
  final out = _buffer(seconds);
  for (final (start, sound, level) in sounds) {
    final from = (start * _rate).round();
    for (var i = 0; i < sound.length && from + i < out.length; i++) {
      out[from + i] += sound[i] * level;
    }
  }
  return out;
}

/// A small mechanical click at about [hz].
Float64List _click(double seconds, double hz, {required int seed}) {
  final r = math.Random(seed);
  final out = _buffer(seconds);
  final tick = _svf(_noise(out.length, r), hz, 4, _BandPass());
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = tick[i] * _ar(t, 0.0003, 0.008) * 2 + math.sin(2 * math.pi * hz * 0.31 * t) * math.exp(-t / 0.01) * 0.3;
  }
  return out;
}

/// Taking something in hand: a rustle and a click.
Float64List _draw() {
  final r = math.Random(160);
  final out = _buffer(0.35);
  final cloth = _svf(_noise(out.length, r), 1100, 0.7, _BandPass());
  final click = _click(0.08, 3000, seed: 161);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = cloth[i] * math.sin(math.pi * math.min(1.0, t / 0.25)) * 0.8;
    final c = i - (0.22 * _rate).round();
    if (c >= 0 && c < click.length) out[i] += click[c];
  }
  return out;
}

/// A shot striking something hard: a dull smack and a short ping.
Float64List _bulletHit() {
  final r = math.Random(170);
  final out = _buffer(0.35);
  final dust = _onePoleLow(_noise(out.length, r), 2500);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = dust[i] * _ar(t, 0.0005, 0.03) * 1.5 +
        math.sin(2 * math.pi * 2100 * t) * math.exp(-t / 0.05) * 0.25 +
        math.sin(2 * math.pi * 160 * t) * math.exp(-t / 0.03) * 0.6;
  }
  return out;
}

/// A door: a creak as it swings, then (shutting) a thud as it meets the
/// frame.
Float64List _door({required bool opening}) {
  final r = math.Random(opening ? 180 : 181);
  final out = _buffer(opening ? 0.7 : 0.6);
  final grain = _noise(out.length, r);
  final band = _BandPass();
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = band.next(grain[i], 420 + 260 * math.sin(2 * math.pi * 3 * t), 9) *
        (opening ? math.sin(math.pi * math.min(1.0, t / 0.7)) : _ar(t, 0.05, 0.12)) *
        0.9;
    if (!opening) {
      final s = t - 0.32;
      if (s >= 0) out[i] += math.sin(2 * math.pi * 90 * s) * math.exp(-s / 0.07) * 1.2;
    }
  }
  return out;
}

/// A soft chime: [notes] rung one after another.
Float64List _chime(List<double> notes) {
  final out = _buffer(0.5 + notes.length * 0.08);
  for (var n = 0; n < notes.length; n++) {
    _bell(out, notes[n], n * 0.07, 0.35, 0.7);
  }
  return out;
}

/// Being hurt: a muffled thump felt more than heard.
Float64List _hurt() {
  final r = math.Random(190);
  final out = _buffer(0.4);
  final body = _onePoleLow(_noise(out.length, r), 500);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = math.sin(2 * math.pi * 55 * t) * math.exp(-t / 0.12) + body[i] * _ar(t, 0.002, 0.08) * 1.5;
  }
  return out;
}

/// Wind over open ground, in stereo: gusts that come and go, a little
/// different on each side.
List<Float64List> _wind() {
  const seconds = 6.0;
  final channels = <Float64List>[];
  for (var c = 0; c < 2; c++) {
    final r = math.Random(110 + c);
    final noise = _noise((seconds * _lowRate).round(), r);
    final band = _BandPass();
    final out = Float64List(noise.length);
    // Twice round the loop, keeping the second: the filter carries over
    // the seam.
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < noise.length; i++) {
        final t = i / _lowRate;
        final lfo = math.sin(2 * math.pi * (t / seconds * 2) + c * 1.7);
        final centre = 380 + 220 * lfo + 60 * math.sin(2 * math.pi * t / seconds * 5);
        final v = band.next(noise[i], centre, 0.9, rate: _lowRate);
        final gust = 0.55 + 0.45 * math.sin(2 * math.pi * t / seconds * 3 + c);
        out[i] = v * gust;
      }
    }
    channels.add(out);
  }
  return channels;
}

/// Sixteen seconds of calm music for exploring: pad, bass, a plucked
/// arpeggio and a shaker, at 120 beats a minute — Cmaj7, Am7, Fmaj7, G6,
/// two bars each — with an echo and a room that carry over the loop.
List<Float64List> _music() {
  const seconds = 16.0;
  const beat = 0.5;
  final n = (seconds * _lowRate).round();
  final left = Float64List(n), right = Float64List(n);
  final r = math.Random(120);

  // MIDI notes.
  const chords = [
    [48, 52, 55, 59], // Cmaj7
    [45, 48, 52, 55], // Am7
    [41, 45, 48, 52], // Fmaj7
    [43, 47, 50, 52], // G6
  ];
  double hz(int note) => 440 * math.pow(2, (note - 69) / 12).toDouble();

  void add(Float64List into, int at, Float64List sound, double gain) {
    for (var i = 0; i < sound.length; i++) {
      into[(at + i) % n] += sound[i] * gain;
    }
  }

  for (var c = 0; c < chords.length; c++) {
    final start = (c * 4 * seconds / 16 * _lowRate).round(); // 4 s a chord
    final chord = chords[c];
    // Pad: the chord an octave up, soft and slightly detuned left from right.
    for (final note in chord) {
      add(left, start, _pad(hz(note + 12) * 0.997, 4.6), 0.11);
      add(right, start, _pad(hz(note + 12) * 1.003, 4.6), 0.11);
    }
    // Bass on beats one and three.
    for (var b = 0; b < 8; b += 2) {
      final at = start + (b * beat * _lowRate).round();
      final bass = _pluck(hz(chord[0] - 12), 0.9, bright: 0.2);
      add(left, at, bass, 0.5);
      add(right, at, bass, 0.5);
    }
    // Arpeggio: eighth notes up the chord and back, left of centre then right.
    const pattern = [0, 1, 2, 3, 2, 1, 2, 3];
    for (var e = 0; e < 16; e++) {
      final at = start + (e * beat / 2 * _lowRate).round();
      final note = chord[pattern[e % pattern.length]] + 24;
      final pluck = _pluck(hz(note), 0.6, bright: 0.6);
      final side = e.isEven ? 0.35 : 0.65;
      add(left, at, pluck, 0.16 * (1 - side) * 2);
      add(right, at, pluck, 0.16 * side * 2);
    }
  }
  // Shaker on the off-beats.
  for (var b = 0; b < 32; b++) {
    final at = ((b + 0.5) * beat * _lowRate).round();
    final shake = _shaker(r);
    add(left, at, shake, 0.05);
    add(right, at, shake, 0.04);
  }
  // A dotted-eighth echo, crossing sides, carried round the loop.
  final delay = (beat * 0.75 * _lowRate).round();
  for (var pass = 0; pass < 2; pass++) {
    for (var i = 0; i < n; i++) {
      final j = (i - delay) % n;
      final l = left[i], rr = right[i];
      left[i] = l + right[j < 0 ? j + n : j] * 0.22;
      right[i] = rr + left[j < 0 ? j + n : j] * 0.22;
    }
  }
  return [_room(left, 0), _room(right, 1)];
}

// ── Instruments ────────────────────────────────────────────────────────────

/// A bell-like tone into [out]: partials falling away, struck at [at] s.
void _bell(Float64List out, double hz, double at, double decay, double level) {
  final start = (at * _rate).round();
  const partials = [(1.0, 1.0), (2.0, 0.35), (3.01, 0.15), (4.2, 0.06)];
  for (var i = start; i < out.length; i++) {
    final t = (i - start) / _rate;
    var v = 0.0;
    for (final (ratio, weight) in partials) {
      v += math.sin(2 * math.pi * hz * ratio * t) * weight * math.exp(-t * ratio / decay);
    }
    out[i] += v * level * math.min(1.0, t / 0.002);
  }
}

/// A plucked string: harmonics that die faster the higher they are.
Float64List _pluck(double hz, double seconds, {double bright = 0.5}) {
  final out = Float64List((seconds * _lowRate).round());
  for (var i = 0; i < out.length; i++) {
    final t = i / _lowRate;
    var v = 0.0;
    for (var h = 1; h <= 6; h++) {
      if (hz * h > _lowRate / 2.2) break;
      v += math.sin(2 * math.pi * hz * h * t) *
          math.pow(bright, h - 1) *
          math.exp(-t * (2.5 + h * 1.5));
    }
    out[i] = v * math.min(1.0, t / 0.004);
  }
  return out;
}

/// A soft pad: a few detuned triangles, slow in and slow out.
Float64List _pad(double hz, double seconds) {
  final out = Float64List((seconds * _lowRate).round());
  for (var i = 0; i < out.length; i++) {
    final t = i / _lowRate;
    var v = 0.0;
    for (final detune in const [0.996, 1.0, 1.004]) {
      final p = (hz * detune * t) % 1.0;
      v += 1 - 4 * (p - 0.5).abs(); // triangle
    }
    final env = math.min(1.0, t / 1.2) * math.min(1.0, (seconds - t) / 1.2);
    out[i] = v / 3 * env;
  }
  return _onePoleLow(out, 1800, rate: _lowRate);
}

/// A shaker: a hiss of high noise, quick in and out.
Float64List _shaker(math.Random r) {
  final out = Float64List((0.09 * _lowRate).round());
  var last = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _lowRate;
    final white = r.nextDouble() * 2 - 1;
    final high = white - last; // a crude high-pass
    last = white;
    out[i] = high * _ar(t, 0.01, 0.03);
  }
  return out;
}

/// A small room: Schroeder's four combs and two all-passes, run twice round
/// the loop so the reverb's tail at the end sounds at the start.
Float64List _room(Float64List dry, int side) {
  final n = dry.length;
  final combs = [1116, 1188, 1277, 1356].map((d) => (d * _lowRate / 44100).round() + side * 11).toList();
  final wet = Float64List(n);
  for (final d in combs) {
    final line = Float64List(d);
    var at = 0, low = 0.0;
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < n; i++) {
        final y = line[at];
        low = y * 0.8 + low * 0.2; // damping
        line[at] = dry[i] + low * 0.78;
        at = (at + 1) % d;
        if (pass == 1) wet[i] += y * 0.25;
      }
    }
  }
  var out = wet;
  for (final d in [556, 441]) {
    final size = (d * _lowRate / 44100).round();
    final line = Float64List(size);
    final next = Float64List(n);
    var at = 0;
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < n; i++) {
        final buffered = line[at];
        final y = -out[i] + buffered;
        line[at] = out[i] + buffered * 0.5;
        at = (at + 1) % size;
        next[i] = y;
      }
    }
    out = next;
  }
  final mixed = Float64List(n);
  for (var i = 0; i < n; i++) {
    mixed[i] = dry[i] * 0.8 + out[i] * 0.3;
  }
  return mixed;
}

// ── Building blocks ────────────────────────────────────────────────────────

Float64List _buffer(double seconds) => Float64List((seconds * _rate).round());

Float64List _noise(int length, math.Random r) =>
    Float64List.fromList(List.generate(length, (_) => r.nextDouble() * 2 - 1));

/// Attack then exponential release: 0 → 1 over [attack] s, then falling
/// by e every [release] s.
double _ar(double t, double attack, double release) =>
    t < attack ? t / attack : math.exp(-(t - attack) / release);

/// A one-pole low-pass at [hz].
Float64List _onePoleLow(Float64List input, double hz, {int rate = _rate}) {
  final k = 1 - math.exp(-2 * math.pi * hz / rate);
  final out = Float64List(input.length);
  var y = 0.0;
  for (var i = 0; i < input.length; i++) {
    y += k * (input[i] - y);
    out[i] = y;
  }
  return out;
}

/// [input] through a band-pass at a fixed [hz].
Float64List _svf(Float64List input, double hz, double q, _BandPass band) {
  final out = Float64List(input.length);
  for (var i = 0; i < input.length; i++) {
    out[i] = band.next(input[i], hz, q);
  }
  return out;
}

/// A state-variable band-pass (Chamberlin), retunable sample by sample.
class _BandPass {
  double _low = 0, _band = 0;

  double next(double x, double hz, double q, {int rate = _rate}) {
    final f = 2 * math.sin(math.pi * math.min(hz, rate / 6) / rate);
    _low += f * _band;
    final high = x - _low - _band / q;
    _band += f * high;
    return _band;
  }
}

// ── WAV ────────────────────────────────────────────────────────────────────

/// Writes [channels] (one for mono) as assets/audio/[name].wav, scaled so
/// its loudest sample is [peak]. A sound that is not a [loop] fades in and
/// out over a few milliseconds, so it starts and stops without a click.
void _write(
  String name,
  List<Float64List> channels, {
  int rate = _rate,
  double peak = 0.8,
  bool loop = false,
}) {
  if (!loop) {
    final fadeIn = (0.002 * rate).round(), fadeOut = (0.012 * rate).round();
    for (final c in channels) {
      for (var i = 0; i < fadeIn && i < c.length; i++) {
        c[i] *= i / fadeIn;
      }
      for (var i = 0; i < fadeOut && i < c.length; i++) {
        c[c.length - 1 - i] *= i / fadeOut;
      }
    }
  }
  var max = 1e-9;
  for (final c in channels) {
    for (final v in c) {
      max = math.max(max, v.abs());
    }
  }
  final scale = peak / max;
  final frames = channels.first.length;
  final count = channels.length;
  final data = ByteData(44 + frames * count * 2);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + frames * count * 2, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, count, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * count * 2, Endian.little)
    ..setUint16(32, count * 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, frames * count * 2, Endian.little);
  var at = 44;
  for (var i = 0; i < frames; i++) {
    for (final c in channels) {
      final v = (c[i] * scale * 32767).round().clamp(-32768, 32767);
      data.setInt16(at, v, Endian.little);
      at += 2;
    }
  }
  final file = File('assets/audio/$name.wav')..writeAsBytesSync(data.buffer.asUint8List());
  final kind = count == 1 ? 'mono' : 'stereo';
  stdout.writeln('${file.path}: $kind, ${(frames / rate).toStringAsFixed(2)} s, ${file.lengthSync() ~/ 1024} KB');
}
