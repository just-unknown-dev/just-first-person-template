// A first-person 3D game on just_game_engine: run, slide, climb, carry,
// punch and shoot through a training course — the shipped entry point.
//
// Deliberately does NOT import just_game_engine_editor. The editor is a
// developer tool; keeping it out of this file's import graph is what
// guarantees none of it can reach a release build
// (test/release_imports_test.dart checks). To author levels instead, run
// the other entry point:
//
//     flutter run -t lib/main_editor.dart -d windows
//
// 3D draws with Flutter GPU, switched on in each platform's runner
// (windows/runner/main.cpp, linux/runner/my_application.cc, the Android
// manifest, the iOS and macOS Info.plists). The web draws with
// WebGL 2. Where neither can — a phone with neither Vulkan nor OpenGL ES 3,
// a browser without WebGL 2 — the game shows why instead.
import 'dart:async';

import 'package:flutter/material.dart';

import 'game/game_view.dart';
import 'game/first_person_game.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FirstPersonApp());
}

/// The app around the game.
class FirstPersonApp extends StatefulWidget {
  /// The app showing [game] — or, when it is null, starting the game
  /// itself ([FirstPersonGame.start]) and showing it once it runs.
  const FirstPersonApp({super.key, this.game});

  /// A game already running, shown as it is: the caller started it and
  /// disposes it (tests, the editor). Null to start one here.
  final FirstPersonGame? game;

  @override
  State<FirstPersonApp> createState() => _FirstPersonAppState();
}

class _FirstPersonAppState extends State<FirstPersonApp> {
  /// The game this app started, which it disposes; null when it was given
  /// one, or before it is running.
  FirstPersonGame? _started;
  bool _disposed = false;

  FirstPersonGame? get _game => widget.game ?? _started;

  @override
  void initState() {
    super.initState();
    if (widget.game == null) unawaited(_start());
  }

  Future<void> _start() async {
    final game = await FirstPersonGame.start();
    if (_disposed) {
      await game.dispose();
      return;
    }
    setState(() => _started = game);
  }

  @override
  void dispose() {
    _disposed = true;
    final started = _started;
    if (started != null) unawaited(started.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final reason = game?.unsupportedReason;
    return MaterialApp(
      title: 'First Person',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFFF5746F), brightness: Brightness.dark),
      home: Scaffold(
        body: game == null
            ? const _Loading()
            : reason == null
            ? GameView(game: game)
            : FallbackScreen(reason: reason),
      ),
    );
  }
}

/// Shown while the game starts: the engine, the controls and the level.
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Color(0xFF15181D),
    child: Center(child: CircularProgressIndicator()),
  );
}
