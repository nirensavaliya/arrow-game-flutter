import 'dart:math' as math;

import 'level_design.dart' show ShapeFn;
import 'shape_generator.dart';

// =============================================================================
// SHAPE LIBRARY
//
// Hand-built silhouettes that players recognise at a glance (heart, cat,
// house, rocket ...). Coordinates: x right, y DOWN, shapes live roughly in
// -1.1 .. 1.1 on both axes. LevelDesign.shape() measures the real silhouette
// and sizes the board, so no scaling is needed here.
//
// Order = difficulty. Simple, chunky shapes come first (they survive a tiny
// board). Small details (eyes, windows, holes) are only drawn when the board
// is big enough ("detail" flag), so they never turn into noise.
//
// Levels 1..36 use this curated list. From level 37 on, ShapeGenerator takes
// over: family kinds first, then more and more trait-based composers
// (creatures, towers, mandalas). The generator also uses this library as its
// safety net and as its "already shown" list, so keep names unique.
//
// IMPORTANT: do not add, remove or reorder entries unless you accept that
// every generated level after them shifts (count drives the generator).
// =============================================================================

// ----------------------------------------------------------------------------
// Primitives
// ----------------------------------------------------------------------------

ShapeFn _circle(double cx, double cy, double r) => (x, y) {
  final dx = x - cx, dy = y - cy;
  return dx * dx + dy * dy <= r * r;
};

ShapeFn _ellipse(
  double cx,
  double cy,
  double rx,
  double ry, [
  double rot = 0,
]) => (x, y) {
  final dx = x - cx, dy = y - cy;
  final c = math.cos(rot), s = math.sin(rot);
  final u = dx * c + dy * s;
  final v = -dx * s + dy * c;
  return (u * u) / (rx * rx) + (v * v) / (ry * ry) <= 1;
};

ShapeFn _rect(double cx, double cy, double hw, double hh) =>
    (x, y) => (x - cx).abs() <= hw && (y - cy).abs() <= hh;

ShapeFn _capsule(double x1, double y1, double x2, double y2, double r) =>
    (x, y) {
      final px = x - x1, py = y - y1;
      final dx = x2 - x1, dy = y2 - y1;
      final l2 = dx * dx + dy * dy;
      var t = l2 == 0 ? 0.0 : (px * dx + py * dy) / l2;
      t = t.clamp(0.0, 1.0).toDouble();
      final qx = px - dx * t, qy = py - dy * t;
      return qx * qx + qy * qy <= r * r;
    };

/// Polygon from a flat list [x1, y1, x2, y2, ...].
ShapeFn _poly(List<double> f) {
  final n = f.length ~/ 2;
  return (x, y) {
    var inside = false;
    for (var i = 0, j = n - 1; i < n; j = i++) {
      final xi = f[2 * i], yi = f[2 * i + 1];
      final xj = f[2 * j], yj = f[2 * j + 1];
      if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
        inside = !inside;
      }
    }
    return inside;
  };
}

ShapeFn _star(double cx, double cy, double outer, double inner, int points) {
  final f = <double>[];
  for (var i = 0; i < points * 2; i++) {
    final a = -math.pi / 2 + i * math.pi / points;
    final r = i.isEven ? outer : inner;
    f
      ..add(cx + math.cos(a) * r)
      ..add(cy + math.sin(a) * r);
  }
  return _poly(f);
}

/// Shape defined by a radius per angle (gears, suns ...).
ShapeFn _polar(double Function(double angle) radius) =>
    (x, y) => math.sqrt(x * x + y * y) <= radius(math.atan2(y, x));

ShapeFn _union(List<ShapeFn> l) => (x, y) {
  for (final f in l) {
    if (f(x, y)) return true;
  }
  return false;
};

ShapeFn _and(ShapeFn a, ShapeFn b) =>
    (x, y) => a(x, y) && b(x, y);

ShapeFn _minus(ShapeFn a, List<ShapeFn> holes) => (x, y) {
  if (!a(x, y)) return false;
  for (final h in holes) {
    if (h(x, y)) return false;
  }
  return true;
};

