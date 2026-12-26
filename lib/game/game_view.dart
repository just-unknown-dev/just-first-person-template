import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_game_engine/just_game_engine.dart' show EventSubscription, GameWidget;
import 'package:just_game_engine/widgets.dart' show OnScreenControls;

import 'first_person_game.dart';

const _coral = Color(0xFFF5746F);
const _ink = Color(0xFF07070F);

/// Behind the HUD's small words, so they read over a pale sky or a gun.
const _shade = [Shadow(color: Color(0xB3000000), blurRadius: 5)];

/// The game on screen: the 3D view with the hands over it, and the HUD —
/// a crosshair that widens as aim strays, what the player could use, health
/// and stamina, the weapon, its rounds and what else is carried, a jam or a
/// rest for the bipod, a mark when a blow or a shot
/// lands, a red edge when hurt — and, while the mouse is let go (Escape),
/// a pause menu with the player's settings. A click on the game holds the
/// mouse for looking (`engine.input.lockPointerOnClick`, set in
/// [FirstPersonGame.start]).
class GameView extends StatefulWidget {
  /// Shows [game].
  const GameView({super.key, required this.game});

  /// The running game.
  final FirstPersonGame game;

  @override
  State<GameView> createState() => _GameViewState();
}

class _GameViewState extends State<GameView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<EventSubscription> _events = [];
  double _hitMark = 0, _killMark = 0;
  GameSettings _settings = const GameSettings();
  bool _everLocked = false;

  FirstPersonGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    // The HUD follows the play every frame.
    _ticker = createTicker((_) {
      if (mounted) setState(() {});
    })..start();
    final events = game.engine.world.events;
    _events.addAll([
      events.on<Damaged3DEvent>((e) {
        if (e.source != null && e.source == game.player) _hitMark = 1;
      }),
      events.on<Died3DEvent>((e) {
        if (e.source != null && e.source == game.player) _killMark = 1;
      }),
    ]);
    game.applySettings(_settings);
    game.engine.input.pointerLock.locked.addListener(_onLock);
  }

  void _onLock() {
    final locked = game.engine.input.pointerLock.isLocked;
    if (locked) _everLocked = true;
    // Let go of the mouse: the game waits in the pause menu.
    if (game.engine.input.pointerLock.isSupported && _everLocked) {
      if (locked && game.engine.isPaused) game.engine.resume();
      if (!locked && !game.engine.isPaused) game.engine.pause();
    }
  }

  @override
  void dispose() {
    game.engine.input.pointerLock.locked.removeListener(_onLock);
    for (final e in _events) {
      e.cancel();
    }
    _ticker.dispose();
    super.dispose();
  }

  void _change(GameSettings s) {
    setState(() => _settings = s);
    game.applySettings(s);
  }

  Future<void> _resume() async {
    game.engine.resume();
    await game.engine.input.pointerLock.lock();
  }

  @override
  Widget build(BuildContext context) {
    final engine = game.engine;
    final lock = engine.input.pointerLock;
    final player = game.player;
    final health = player?.getComponent<Health3DComponent>();
    final control = player?.getComponent<FirstPersonControllerComponent>();
    final combat = player?.getComponent<FirstPersonCombatComponent>();
    final reach = player?.getComponent<FirstPersonInteractorComponent>();
    _hitMark = math.max(0, _hitMark - 0.06);
    _killMark = math.max(0, _killMark - 0.03);
    final paused = lock.isSupported && _everLocked && !lock.isLocked;
    final padding = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        GameWidget(engine: engine),
        // Hurt: a red edge that fades.
        if ((health?.hurt ?? 0) > 0.01)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [Colors.transparent, const Color(0xFFB0201A).withValues(alpha: (health!.hurt * 0.7).clamp(0.0, 0.7))],
                  stops: const [0.55, 1.0],
                ),
              ),
            ),
          ),
        // The crosshair, the hit mark, what can be used.
        IgnorePointer(
          child: Center(
            child: _Crosshair(
              spread: _spreadOf(combat, control),
              hidden: (combat?.aim ?? 0) > 0.6 && combat!.weapon.canAim,
              dot: reach?.holding != null,
              hit: _hitMark,
              kill: _killMark,
            ),
          ),
        ),
        if (reach != null && reach.prompt.isNotEmpty)
          IgnorePointer(
            child: Align(
              alignment: const Alignment(0, 0.22),
              child: _Prompt(text: reach.prompt, keyName: 'F'),
            ),
          ),
        // What the gun wants: a jam cleared, its bipod down.
        if (combat != null && (reach?.prompt.isEmpty ?? true))
          if (_gunPrompt(combat) case (final key, final text))
            IgnorePointer(
              child: Align(
                alignment: const Alignment(0, 0.22),
                child: _Prompt(text: text, keyName: key),
              ),
            ),
        // Health and stamina, bottom left.
        if (health != null)
          Positioned(
            left: 20 + padding.left,
            bottom: 20 + padding.bottom,
            child: IgnorePointer(child: _Vitals(health: health, control: control)),
          ),
        // The weapon and its rounds, bottom right.
        if (combat != null)
          Positioned(
            right: 20 + padding.right,
            bottom: 20 + padding.bottom,
            child: IgnorePointer(child: _Arsenal(combat: combat)),
          ),
        if (health != null && health.isDead)
          IgnorePointer(
            child: ColoredBox(
              color: _ink.withValues(alpha: 0.55),
              child: Center(
                child: Text(
                  'DOWN — back in ${(health.respawnTime - health.deadFor).clamp(0, 9).toStringAsFixed(1)} s',
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 2),
                ),
              ),
            ),
          ),
        // Touch screens: the sticks and buttons the controls' asset places.
        OnScreenControls(input: engine.input),
        if (lock.isSupported && !lock.isLocked && !paused)
          Positioned(
            left: 0,
            right: 0,
            top: 24 + padding.top,
            child: const IgnorePointer(
              child: Center(child: _Hint(text: 'Click to play: the mouse looks around. Esc pauses.')),
            ),
          ),
        if (paused)
          _PauseMenu(settings: _settings, onChanged: _change, onResume: () => unawaited(_resume())),
      ],
    );
  }

  /// What to press about the gun in hand, and what that does; null for
  /// nothing.
  static (String, String)? _gunPrompt(FirstPersonCombatComponent combat) {
    if (combat.state != FirstPersonCombatState.ready) return null;
    if (combat.isJammed) return ('R', 'Jammed: clear it');
    if (combat.canSteady && !combat.steadied && combat.weapon.bipodDown != null) return ('Z', 'Rest the bipod');
    return null;
  }

  /// How far the crosshair's arms stand out, in pixels: the weapon's
  /// stray, more on the move or in the air, less aimed.
  static double _spreadOf(FirstPersonCombatComponent? combat, FirstPersonControllerComponent? control) {
    if (combat == null) return 6;
    final w = combat.weapon;
    var s = w.kind == FirstPersonWeaponKind.melee ? 0.015 : w.spread + (w.aimSpread - w.spread) * combat.aim;
    if (control != null) {
      s *= 1 + math.min(control.planarSpeed / 6, 1) * 0.8 + (control.isGrounded ? 0 : 1.2);
    }
    return 4 + s * 500;
  }
}

