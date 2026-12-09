import 'dart:math' as math;

import 'package:flutter/material.dart' show Color, Icons;
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

/// A switch that unlocks and opens a door: on an entity with an
/// `Interactable3DComponent`, naming the door's entity ([door]).
class OpensDoor3DComponent extends Component {
  /// Opens [door].
  OpensDoor3DComponent({this.door = ''});

  /// The name of the door's entity.
  String door;
}

/// A shooting target that falls back when its health runs out and stands
/// up again, healed, [downFor] seconds later. On an entity with a
/// `Health3DComponent`, turning about its own origin (its foot).
class PopUpTarget3DComponent extends Component {
  /// A target that stays down [downFor] seconds.
  PopUpTarget3DComponent({this.downFor = 2.5});

  /// Seconds it stays down.
  double downFor;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// How far it has fallen back, 0 (up) to 1 (down).
  double fallen = 0;

  /// Seconds it has been down.
  double down = 0;

  /// Its pitch standing.
  double? upright;
}

/// The game's own components and systems: switches that open doors,
/// targets that fall and stand again, the marks shots leave and the
/// pistol's flash.
abstract final class GameWorld {
  /// Teaches the engine the game's components, so a level saves, loads
  /// and shows them in the editor.
  static const ContextExtension extension = _GameWorldExtension();

  /// The definitions.
  static List<ComponentDefinition> get definitions => [
    ComponentDefinition<OpensDoor3DComponent>(
      type: 'OpensDoor3DComponent',
      id: 'opens_door_3d_5b1e09c4',
      create: OpensDoor3DComponent.new,
      hints: const ComponentHints(
        dimensions: Dimensions.threeD,
        name: 'Opens Door',
        group: 'Game',
        description: 'A switch (with Interactable) that unlocks and opens the door it names.',
        icon: Icons.key,
        accentColor: Color(0xFFF5746F),
        fields: {'door': FieldHint(label: 'Door')},
      ),
      fields: [
        FieldDefinition(
          name: 'door',
          kind: FieldTypes.text,
          read: (c) => (c as OpensDoor3DComponent).door,
          write: (c, v) => (c as OpensDoor3DComponent).door = v as String? ?? '',
        ),
      ],
    ),
    ComponentDefinition<PopUpTarget3DComponent>(
      type: 'PopUpTarget3DComponent',
      id: 'pop_up_target_3d_e2a47d10',
      create: PopUpTarget3DComponent.new,
      hints: const ComponentHints(
        dimensions: Dimensions.threeD,
        name: 'Pop-up Target',
        group: 'Game',
        description: 'A target (with Health) that falls back when shot down and stands again.',
        icon: Icons.track_changes,
        accentColor: Color(0xFFF5746F),
        fields: {'downFor': FieldHint(label: 'Down for', scrub: ScrubHint(step: 0.1, fractionDigits: 1, suffix: 's'))},
      ),
      fields: [
        FieldDefinition(
          name: 'downFor',
          kind: FieldTypes.decimal,
          read: (c) => (c as PopUpTarget3DComponent).downFor,
          write: (c, v) => (c as PopUpTarget3DComponent).downFor = (v as num).toDouble(),
          min: 0,
        ),
      ],
    ),
  ];

  /// The game's systems, looking through [camera].
  static List<System> systems(OutputCamera camera) => [GameWorldSystem(), GameEffectsSystem(camera: camera)];
}

final class _GameWorldExtension implements RefreshableExtension {
  const _GameWorldExtension();

  @override
  String get id => 'first_person_game_world';

  @override
  void install(EngineContext context) => context.definitions.registerAll(GameWorld.definitions, ifAbsent: true);

  @override
  void refresh(EngineContext context) => context.definitions.refresh(GameWorld.definitions);
}

/// Switches open their doors; targets fall back when shot down and stand
/// again.
class GameWorldSystem extends System {
  EventSubscription? _uses;

  @override
  int get priority => SystemPriorities.gameplay - 1;

  @override
  List<Type> get requiredComponents => const [PopUpTarget3DComponent, TransformComponent];

  @override
  void onAddedToWorld() {
    super.onAddedToWorld();
    _uses ??= world.events.on<Interacted3DEvent>((e) {
      final name = e.target.getComponent<OpensDoor3DComponent>()?.door ?? '';
      final door = name.isEmpty ? null : world.findEntityByName(name);
      final d = door?.getComponent<Door3DComponent>();
      if (door == null || d == null) return;
      d
        ..locked = false
        ..open = true
        ..side = 1;
      world.events.fire(DoorMoved3DEvent(e.player, door, open: true));
    });
  }

