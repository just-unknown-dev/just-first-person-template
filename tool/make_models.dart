// Writes the game's models into assets/models/: simple shapes made in code,
// so the template carries no binary file nobody can make again (see
// LICENSES.md). All but the character's: player.glb (the engine's default
// character, the body and the sparring dummies), fp_arms.glb (its arms and
// hands, first-person clips and the guns on bones of their own) and what
// they hold (pistol.glb, rifle.glb, shotgun.glb, grenade.glb, syringe.glb)
// are built in Blender from Assets/jge_default (_tools/build_player.ps1,
// then _tools/fp_arms.py) and copied in; this leaves them alone.
//
//   dart run tool/make_models.dart
//
// glTF axes: +Y up, metres. The ground's top is at y = 0; the door, the
// ladder and the target stand on their origin; every other model is centred
// on its origin, so a collider of the same size needs no offset.
import 'dart:io';
import 'dart:math' as math;

// Pure Dart, so this script runs without Flutter.
import 'package:just_graphics_engine/fixtures.dart';

void main() {
  Directory('assets/models').createSync(recursive: true);
  final concrete = _matte(0.4, 0.41, 0.43);
  // From 40 m behind the start to past the range's backstop.
  _write('ground', [(_box(80, 1, 110, at: (0, -0.5, 15)), concrete)]);
  _write('block', [(_box(1, 1, 1), _matte(0.6, 0.59, 0.57))]);
  _write('block_dark', [(_box(1, 1, 1), _matte(0.2, 0.21, 0.24))]);
  _write('block_coral', [(_box(1, 1, 1), _matte(0.91, 0.36, 0.33))]);
  _write('grass', [(_box(1, 1, 1), _matte(0.3, 0.48, 0.24))]);
  _write('metal', [(_box(1, 1, 1), _shiny(0.48, 0.5, 0.54))]);
  _write('wood', [(_box(1, 1, 1), _matte(0.55, 0.36, 0.2))]);
  // A crate: a box with darker edges.
  final plank = _matte(0.66, 0.44, 0.22), edge = _matte(0.4, 0.25, 0.12);
  _write('crate', [
    (_box(0.56, 0.56, 0.56), plank),
    for (final (x, z) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)])
      (_box(0.07, 0.6, 0.07, at: (x * 0.27, 0, z * 0.27)), edge),
    for (final y in const [-1, 1]) ...[
      (_box(0.6, 0.07, 0.07, at: (0, y * 0.27, 0.27)), edge),
      (_box(0.6, 0.07, 0.07, at: (0, y * 0.27, -0.27)), edge),
      (_box(0.07, 0.07, 0.6, at: (0.27, y * 0.27, 0)), edge),
      (_box(0.07, 0.07, 0.6, at: (-0.27, y * 0.27, 0)), edge),
    ],
  ]);
  _write('ball', [(_sphere(0.3, 24, 12), _shiny(0.91, 0.45, 0.42))]);
  // A door 1 m wide and 2.1 m tall, its hinge at the origin, along +X.
  _write('door', [
    (_box(0.98, 2.08, 0.06, at: (0.5, 1.04, 0)), _matte(0.86, 0.84, 0.8)),
    (_box(0.12, 0.03, 0.05, at: (0.86, 1.0, 0.05)), _shiny(0.2, 0.2, 0.22)),
    (_box(0.12, 0.03, 0.05, at: (0.86, 1.0, -0.05)), _shiny(0.2, 0.2, 0.22)),
    (_box(0.3, 0.06, 0.065, at: (0.5, 1.6, 0)), _matte(0.91, 0.36, 0.33)),
  ]);
  _write('door_frame', [
    (_box(0.12, 2.2, 0.2, at: (-0.06, 1.1, 0)), _matte(0.2, 0.21, 0.24)),
    (_box(0.12, 2.2, 0.2, at: (1.06, 1.1, 0)), _matte(0.2, 0.21, 0.24)),
    (_box(1.24, 0.12, 0.2, at: (0.5, 2.16, 0)), _matte(0.2, 0.21, 0.24)),
  ]);
  // Ladders 3 m and 8 m tall standing on their origin, rungs every 0.3 m.
  _ladder('ladder', 3);
  _ladder('ladder_8', 8);
  // A switch on a plate.
  _write('button', [
    (_box(0.3, 0.3, 0.05), _matte(0.2, 0.21, 0.24)),
    (_cylinder(0.08, 0.06, 20, at: (0, 0, 0.04), alongZ: true), _glow(0.95, 0.35, 0.3)),
  ]);
  // A round target on a post, its face toward −Z, standing on its origin.
  _write('target', [
    (_cylinder(0.04, 1.2, 10, at: (0, 0.6, 0.05)), _matte(0.2, 0.21, 0.24)),
    for (final (r, c, z) in const [
      (0.45, (0.95, 0.95, 0.95), 0.0),
      (0.33, (0.91, 0.36, 0.33), -0.01),
      (0.21, (0.95, 0.95, 0.95), -0.02),
      (0.1, (0.91, 0.36, 0.33), -0.03),
    ])
      (_cylinder(r, 0.04, 32, at: (0, 1.45, z), alongZ: true), _matte(c.$1, c.$2, c.$3)),
  ]);
  _write('ammo', [
    (_box(0.3, 0.18, 0.2), _matte(0.3, 0.34, 0.24)),
    (_box(0.31, 0.04, 0.21, at: (0, 0.06, 0)), _matte(0.91, 0.36, 0.33)),
  ]);
  _write('table', [
    (_box(1.4, 0.06, 0.7, at: (0, 0.87, 0)), _matte(0.55, 0.36, 0.2)),
    for (final (x, z) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)])
      (_box(0.06, 0.84, 0.06, at: (x * 0.64, 0.42, z * 0.29)), _matte(0.2, 0.21, 0.24)),
  ]);
  // A barrel that blows up: 0.9 m tall, about its origin.
  _write('barrel', [
    (_cylinder(0.29, 0.88, 28), _matte(0.8, 0.22, 0.17)),
    for (final y in const [-0.43, -0.15, 0.15, 0.43]) (_cylinder(0.3, 0.035, 28, at: (0, y, 0)), _shiny(0.2, 0.21, 0.24)),
    (_cylinder(0.294, 0.16, 28), _matte(0.95, 0.78, 0.2)),
  ]);
  for (final name in const ['player', 'fp_arms', 'pistol', 'rifle', 'shotgun', 'grenade', 'syringe']) {
    if (!File('assets/models/$name.glb').existsSync()) {
      stderr.writeln('assets/models/$name.glb is missing: copy it from Assets/jge_default (see the top of this file).');
    }
  }
}

