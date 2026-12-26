import 'dart:math' as math;

import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

/// The game's sound files (made by `dart run tool/make_sounds.dart`).
abstract final class GameSounds {
  /// Footsteps by surface (`Surface3DComponent.surface`), three of each.
  static const surfaces = ['concrete', 'grass', 'wood', 'metal'];

  /// The footsteps on [surface] (concrete for one it has none of).
  static List<String> steps(String surface) {
    final s = surfaces.contains(surface) ? surface : (surface == 'ladder' ? 'metal' : 'concrete');
    return [for (var i = 1; i <= 3; i++) 'assets/audio/step_${s}_$i.wav'];
  }

  static const jump = 'assets/audio/jump.wav';
  static const land = 'assets/audio/land.wav';
  static const slide = 'assets/audio/slide.wav';
  static const mantle = 'assets/audio/mantle.wav';
  static const respawn = 'assets/audio/respawn.wav';
  static const impact = 'assets/audio/impact.wav';
  static const whoosh = 'assets/audio/punch_whoosh.wav';
  static const punchHit = 'assets/audio/punch_hit.wav';
  static const gunshot = 'assets/audio/gunshot.wav';
  static const quietShot = 'assets/audio/gunshot_quiet.wav';
  static const explosion = 'assets/audio/explosion.wav';
  static const dryClick = 'assets/audio/dry_click.wav';
  static const bulletHit = 'assets/audio/bullet_hit.wav';
  static const doorOpen = 'assets/audio/door_open.wav';
  static const doorClose = 'assets/audio/door_close.wav';
  static const button = 'assets/audio/button.wav';
  static const pickup = 'assets/audio/pickup.wav';
  static const throwing = 'assets/audio/throw.wav';
  static const hurt = 'assets/audio/hurt.wav';

  /// A shot with each weapon (the pistol's for one without its own).
  static const shots = {'rifle': 'assets/audio/gunshot_rifle.wav', 'shotgun': 'assets/audio/gunshot_shotgun.wav'};

  /// What the hands do to a gun, by the cue its clip gives
  /// (`WeaponCue3DEvent.cue`).
  static const cues = {
    'draw': 'assets/audio/draw.wav',
    'magOut': 'assets/audio/mag_out.wav',
    'magIn': 'assets/audio/mag_in.wav',
    'slideBack': 'assets/audio/slide_back.wav',
    'slideHome': 'assets/audio/slide_home.wav',
    'boltBack': 'assets/audio/bolt_back.wav',
    'boltHome': 'assets/audio/bolt_home.wav',
    'shellIn': 'assets/audio/shell_in.wav',
    'tap': 'assets/audio/tap.wav',
    'selector': 'assets/audio/selector.wav',
    'screw': 'assets/audio/screw.wav',
    'cloth': 'assets/audio/cloth.wav',
    'pin': 'assets/audio/pin.wav',
    'throw': throwing,
    'inject': 'assets/audio/inject.wav',
  };

  /// Every one-shot, loaded before the first is needed.
  static List<String> get all => [
    for (final s in surfaces) ...steps(s),
    jump, land, slide, mantle, respawn, impact, whoosh, punchHit, gunshot, quietShot, explosion, dryClick,
    bulletHit, doorOpen, doorClose, button, pickup, hurt,
    ...shots.values,
    ...cues.values,
  ];
}

/// The sounds the play makes, in 3-D where they happen: the player's steps
/// by what they land on, its jumps, landings, slides and climbs; blows,
/// shots and what they hit; what the hands do to a gun, as they do it;
/// explosions; doors, switches, pickups and
/// throws; being hurt and coming back; things knocking into each other.
///
/// The wind and the music are the level's own (`AudioSourceComponent` and
/// `AudioStreamComponent` in the scene), heard by the `AudioListenerComponent`
/// on the player, facing like the camera.
class GameAudioSystem extends System {
  /// Plays through [audio].
  GameAudioSystem(this.audio, {math.Random? random}) : _random = random ?? math.Random();

  /// Where the sounds go.
  final AudioEngine audio;

  final math.Random _random;
  final List<EventSubscription> _subscriptions = [];
  final Map<Entity, Vector3> _incoming = {};
  final Map<Entity, double> _lastKnock = {};
  double _clock = 0;
  int _lastStep = -1;

  @override
  int get priority => SystemPriorities.gameplay - 2;

  @override
  List<Type> get requiredComponents => const [RigidBody3DComponent];

  static const Audio3DSettings _near = Audio3DSettings(minDistance: 2, maxDistance: 35, farCutoff: 2500);