class _Crosshair extends StatelessWidget {
  const _Crosshair({required this.spread, required this.hidden, required this.dot, required this.hit, required this.kill});

  final double spread;
  final bool hidden, dot;
  final double hit, kill;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 120,
    height: 120,
    child: CustomPaint(painter: _CrosshairPainter(spread, hidden, dot, hit, kill)),
  );
}

class _CrosshairPainter extends CustomPainter {
  _CrosshairPainter(this.spread, this.hidden, this.dot, this.hit, this.kill);

  final double spread;
  final bool hidden, dot;
  final double hit, kill;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final shadow = Paint()
      ..color = Colors.black54
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    if (!hidden) {
      if (dot) {
        canvas
          ..drawCircle(c, 3.5, shadow)
          ..drawCircle(c, 2.5, line);
      } else {
        const length = 8.0;
        for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
          final a = c + d * spread, b = c + d * (spread + length);
          canvas
            ..drawLine(a, b, shadow)
            ..drawLine(a, b, line);
        }
        canvas.drawCircle(c, 1.2, line);
      }
    }
    // A blow or a shot landed: an X, coral when it finished something.
    final mark = math.max(hit, kill);
    if (mark > 0) {
      final p = Paint()
        ..color = (kill > 0 ? _coral : Colors.white).withValues(alpha: mark)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (final d in const [Offset(1, 1), Offset(-1, 1), Offset(1, -1), Offset(-1, -1)]) {
        canvas.drawLine(c + d * 7, c + d * 14, p);
      }
    }
  }

  @override
  bool shouldRepaint(_CrosshairPainter old) =>
      old.spread != spread || old.hidden != hidden || old.dot != dot || old.hit != hit || old.kill != kill;
}