/// Left/right symmetric copy (ears, eyes, wings, legs).
ShapeFn _sym(ShapeFn f) =>
    (x, y) => f(x, y) || f(-x, y);

/// Draws holes only on boards big enough to show them.
ShapeFn _carve(ShapeFn base, bool detail, List<ShapeFn> holes) =>
    detail ? _minus(base, holes) : base;

// ----------------------------------------------------------------------------
// Shapes
// ----------------------------------------------------------------------------

ShapeFn _heart() => (x, y) {
  final u = x / 0.85;
  final v = -y / 0.85 + 0.1;
  final a = u * u + v * v - 1;
  return a * a * a - u * u * v * v * v <= 0;
};

ShapeFn _moon() => _minus(_circle(0, 0, 0.95), [_circle(0.45, -0.1, 0.78)]);

ShapeFn _drop() => _union([
  _circle(0, 0.35, 0.6),
  _poly([-0.57, 0.2, 0, -1.0, 0.57, 0.2]),
]);

ShapeFn _arrowShape() => _poly([
  0, -1.0, 0.7, -0.2, 0.28, -0.2, 0.28, 1.0, //
  -0.28, 1.0, -0.28, -0.2, -0.7, -0.2,
]);

ShapeFn _bolt() => _poly([
  0.2, -1.0, -0.5, 0.15, -0.05, 0.15, //
  -0.25, 1.0, 0.5, -0.2, 0.05, -0.2,
]);

ShapeFn _gem() =>
    _poly([-0.5, -0.8, 0.5, -0.8, 0.95, -0.2, 0, 0.95, -0.95, -0.2]);

ShapeFn _house(bool d) => _carve(
  _union([
    _rect(0, 0.4, 0.72, 0.5),
    _poly([-1.0, -0.1, 0, -0.95, 1.0, -0.1]),
    _rect(0.55, -0.7, 0.1, 0.25),
  ]),
  d,
  [_rect(0, 0.65, 0.15, 0.25), _sym(_rect(-0.42, 0.25, 0.12, 0.12))],
);

ShapeFn _tree() => _union([
  _circle(0, -0.45, 0.5),
  _circle(-0.4, -0.15, 0.42),
  _circle(0.4, -0.15, 0.42),
  _rect(0, 0.6, 0.14, 0.4),
]);

ShapeFn _apple() => _union([
  _minus(
    _union([
      _circle(-0.3, 0.1, 0.55),
      _circle(0.3, 0.1, 0.55),
      _circle(0, 0.25, 0.6),
    ]),
    [_circle(0, -0.58, 0.16)],
  ),
  _capsule(0, -0.45, 0.08, -0.95, 0.07),
  _ellipse(0.32, -0.75, 0.26, 0.12, -0.4),
]);

ShapeFn _mushroom(bool d) => _union([
  _carve(_and(_ellipse(0, -0.15, 0.95, 0.7), _rect(0, -0.5, 2.0, 0.6)), d, [
    _circle(-0.4, -0.3, 0.14),
    _circle(0.3, -0.5, 0.12),
    _circle(0.5, -0.2, 0.1),
  ]),
  _rect(0, 0.55, 0.3, 0.5),
]);

ShapeFn _flower() {
  const cy = -0.3;
  return _union([
    for (var i = 0; i < 6; i++)
      _circle(
        0.45 * math.cos(i * math.pi / 3),
        cy + 0.45 * math.sin(i * math.pi / 3),
        0.28,
      ),
    _circle(0, cy, 0.22),
    _rect(0, 0.5, 0.08, 0.55),
    _ellipse(0.3, 0.55, 0.25, 0.12, -0.5),
  ]);
}

ShapeFn _bear(bool d) => _carve(
  _union([_circle(0, 0.1, 0.75), _sym(_circle(-0.58, -0.58, 0.28))]),
  d,
  [_sym(_circle(-0.27, -0.05, 0.09)), _ellipse(0, 0.3, 0.14, 0.1)],
);

ShapeFn _cat(bool d) => _carve(
  _union([
    _circle(0, 0.15, 0.72),
    _sym(_poly([-0.72, 0.0, -0.68, -0.98, -0.1, -0.55])),
  ]),
  d,
  [_sym(_circle(-0.28, 0.05, 0.1)), _circle(0, 0.32, 0.07)],
);