void _ladder(String name, double height) {
  final steel = _shiny(0.62, 0.64, 0.68);
  _write(name, [
    (_box(0.06, height + 0.1, 0.06, at: (-0.25, (height + 0.1) / 2, 0)), steel),
    (_box(0.06, height + 0.1, 0.06, at: (0.25, (height + 0.1) / 2, 0)), steel),
    for (var y = 0.25; y < height; y += 0.3)
      (_cylinder(0.022, 0.5, 10, at: (0, y, 0), alongX: true), _shiny(0.91, 0.36, 0.33)),
  ]);
}

Map<String, dynamic> _matte(double r, double g, double b) => {
  'baseColorFactor': [r, g, b, 1.0],
  'metallicFactor': 0.0,
  'roughnessFactor': 0.85,
};

Map<String, dynamic> _shiny(double r, double g, double b) => {
  'baseColorFactor': [r, g, b, 1.0],
  'metallicFactor': 0.7,
  'roughnessFactor': 0.35,
};

Map<String, dynamic> _glow(double r, double g, double b) => {
  'baseColorFactor': [r, g, b, 1.0],
  'metallicFactor': 0.0,
  'roughnessFactor': 0.4,
  'emissive': [r * 0.8, g * 0.8, b * 0.8],
};

typedef _Mesh = ({List<double> positions, List<double> normals, List<int> indices});

void _write(String name, List<(_Mesh, Map<String, dynamic>)> parts) {
  final w = GlbWriter();
  final primitives = <Map<String, dynamic>>[];
  var triangles = 0;
  for (var i = 0; i < parts.length; i++) {
    final (mesh, pbr) = parts[i];
    final emissive = pbr['emissive'];
    final material = Map.of(pbr)..remove('emissive');
    primitives.add({
      'attributes': {
        'POSITION': w.addFloats(mesh.positions, 'VEC3', withBounds: true),
        'NORMAL': w.addFloats(mesh.normals, 'VEC3'),
      },
      'indices': w.addInts(mesh.indices, 'SCALAR', 5123, indices: true),
      'material': w.addMaterial({
        'name': '${name}_$i',
        'pbrMetallicRoughness': material,
        'emissiveFactor': ?emissive,
      }),
    });
    triangles += mesh.indices.length ~/ 3;
  }
  final m = w.addMesh(primitives, name: name);
  w.setScene([w.addNode({'name': name, 'mesh': m})]);
  final file = File('assets/models/$name.glb')..writeAsBytesSync(w.toGlb());
  stdout.writeln('${file.path}: $triangles triangles');
}