class _Prompt extends StatelessWidget {
  const _Prompt({required this.text, required this.keyName});

  final String text, keyName;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: _ink.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(6)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: _coral, borderRadius: BorderRadius.circular(4)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              child: Text(keyName, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 10),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
        ],
      ),
    ),
  );
}

class _Vitals extends StatelessWidget {
  const _Vitals({required this.health, required this.control});

  final Health3DComponent health;
  final FirstPersonControllerComponent? control;

  @override
  Widget build(BuildContext context) {
    final stamina = control?.stamina ?? 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(Icons.favorite, size: 16, color: _coral),
            const SizedBox(width: 8),
            Text(
              '${health.current.ceil()}',
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _Bar(value: health.fraction, color: _coral, width: 200),
        const SizedBox(height: 6),
        AnimatedOpacity(
          opacity: stamina < 0.995 ? 1 : 0,
          duration: const Duration(milliseconds: 300),
          child: _Bar(value: stamina, color: (control?.exhausted ?? false) ? Colors.white38 : Colors.white, width: 200, height: 4),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color, required this.width, this.height = 7});

  final double value, width, height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(height)),
    alignment: Alignment.centerLeft,
    child: FractionallySizedBox(
      widthFactor: value.clamp(0.0, 1.0),
      child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height))),
    ),
  );
}

class _Arsenal extends StatelessWidget {
  const _Arsenal({required this.combat});

  final FirstPersonCombatComponent combat;

  @override
  Widget build(BuildContext context) {
    final w = combat.weapon;
    // Just looked in the magazine: the count stands out for a moment.
    final checked = combat.sinceCheck < 2.5;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (w.magazine > 0)
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              if (combat.steadied) const _Tag('BIPOD'),
              if (combat.isSuppressed) const _Tag('QUIET'),
              if (w.modes.length > 1) _Tag(combat.mode == FirstPersonFireMode.automatic ? 'AUTO' : 'SINGLE'),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 160),
                style: TextStyle(
                  color: combat.isJammed || combat.rounds == 0 ? _coral : Colors.white,
                  fontSize: checked ? 48 : 34,
                  fontWeight: FontWeight.w800,
                  shadows: _shade,
                ),
                child: Text(combat.isJammed ? 'JAM' : '${combat.rounds}'),
              ),
              Text(' / ${combat.reserve}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, shadows: _shade)),
            ],
          ),
        if (combat.grenades > 0 || combat.syringes > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (combat.grenades > 0) _Supply(keyName: 'G', name: 'GRENADE', count: combat.grenades),
                if (combat.grenades > 0 && combat.syringes > 0) const SizedBox(width: 14),
                if (combat.syringes > 0) _Supply(keyName: 'H', name: 'SYRINGE', count: combat.syringes),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < combat.items.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              _Slot(
                number: i + 1,
                name: FirstPersonWeapons.of(combat.items[i]).name,
                active: i == combat.current,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A word on how the gun is set: AUTO, QUIET.
class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 10),
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, shadows: _shade),
    ),
  );
}

/// How many of something carried, and the key that uses one.
class _Supply extends StatelessWidget {
  const _Supply({required this.keyName, required this.name, required this.count});