ShapeFn _rabbit(bool d) => _carve(
  _union([_circle(0, 0.4, 0.62), _sym(_ellipse(-0.25, -0.5, 0.17, 0.5, 0.12))]),
  d,
  [_sym(_circle(-0.25, 0.3, 0.09)), _circle(0, 0.55, 0.07)],
);

ShapeFn _donut() => _minus(_circle(0, 0, 0.95), [_circle(0, 0, 0.32)]);

ShapeFn _gear(bool d) => _carve(
  _polar((a) => math.cos(8 * a) > -0.1 ? 0.95 : 0.7),
  d,
  [_circle(0, 0, 0.25)],
);

ShapeFn _sun() => _polar(
  (a) => 0.5 + 0.5 * math.pow(math.max(0.0, math.cos(8 * a)), 6).toDouble(),
);

ShapeFn _fish(bool d) => _carve(
  _union([
    _ellipse(-0.1, 0, 0.75, 0.45),
    _poly([0.55, 0.0, 1.0, -0.4, 1.0, 0.4]),
  ]),
  d,
  [_circle(-0.55, -0.1, 0.08)],
);

ShapeFn _duck(bool d) => _carve(
  _union([
    _ellipse(0.05, 0.4, 0.8, 0.5),
    _circle(-0.5, -0.3, 0.36),
    _capsule(-0.45, -0.1, -0.35, 0.3, 0.3),
    _poly([-0.8, -0.38, -1.1, -0.25, -0.8, -0.15]),
    _poly([0.6, 0.15, 1.0, -0.15, 0.85, 0.5]),
  ]),
  d,
  [_circle(-0.55, -0.38, 0.07)],
);

ShapeFn _butterfly() => _union([
  _sym(_ellipse(-0.5, -0.3, 0.45, 0.35, 0.4)),
  _sym(_ellipse(-0.38, 0.35, 0.32, 0.28, -0.3)),
  _capsule(0, -0.5, 0, 0.65, 0.09),
  _sym(_capsule(-0.04, -0.5, -0.28, -0.9, 0.06)),
]);

ShapeFn _crown() => _union([
  _poly([
    -0.9, 0.6, -0.9, -0.5, -0.45, 0.0, 0, -0.7, //
    0.45, 0.0, 0.9, -0.5, 0.9, 0.6,
  ]),
  _circle(-0.9, -0.6, 0.12),
  _circle(0, -0.8, 0.12),
  _circle(0.9, -0.6, 0.12),
]);

ShapeFn _key(bool d) => _union([
  _carve(_circle(-0.6, 0, 0.4), d, [_circle(-0.6, 0, 0.16)]),
  _rect(0.3, 0, 0.65, 0.09),
  _rect(0.65, 0.17, 0.07, 0.17),
  _rect(0.88, 0.17, 0.07, 0.17),
]);

ShapeFn _cup() => _union([
  _poly([-0.75, -0.5, 0.55, -0.5, 0.4, 0.7, -0.6, 0.7]),
  _and(
    _minus(_circle(0.62, 0.1, 0.36), [_circle(0.62, 0.1, 0.18)]),
    _rect(1.5, 0, 1.0, 2.0),
  ),
  _ellipse(-0.1, 0.82, 0.95, 0.14),
]);

ShapeFn _ghost(bool d) => _carve(
  _minus(_union([_circle(0, -0.2, 0.7), _rect(0, 0.3, 0.7, 0.5)]), [
    _circle(-0.47, 0.85, 0.22),
    _circle(0, 0.85, 0.22),
    _circle(0.47, 0.85, 0.22),
  ]),
  d,
  [_sym(_ellipse(-0.25, -0.25, 0.1, 0.15)), _circle(0, 0.1, 0.1)],
);

ShapeFn _snowman() => _union([
  _circle(0, 0.6, 0.5),
  _circle(0, -0.05, 0.35),
  _circle(0, -0.55, 0.24),
  _rect(0, -0.8, 0.3, 0.05),
  _rect(0, -0.93, 0.16, 0.1),
  _sym(_capsule(-0.3, -0.1, -0.85, -0.4, 0.07)),
]);