/// A box [x] by [y] by [z] about [at].
_Mesh _box(double x, double y, double z, {(double, double, double) at = (0, 0, 0)}) {
  final positions = <double>[], normals = <double>[], indices = <int>[];
  const faces = [
    ([1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]),
    ([-1.0, 0.0, 0.0], [0.0, 0.0, 1.0], [0.0, 1.0, 0.0]),
    ([0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [1.0, 0.0, 0.0]),
    ([0.0, -1.0, 0.0], [1.0, 0.0, 0.0], [0.0, 0.0, 1.0]),
    ([0.0, 0.0, 1.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]),
    ([0.0, 0.0, -1.0], [0.0, 1.0, 0.0], [1.0, 0.0, 0.0]),
  ];
  final half = [x / 2, y / 2, z / 2];
  final o = [at.$1, at.$2, at.$3];
  for (final (n, u, v) in faces) {
    final base = positions.length ~/ 3;
    for (final (su, sv) in [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)]) {
      for (var c = 0; c < 3; c++) {
        positions.add((n[c] + su * u[c] + sv * v[c]) * half[c] + o[c]);
        normals.add(n[c]);
      }
    }
    indices.addAll([base, base + 1, base + 2, base, base + 2, base + 3]);
  }
  return (positions: positions, normals: normals, indices: indices);
}

/// A sphere of [radius] about the origin.
_Mesh _sphere(double radius, int segments, int rings) {
  final positions = <double>[], normals = <double>[], indices = <int>[];
  for (var r = 0; r <= rings; r++) {
    final theta = math.pi * r / rings;
    for (var s = 0; s <= segments; s++) {
      final phi = 2 * math.pi * s / segments;
      final n = [math.sin(theta) * math.sin(phi), math.cos(theta), math.sin(theta) * math.cos(phi)];
      positions.addAll([n[0] * radius, n[1] * radius, n[2] * radius]);
      normals.addAll(n);
    }
  }
  final row = segments + 1;
  for (var r = 0; r < rings; r++) {
    for (var s = 0; s < segments; s++) {
      final a = r * row + s, b = a + row;
      indices.addAll([a, b, a + 1, a + 1, b, b + 1]);
    }
  }
  return (positions: positions, normals: normals, indices: indices);
}

/// A capped cylinder of [radius] and [height] about [at], along Y — or X,
/// or Z.
_Mesh _cylinder(
  double radius,
  double height,
  int segments, {
  (double, double, double) at = (0, 0, 0),
  bool alongX = false,
  bool alongZ = false,
}) {
  final positions = <double>[], normals = <double>[], indices = <int>[];
  void put(double x, double y, double z, double nx, double ny, double nz) {
    // Along Y as made; turned to lie along X or Z.
    final (px, py, pz, qx, qy, qz) = alongX
        ? (y, -x, z, ny, -nx, nz)
        : alongZ
        ? (x, z, y, nx, nz, ny)
        : (x, y, z, nx, ny, nz);
    positions.addAll([px + at.$1, py + at.$2, pz + at.$3]);
    normals.addAll([qx, qy, qz]);
  }

  final lo = -height / 2, hi = height / 2;
  for (var s = 0; s <= segments; s++) {
    final phi = 2 * math.pi * s / segments;
    final nx = math.sin(phi), nz = math.cos(phi);
    put(nx * radius, lo, nz * radius, nx, 0, nz);
    put(nx * radius, hi, nz * radius, nx, 0, nz);
  }
  for (var s = 0; s < segments; s++) {
    final a = s * 2;
    indices.addAll([a, a + 2, a + 1, a + 1, a + 2, a + 3]);
  }
  for (final (y, ny) in [(hi, 1.0), (lo, -1.0)]) {
    final centre = positions.length ~/ 3;
    put(0, y, 0, 0, ny, 0);
    for (var s = 0; s <= segments; s++) {
      final phi = 2 * math.pi * s / segments;
      put(math.sin(phi) * radius, y, math.cos(phi) * radius, 0, ny, 0);
    }
    for (var s = 0; s < segments; s++) {
      final a = centre + 1 + s;
      indices.addAll(ny > 0 ? [centre, a, a + 1] : [centre, a + 1, a]);
    }
  }
  // Turning Y to Z (a swap of two axes) mirrors: wind the other way.
  if (alongZ) {
    for (var i = 0; i < indices.length; i += 3) {
      final t = indices[i + 1];
      indices[i + 1] = indices[i + 2];
      indices[i + 2] = t;
    }
  }
  return (positions: positions, normals: normals, indices: indices);
}