  @override
  void onAddedToWorld() {
    final events = world.events;
    _subscriptions.addAll([
      events.on<FirstPersonFootstep3DEvent>((e) => _at(e.player, _step(e.surface), volume: 0.35 + 0.5 * e.loudness, pitch: _vary(0.06))),
      events.on<FirstPersonJumped3DEvent>((e) => _at(e.player, GameSounds.jump, volume: 0.6)),
      events.on<FirstPersonLanded3DEvent>((e) {
        if (e.fallSpeed < 3) return;
        _at(e.player, GameSounds.land, volume: (e.fallSpeed / 12).clamp(0.3, 1.0));
        _at(e.player, _step(e.surface), volume: 0.8);
      }),
      events.on<FirstPersonSlid3DEvent>((e) => _at(e.player, GameSounds.slide, volume: 0.8)),
      events.on<FirstPersonMantled3DEvent>((e) => _at(e.player, GameSounds.mantle, volume: 0.8)),
      events.on<FirstPersonRespawned3DEvent>((_) => audio.playSfx(GameSounds.respawn, volume: 0.8)),
      events.on<Struck3DEvent>((e) {
        _at(e.player, GameSounds.whoosh, volume: 0.7, pitch: _vary(0.08));
        final hit = e.hit;
        if (hit != null) _point(hit.point, GameSounds.punchHit, pitch: _vary(0.06));
      }),
      events.on<WeaponFired3DEvent>((e) {
        final shot = e.suppressed ? GameSounds.quietShot : GameSounds.shots[e.weapon.id] ?? GameSounds.gunshot;
        audio.playSfx(shot, volume: 0.9, pitch: _vary(0.03));
        // Pellets land together: two are enough to hear.
        for (final hit in e.hits.take(2)) {
          _point(hit.point, GameSounds.bulletHit, volume: 0.8, pitch: _vary(0.08));
        }
      }),
      events.on<WeaponHandled3DEvent>((e) {
        if (e.what == 'dry' || e.what == 'jammed') audio.playSfx(GameSounds.dryClick, volume: 0.7);
      }),
      events.on<WeaponCue3DEvent>((e) {
        final sound = GameSounds.cues[e.cue];
        if (sound != null) audio.playSfx(sound, volume: 0.75, pitch: _vary(0.03));
      }),
      events.on<Exploded3DEvent>((e) => audio.playSfx(
        GameSounds.explosion,
        pitch: _vary(0.05),
        position3D: Audio3DPosition(e.position.x, e.position.y, e.position.z),
        settings3D: const Audio3DSettings(minDistance: 6, maxDistance: 120, farCutoff: 1200),
      )),
      events.on<DoorMoved3DEvent>((e) => _at(e.door, e.open ? GameSounds.doorOpen : GameSounds.doorClose)),
      events.on<Interacted3DEvent>((e) => _at(e.target, GameSounds.button)),
      events.on<ItemTaken3DEvent>((e) => audio.playSfx(GameSounds.pickup, volume: 0.8)),
      events.on<Grabbed3DEvent>((e) {
        if (e.thrown) _at(e.player, GameSounds.throwing, volume: 0.7);
      }),
      events.on<Damaged3DEvent>((e) {
        if (e.target.hasComponent<FirstPersonControllerComponent>()) {
          audio.playSfx(GameSounds.hurt, volume: (0.4 + e.amount / 60).clamp(0.4, 1.0));
        }
      }),
      events.on<CollisionEnter3DEvent>(_knock),
    ]);
    audio.preload(GameSounds.all);
  }

  @override
  void onRemovedFromWorld() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
  }

  @override
  void update(double deltaTime) {
    if (deltaTime <= 0) return;
    _clock += deltaTime;
    for (final e in entities) {
      final rigid = e.getComponent<RigidBody3DComponent>()!;
      if (rigid.bodyType != Body3DType.dynamic) continue;
      (_incoming[e] ??= Vector3.zero()).setFrom(rigid.linearVelocity);
    }
  }

  /// Two bodies met: a knock at the contact, as loud as they hit.
  void _knock(CollisionEnter3DEvent e) {
    final a = _incoming[e.entityA] ?? Vector3.zero();
    final b = _incoming[e.entityB] ?? Vector3.zero();
    final closing = (a - b).dot(e.normal).abs();
    if (closing < 1) return;
    for (final entity in [e.entityA, e.entityB]) {
      if (_clock - (_lastKnock[entity] ?? -1) < 0.12) return;
    }
    _lastKnock[e.entityA] = _lastKnock[e.entityB] = _clock;
    _point(e.point, GameSounds.impact, volume: ((closing - 1) / 6).clamp(0.15, 1.0), pitch: _vary(0.08));
  }

  void _at(Entity entity, String sound, {double volume = 1, double pitch = 1}) {
    final p = entity.getComponent<TransformComponent>()?.position;
    if (p == null) {
      audio.playSfx(sound, volume: volume, pitch: pitch);
    } else {
      _point(p, sound, volume: volume, pitch: pitch);
    }
  }

  void _point(Vector3 p, String sound, {double volume = 1, double pitch = 1}) => audio.playSfx(
    sound,
    volume: volume,
    pitch: pitch,
    position3D: Audio3DPosition(p.x, p.y, p.z),
    settings3D: _near,
  );

  /// A step on [surface], never the same one twice in a row.
  String _step(String surface) {
    final steps = GameSounds.steps(surface);
    var i = _random.nextInt(_lastStep < 0 ? steps.length : steps.length - 1);
    if (_lastStep >= 0 && i >= _lastStep) i++;
    _lastStep = i.clamp(0, steps.length - 1);
    return steps[_lastStep];
  }

  double _vary(double amount) => 1 + (_random.nextDouble() * 2 - 1) * amount;
}