ShapeFn _umbrella(bool d) => _union([
  _carve(_and(_circle(0, -0.1, 0.95), _rect(0, -1.0, 2.0, 0.9)), d, [
    _circle(-0.63, -0.1, 0.31),
    _circle(0, -0.1, 0.31),
    _circle(0.63, -0.1, 0.31),
  ]),
  _capsule(0, -0.1, 0, 0.75, 0.08),
  _capsule(0, 0.7, -0.2, 0.92, 0.08),
  _capsule(-0.2, 0.92, -0.42, 0.75, 0.08),
]);

ShapeFn _rocket(bool d) => _carve(
  _union([
    _rect(0, 0.05, 0.3, 0.6),
    _poly([-0.3, -0.55, 0, -1.1, 0.3, -0.55]),
    _sym(_poly([-0.3, 0.2, -0.65, 0.75, -0.3, 0.65])),
    _poly([-0.15, 0.65, 0, 1.1, 0.15, 0.65]),
  ]),
  d,
  [_circle(0, -0.15, 0.14)],
);

ShapeFn _bell() => _union([
  _and(_circle(0, -0.1, 0.6), _rect(0, -0.8, 2.0, 0.7)),
  _poly([-0.6, -0.1, 0.6, -0.1, 0.85, 0.55, -0.85, 0.55]),
  _rect(0, 0.6, 0.95, 0.08),
  _circle(0, 0.85, 0.17),
  _circle(0, -0.78, 0.1),
]);

ShapeFn _sailboat() => _union([
  _poly([-0.9, 0.35, 0.9, 0.35, 0.55, 0.8, -0.55, 0.8]),
  _rect(0.01, -0.3, 0.05, 0.65),
  _poly([-0.05, -0.95, -0.05, 0.25, -0.75, 0.25]),
  _poly([0.07, -0.6, 0.07, 0.25, 0.6, 0.25]),
]);

ShapeFn _car(bool d) => _union([
  _rect(0, 0.2, 0.95, 0.28),
  _poly([-0.55, -0.08, -0.35, -0.55, 0.35, -0.55, 0.65, -0.08]),
  _carve(_sym(_circle(-0.55, 0.5, 0.25)), d, [_sym(_circle(-0.55, 0.5, 0.08))]),
]);

ShapeFn _anchor(bool d) => _union([
  _carve(_circle(0, -0.85, 0.22), d, [_circle(0, -0.85, 0.09)]),
  _capsule(0, -0.7, 0, 0.85, 0.1),
  _rect(0, -0.45, 0.4, 0.09),
  _and(
    _minus(_circle(0, 0.1, 0.85), [_circle(0, 0.1, 0.65)]),
    _rect(0, 0.8, 2.0, 0.7),
  ),
  _sym(_poly([-0.97, -0.12, -0.55, 0.12, -0.9, 0.2])),
]);

ShapeFn _cactus() => _union([
  _rect(0, 0.1, 0.25, 0.8),
  _circle(0, -0.7, 0.25),
  _capsule(-0.25, 0.2, -0.6, 0.2, 0.12),
  _capsule(-0.6, 0.2, -0.6, -0.35, 0.12),
  _capsule(0.25, 0.4, 0.6, 0.4, 0.12),
  _capsule(0.6, 0.4, 0.6, -0.1, 0.12),
  _rect(0, 0.95, 0.42, 0.15),
]);

ShapeFn _turtle() => _union([
  _ellipse(0, 0.05, 0.62, 0.78),
  _circle(0, -0.92, 0.24),
  _sym(_circle(-0.62, -0.45, 0.22)),
  _sym(_circle(-0.62, 0.55, 0.22)),
  _poly([-0.12, 0.78, 0.12, 0.78, 0, 1.1]),
]);

ShapeFn _note() => _union([
  _ellipse(-0.28, 0.6, 0.36, 0.26, -0.4),
  _rect(0, -0.1, 0.07, 0.7),
  _poly([0.0, -0.8, 0.6, -0.5, 0.6, -0.15, 0.0, -0.45]),
]);