  @override
  void onRemovedFromWorld() {
    _uses?.cancel();
    _uses = null;
    super.onRemovedFromWorld();
  }

  @override
  void update(double deltaTime) {
    if (deltaTime <= 0) return;
    for (final e in entities) {
      final target = e.getComponent<PopUpTarget3DComponent>()!;
      final t = e.getComponent<TransformComponent>()!;
      final health = e.getComponent<Health3DComponent>();
      target.upright ??= t.eulerX;
      final dead = health?.isDead ?? false;
      if (dead) {
        target.down += deltaTime;
        if (target.down >= target.downFor) {
          health!.current = health.max;
          target.down = 0;
        }
      }
      final want = dead ? 1.0 : 0.0;
      final step = deltaTime * (dead ? 6 : 2.5);
      final next = target.fallen + (want - target.fallen).clamp(-step, step);
      if (next != target.fallen) {
        target.fallen = next;
        // Falls back about its foot: away from the shooter, face up.
        t.eulerX = target.upright! - next * math.pi * 0.48;
      }
    }
  }
}

/// The marks shots leave, and the pistol's flash: a point light at the
/// muzzle for a moment after each shot (the "Muzzle Flash" entity).
class GameEffectsSystem extends System implements PerFrame {
  /// Effects for shots fired along [camera].
  GameEffectsSystem({required this.camera});

  /// The view.
  final OutputCamera camera;

  /// The most marks kept; the oldest goes first.
  static const int maxMarks = 48;

  final List<Entity> _marks = [];
  final List<double> _ages = [];
  EventSubscription? _shots;
  double _flash = 0;

  @override
  int get priority => SystemPriorities.camera - 2;

  @override
  List<Type> get requiredComponents => const [];

  @override
  void onAddedToWorld() {
    super.onAddedToWorld();
    _shots ??= world.events.on<WeaponFired3DEvent>((e) {
      _flash = 0.06;
      final hit = e.hit;
      if (hit == null) return;
      // Something dynamic moves away from its mark: mark only what stays.
      final rigid = hit.entity?.getComponent<RigidBody3DComponent>();
      if (rigid != null && rigid.bodyType == Body3DType.dynamic) return;
      final at = Vector3.copy(hit.point)..addScaled(hit.normal, 0.004);
      _marks.add(
        world.createEntityWithComponents([
          TransformComponent(position: at),
          Sphere3DComponent(radius: 0.025, color: const Color(0xFF15161A), roughness: 1, castShadows: false),
        ], name: 'Shot Mark'),
      );
      _ages.add(0);
      if (_marks.length > maxMarks) {
        world.destroyEntity(_marks.removeAt(0));
        _ages.removeAt(0);
      }
    });
  }

  @override
  void onRemovedFromWorld() {
    _shots?.cancel();
    _shots = null;
    super.onRemovedFromWorld();
  }

  @override
  void update(double deltaTime) {
    for (var i = _marks.length - 1; i >= 0; i--) {
      _ages[i] += deltaTime;
      if (_ages[i] > 20 || !_marks[i].isAlive) {
        if (_marks[i].isAlive) world.destroyEntity(_marks[i]);
        _marks.removeAt(i);
        _ages.removeAt(i);
      }
    }
  }

  final Vector3 _eye = Vector3.zero(), _fwd = Vector3.zero(), _right = Vector3.zero();

  @override
  void frame(double deltaTime, double alpha) {
    final flash = world.findEntityByName('Muzzle Flash');
    final light = flash?.getComponent<Light3DComponent>();
    final t = flash?.getComponent<TransformComponent>();
    if (light == null || t == null) return;
    _flash = math.max(0, _flash - deltaTime);
    FirstPersonView.eyeInto(camera, _eye);
    FirstPersonView.forwardInto(camera, _fwd);
    FirstPersonView.rightInto(camera, _right);
    t.position
      ..setFrom(_eye)
      ..addScaled(_fwd, 0.7)
      ..addScaled(_right, 0.12)
      ..y += 0.08;
    t.settlePrevious();
    light.intensity = _flash > 0 ? 14 : 0;
  }
}