  final String keyName, name;
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(color: _ink.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(3)),
        child: Text(keyName, style: const TextStyle(color: _coral, fontSize: 11, fontWeight: FontWeight.w800)),
      ),
      const SizedBox(width: 5),
      Text(
        '$name × $count',
        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, shadows: _shade),
      ),
    ],
  );
}

class _Slot extends StatelessWidget {
  const _Slot({required this.number, required this.name, required this.active});

  final int number;
  final String name;
  final bool active;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: active ? _coral : _ink.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Text(
        '$number  ${name.toUpperCase()}',
        style: TextStyle(color: active ? _ink : Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1),
      ),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: _ink.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(18)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
    ),
  );
}

/// Paused (the mouse let go): the controls, and the player's settings.
class _PauseMenu extends StatelessWidget {
  const _PauseMenu({required this.settings, required this.onChanged, required this.onResume});

  final GameSettings settings;
  final ValueChanged<GameSettings> onChanged;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(color: Colors.white, fontWeight: FontWeight.w600);
    Widget slider(String name, double value, double min, double max, String shown, ValueChanged<double> changed) => Row(
      children: [
        SizedBox(width: 150, child: Text(name, style: label)),
        Expanded(
          child: Slider(value: value.clamp(min, max), min: min, max: max, activeColor: _coral, onChanged: changed),
        ),
        SizedBox(width: 56, child: Text(shown, textAlign: TextAlign.right, style: const TextStyle(color: Colors.white70))),
      ],
    );
    Widget toggle(String name, bool value, ValueChanged<bool> changed) => Row(
      children: [
        Expanded(child: Text(name, style: label)),
        Switch(value: value, activeThumbColor: _coral, onChanged: changed),
      ],
    );
    return ColoredBox(
      color: _ink.withValues(alpha: 0.78),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'PAUSED',
                  style: TextStyle(color: _coral, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 4),
                ),
                const SizedBox(height: 16),
                slider('Sensitivity', settings.sensitivity, 0.2, 3, settings.sensitivity.toStringAsFixed(2),
                    (v) => onChanged(settings.copyWith(sensitivity: v))),
                slider('Field of view', settings.fieldOfView, 0.9, 1.75, '${(settings.fieldOfView * 180 / math.pi).round()}°',
                    (v) => onChanged(settings.copyWith(fieldOfView: v))),
                toggle('Invert look', settings.invertY, (v) => onChanged(settings.copyWith(invertY: v))),
                toggle('Head bob', settings.headBob, (v) => onChanged(settings.copyWith(headBob: v))),
                toggle('Toggle crouch', settings.crouchToggle, (v) => onChanged(settings.copyWith(crouchToggle: v))),
                toggle('Toggle aim', settings.aimToggle, (v) => onChanged(settings.copyWith(aimToggle: v))),
                const SizedBox(height: 16),
                const Text(
                  'WASD move · Space jump (against a ledge: climb) · Shift sprint · C crouch (at a run: slide) · '
                  'Q/E lean · F use, pick up, put down · Left click punch, fire, throw · Right click aim · '
                  'R reload, clear a jam · 1 to 4 or Tab switch · V strike · G grenade · H syringe · B automatic or single · '
                  'X suppressor · Z bipod (at a bench or a wall) · T count the rounds · I look the gun over · Esc pause',
                  style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _coral, foregroundColor: _ink, padding: const EdgeInsets.all(16)),
                  onPressed: onResume,
                  child: const Text('RESUME', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the game where 3D can't be drawn: a phone with neither
/// Vulkan nor OpenGL ES 3, a browser without WebGL 2, Impeller off.
class FallbackScreen extends StatelessWidget {
  /// The screen, saying [reason].
  const FallbackScreen({super.key, required this.reason});

  /// Why there is no 3D.
  final String reason;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF15181D),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.view_in_ar_outlined, size: 48, color: Colors.white54),
            const SizedBox(height: 16),
            const Text(
              "This game needs 3D graphics this device can't show here.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(reason, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 13)),
          ],
        ),
      ),
    ),
  );
}