// ----------------------------------------------------------------------------
// Library
// ----------------------------------------------------------------------------

class ShapeEntry {
  final String name;
  final String category;

  /// [detail] = true when the board is big enough for eyes, windows, holes.
  final ShapeFn Function(bool detail) build;

  const ShapeEntry(this.name, this.category, this.build);
}

class ShapeLibrary {
  /// Levels from which small details (eyes, windows, holes) are drawn.
  static const int detailFromLevel = 12;

  /// Ordered from easiest to hardest to recognise on a small board.
  static final List<ShapeEntry> all = [
    // Basic: chunky, readable even on a tiny board.
    ShapeEntry('Circle', 'Basic', (_) => _circle(0, 0, 0.95)),
    ShapeEntry('Heart', 'Basic', (_) => _heart()),
    ShapeEntry('Star', 'Basic', (_) => _star(0, 0.05, 1.0, 0.42, 5)),
    ShapeEntry('Gem', 'Basic', (_) => _gem()),
    ShapeEntry('Moon', 'Nature', (_) => _moon()),
    ShapeEntry('Drop', 'Nature', (_) => _drop()),
    ShapeEntry('Arrow', 'Basic', (_) => _arrowShape()),
    ShapeEntry('Lightning', 'Nature', (_) => _bolt()),
    // Medium
    ShapeEntry('House', 'Object', _house),
    ShapeEntry('Tree', 'Nature', (_) => _tree()),
    ShapeEntry('Apple', 'Food', (_) => _apple()),
    ShapeEntry('Mushroom', 'Nature', _mushroom),
    ShapeEntry('Flower', 'Nature', (_) => _flower()),
    ShapeEntry('Bear', 'Animal', _bear),
    ShapeEntry('Cat', 'Animal', _cat),
    ShapeEntry('Rabbit', 'Animal', _rabbit),
    ShapeEntry('Donut', 'Food', (_) => _donut()),
    ShapeEntry('Gear', 'Object', _gear),
    ShapeEntry('Sun', 'Nature', (_) => _sun()),
    // Hard
    ShapeEntry('Fish', 'Animal', _fish),
    ShapeEntry('Duck', 'Animal', _duck),
    ShapeEntry('Butterfly', 'Animal', (_) => _butterfly()),
    ShapeEntry('Crown', 'Object', (_) => _crown()),
    ShapeEntry('Key', 'Object', _key),
    ShapeEntry('Coffee Cup', 'Object', (_) => _cup()),
    ShapeEntry('Ghost', 'Fun', _ghost),
    ShapeEntry('Snowman', 'Fun', (_) => _snowman()),
    ShapeEntry('Umbrella', 'Object', _umbrella),
    ShapeEntry('Rocket', 'Object', _rocket),
    ShapeEntry('Bell', 'Object', (_) => _bell()),
    // Expert
    ShapeEntry('Sailboat', 'Object', (_) => _sailboat()),
    ShapeEntry('Car', 'Object', _car),
    ShapeEntry('Anchor', 'Object', _anchor),
    ShapeEntry('Cactus', 'Nature', (_) => _cactus()),
    ShapeEntry('Turtle', 'Animal', (_) => _turtle()),
    ShapeEntry('Music Note', 'Object', (_) => _note()),
  ];

  static int get count => all.length;

  /// Deterministic shape for a level.
  ///
  /// Levels 1..[count] use the hand-made shapes above. Every later level is
  /// produced by [ShapeGenerator] (kinds from the world deck, mixed with
  /// trait-based composers), so the game never runs out of new silhouettes.
  static ({String name, String category, ShapeFn shape}) forLevel(int level) {
    final l = math.max(1, level);

    if (l > all.length) {
      final g = ShapeGenerator.forLevel(l);
      return (name: g.name, category: g.category, shape: g.shape);
    }

    final entry = all[l - 1];
    return (
      name: entry.name,
      category: entry.category,
      shape: entry.build(l >= detailFromLevel),
    );
  }

  /// World / theme name for a level ("Critters", "Machines", ...).
  /// Curated levels count as the first world.
  static String worldName(int level) => ShapeGenerator.worldName(level);
}
