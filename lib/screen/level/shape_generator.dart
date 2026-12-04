import 'dart:math' as math;

import 'level_design.dart' show ShapeFn;
import 'shape_library.dart' show ShapeLibrary;

// =============================================================================
// SHAPE GENERATOR  -  unlimited, recognisable, deterministic, no repeats
//
//  * 13 shape FAMILIES (face, rocket, vehicle, boat, tree, flower, building,
//    symbol, fish, bug, bird, object, beast). Each family has many KINDS
//    (Fox, Robot, Windmill, Octopus, Elephant ...) built from random PARTS.
//  * Parts are signed-distance functions (SDF): blended, mirrored, carved.
//  * Level n always makes the same shape (seeded), on every device.
//  * Worlds: every 25 levels the theme changes (Critters, Machines, Garden,
//    Kingdom, Deep Sea).
//  * NO REPEATS:
//      - a kind that already exists in the curated ShapeLibrary (Rocket,
//        Car, Sailboat, Cat ...) is never generated, so level 37 can never
//        look like level 29;
//      - every world uses a shuffled "deck" of kinds: a kind comes back only
//        after the whole deck was used, and the same family never appears
//        twice in a row.
//  * Every candidate is VALIDATED on a raster (single piece, not cut off,
//    sane proportions, not too thin). A bad one is re-rolled with the next
//    seed. If everything fails, a curated shape is used.
//  * Results are cached, so repeated calls are cheap.
// =============================================================================

typedef _Sd = double Function(double x, double y); // < 0 inside, > 0 outside

// ----------------------------------------------------------------------------
// SDF toolkit
// ----------------------------------------------------------------------------

double _smin(double a, double b, double k) {
  if (k <= 0) return math.min(a, b);
  final h = (0.5 + 0.5 * (b - a) / k).clamp(0.0, 1.0).toDouble();
  return b * (1 - h) + a * h - k * h * (1 - h);
}

_Sd _c(double cx, double cy, double r) =>
    (x, y) => math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)) - r;

_Sd _ell(double cx, double cy, double rx, double ry) => (x, y) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  return (math.sqrt(dx * dx + dy * dy) - 1) * math.min(rx, ry);
};

_Sd _box(double cx, double cy, double hw, double hh, [double round = 0]) =>
    (x, y) {
      final qx = (x - cx).abs() - hw + round;
      final qy = (y - cy).abs() - hh + round;
      final ox = math.max(qx, 0.0), oy = math.max(qy, 0.0);
      return math.sqrt(ox * ox + oy * oy) +
          math.min(math.max(qx, qy), 0.0) -
          round;
    };

_Sd _cap(double x1, double y1, double x2, double y2, double r) => (x, y) {
  final px = x - x1, py = y - y1;
  final dx = x2 - x1, dy = y2 - y1;
  final l2 = dx * dx + dy * dy;
  var t = l2 == 0 ? 0.0 : (px * dx + py * dy) / l2;
  t = t.clamp(0.0, 1.0).toDouble();
  final qx = px - dx * t, qy = py - dy * t;
  return math.sqrt(qx * qx + qy * qy) - r;
};

/// Polygon from a flat list [x1, y1, x2, y2, ...].
_Sd _poly(List<double> f) {
  final n = f.length ~/ 2;
  return (x, y) {
    var d2 = double.infinity;
    var inside = false;
    for (var i = 0, j = n - 1; i < n; j = i++) {
      final xi = f[2 * i], yi = f[2 * i + 1];
      final xj = f[2 * j], yj = f[2 * j + 1];
      final ex = xj - xi, ey = yj - yi;
      final wx = x - xi, wy = y - yi;
      final l2 = ex * ex + ey * ey;
      var t = l2 == 0 ? 0.0 : (wx * ex + wy * ey) / l2;
      t = t.clamp(0.0, 1.0).toDouble();
      final dx = wx - ex * t, dy = wy - ey * t;
      final dd = dx * dx + dy * dy;
      if (dd < d2) d2 = dd;
      if ((yi > y) != (yj > y) && x < ex * (y - yi) / (yj - yi) + xi) {
        inside = !inside;
      }
    }
    final d = math.sqrt(d2);
    return inside ? -d : d;
  };
}

List<double> _starFlat(
  double cx,
  double cy,
  double outer,
  double inner,
  int n,
) {
  final f = <double>[];
  for (var i = 0; i < n * 2; i++) {
    final a = -math.pi / 2 + i * math.pi / n;
    final rr = i.isEven ? outer : inner;
    f
      ..add(cx + math.cos(a) * rr)
      ..add(cy + math.sin(a) * rr);
  }
  return f;
}

List<double> _regularFlat(double rad, int n) {
  final f = <double>[];
  for (var i = 0; i < n; i++) {
    final a = -math.pi / 2 + i * math.pi * 2 / n;
    f
      ..add(math.cos(a) * rad)
      ..add(math.sin(a) * rad);
  }
  return f;
}

/// Shape given by a radius per angle (gears, suns, rosettes).
_Sd _polar(double Function(double angle) radius) =>
    (x, y) => math.sqrt(x * x + y * y) - radius(math.atan2(y, x));

/// Union. [k] > 0 blends the parts smoothly (organic look).
_Sd _u(List<_Sd> l, [double k = 0]) => (x, y) {
  var d = l.first(x, y);
  for (var i = 1; i < l.length; i++) {
    d = _smin(d, l[i](x, y), k);
  }
  return d;
};

_Sd _sub(_Sd a, List<_Sd> holes) => (x, y) {
  var d = a(x, y);
  for (final h in holes) {
    d = math.max(d, -h(x, y));
  }
  return d;
};

_Sd _int(_Sd a, _Sd b) =>
    (x, y) => math.max(a(x, y), b(x, y));

/// Left/right mirrored copy: build the left half, get both sides.
_Sd _sym(_Sd f) =>
    (x, y) => math.min(f(x, y), f(-x, y));

ShapeFn _asShape(_Sd s) =>
    (x, y) => s(x, y) <= 0;

// ----------------------------------------------------------------------------
// Seeded random helper
// ----------------------------------------------------------------------------

class _R {
  final math.Random _r;

  _R(int seed) : _r = math.Random(seed);

  double range(double a, double b) => a + _r.nextDouble() * (b - a);

  int intIn(int a, int b) => a + _r.nextInt(b - a + 1);

  bool chance(double p) => _r.nextDouble() < p;

  T pick<T>(List<T> l) => l[_r.nextInt(l.length)];
}

class _Gen {
  final String name;
  final String category;
  final _Sd sd;

  _Gen(this.name, this.category, this.sd);
}

/// c = complexity 0..1, d = draw small details, forced = exact kind to build.
typedef _GenFn = _Gen Function(_R r, double c, bool d, [String? forced]);

// ----------------------------------------------------------------------------
// Kinds per family (single source of truth)
// ----------------------------------------------------------------------------

const _faceKinds = [
  'Fox', 'Cat', 'Bear', 'Rabbit', 'Owl', 'Monster', 'Robot', 'Alien', //
  'Dog', 'Pig', 'Frog', 'Lion', 'Cyclops', 'Wizard',
];
const _rocketKinds = [
  'Rocket',
  'Shuttle',
  'Missile',
  'Capsule',
  'Ufo',
  'Satellite',
];
const _vehicleKinds = [
  'Car',
  'Truck',
  'Bus',
  'Train',
  'Tractor',
  'Plane',
  'Helicopter',
];
const _boatKinds = ['Sailboat', 'Steamship', 'Submarine', 'Canoe'];
const _treeKinds = ['Oak', 'Pine', 'Palm', 'Cypress', 'Baobab', 'Willow'];
const _flowerKinds = ['Daisy', 'Flower', 'Tulip', 'Sunflower', 'Lotus'];
const _buildingKinds = [
  'House',
  'Castle',
  'Lighthouse',
  'Windmill',
  'Pagoda',
  'Church',
  'Tent',
  'Barn',
];
const _symbolKinds = [
  'Star',
  'Gear',
  'Sun',
  'Rosette',
  'Shield',
  'Clover',
  'Cross',
  'Cloud',
  'Diamond',
  'Ring',
  'Badge',
  'Hexagon',
  'Sparkle',
];
const _fishKinds = [
  'Fish',
  'Shark',
  'Whale',
  'Dolphin',
  'Octopus',
  'Crab',
  'Starfish',
  'Jellyfish',
];
const _bugKinds = ['Beetle', 'Ant', 'Spider', 'Bee', 'Snail', 'Caterpillar'];
const _birdKinds = ['Bird', 'Penguin', 'Swan', 'Chicken', 'Flamingo'];
const _objectKinds = [
  'Potion',
  'Trophy',
  'Sword',
  'Key',
  'Lamp',
  'Hammer',
  'Book',
  'Guitar',
  'Hourglass',
  'Candle',
  'Teapot',
  'Kite',
  'Balloon',
];
const _beastKinds = ['Elephant', 'Dino', 'Cow', 'Giraffe', 'Horse', 'Dragon'];

// ----------------------------------------------------------------------------
// Families
// ----------------------------------------------------------------------------

// 0 --------------------------------------------------------------- FACE
_Gen _face(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_faceKinds);
  const animals = {
    'Fox',
    'Cat',
    'Bear',
    'Rabbit',
    'Owl',
    'Dog',
    'Pig',
    'Frog',
    'Lion',
  };
  const bustKinds = {
    'Fox',
    'Cat',
    'Bear',
    'Owl',
    'Monster',
    'Robot',
    'Dog',
    'Cyclops',
  };

  var hw = r.range(0.58, 0.72);
  if (kind == 'Owl') hw *= 1.1;
  if (kind == 'Rabbit') hw *= 0.85;
  if (kind == 'Lion') hw = r.range(0.48, 0.55);
  if (kind == 'Frog') hw *= 1.1;
  if (kind == 'Wizard') hw *= 0.8;

  var hh = hw * r.range(0.88, 1.0);
  if (kind == 'Frog') hh = hw * 0.62;

  final double cy = kind == 'Rabbit'
      ? 0.3
      : kind == 'Alien'
      ? 0.1
      : kind == 'Wizard'
      ? 0.25
      : kind == 'Frog'
      ? 0.2
      : 0.0;
  final top = cy - hh;

  final parts = <_Sd>[
    if (kind == 'Robot')
      _box(0, cy, hw, hh, 0.12)
    else if (kind == 'Alien')
      _ell(0, cy + 0.05, hw * 0.85, hh * 1.12)
    else if (kind == 'Lion')
      _c(0, cy, hw * 1.1)
    else
      _ell(0, cy, hw, hh),
  ];

  if (kind == 'Fox' || kind == 'Cat') {
    final eh = kind == 'Fox' ? r.range(0.42, 0.5) : r.range(0.3, 0.42);
    parts.add(
      _sym(
        _poly([
          -hw * 0.95,
          cy - hh * 0.2,
          -hw * 0.8,
          top - eh,
          -hw * 0.1,
          top + 0.06,
        ]),
      ),
    );
    if (kind == 'Fox') {
      parts.add(
        _sym(
          _poly([
            -hw * 0.97, cy + hh * 0.05, -hw * 1.3, cy + hh * 0.5, //
            -hw * 0.5, cy + hh * 0.8,
          ]),
        ),
      );
    }
  } else if (kind == 'Bear') {
    parts.add(_sym(_c(-hw * 0.78, cy - hh * 0.78, r.range(0.2, 0.28))));
  } else if (kind == 'Rabbit') {
    parts.add(_sym(_ell(-hw * 0.4, top - 0.25, 0.15, r.range(0.42, 0.5))));
  } else if (kind == 'Owl') {
    parts.add(
      _sym(
        _poly([
          -hw * 0.95,
          top + 0.2,
          -hw * 0.85,
          top - 0.28,
          -hw * 0.3,
          top + 0.04,
        ]),
      ),
    );
  } else if (kind == 'Monster') {
    parts.add(
      _sym(
        _poly([
          -hw * 0.7, top + 0.1, -hw * 0.95, top - r.range(0.35, 0.45), //
          -hw * 0.25, top + 0.02,
        ]),
      ),
    );
  } else if (kind == 'Cyclops') {
    parts.add(
      _sym(
        _poly([
          -hw * 0.7, top + 0.1, -hw * 0.85, top - r.range(0.28, 0.36), //
          -hw * 0.3, top + 0.02,
        ]),
      ),
    );
  } else if (kind == 'Robot') {
    parts.add(_cap(0, top, 0, top - 0.3, 0.05));
    parts.add(_c(0, top - 0.38, 0.1));
    parts.add(_sym(_box(-hw - 0.08, cy, 0.08, 0.2)));
  } else if (kind == 'Alien') {
    parts.add(_sym(_cap(-0.2, top + 0.1, -0.4, top - 0.3, 0.05)));
    parts.add(_sym(_c(-0.4, top - 0.38, 0.1)));
  } else if (kind == 'Dog') {
    parts.add(_sym(_ell(-hw * 0.9, cy - hh * 0.05, 0.2, 0.42)));
  } else if (kind == 'Pig') {
    parts.add(
      _sym(
        _poly([
          -hw * 0.9,
          cy - hh * 0.3,
          -hw * 0.95,
          top - 0.15,
          -hw * 0.35,
          top + 0.05,
        ]),
      ),
    );
  } else if (kind == 'Frog') {
    parts.add(_sym(_c(-hw * 0.5, top - 0.02, 0.2)));
    parts.add(_sym(_ell(-hw * 0.9, cy + hh * 0.8, 0.22, 0.18)));
  } else if (kind == 'Lion') {
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi * 2 / 10;
      parts.add(_c(math.cos(a) * hw * 1.15, cy + math.sin(a) * hw * 1.15, 0.2));
    }
  } else if (kind == 'Wizard') {
    parts.add(
      _poly([
        -hw * 0.85, top + 0.1, 0.15, top - 0.72, hw * 0.85, top + 0.1, //
      ]),
    );
    parts.add(_ell(0, top + 0.08, hw * 1.2, 0.09));
    parts.add(_ell(0, cy + hh * 0.85, hw * 0.6, 0.36));
  }

  // Shoulders turn the head into a bust (more levels -> more often).
  if (bustKinds.contains(kind) && r.chance(0.3 + 0.5 * c)) {
    parts.add(_ell(0, cy + hh + 0.12, hw * 1.1, 0.3));
  }

  final ex = hw * 0.4, ey = cy - hh * 0.1;
  final holes = <_Sd>[];
  if (kind == 'Robot') {
    holes.add(_sym(_box(-ex, ey, 0.1, 0.1)));
    holes.add(_box(0, cy + hh * 0.5, hw * 0.5, 0.06));
  } else if (kind == 'Owl') {
    holes.add(_sym(_c(-hw * 0.42, cy - hh * 0.05, 0.2)));
  } else if (kind == 'Alien') {
    holes.add(_sym(_ell(-hw * 0.4, cy, 0.18, 0.1)));
  } else if (kind == 'Monster') {
    if (r.chance(0.4)) {
      holes.add(_c(0, ey, 0.18));
    } else {
      holes.add(_sym(_c(-ex, ey, 0.09)));
    }
    holes.add(_box(0, cy + hh * 0.5, hw * 0.5, 0.07));
  } else if (kind == 'Cyclops') {
    holes.add(_c(0, ey, 0.2));
    holes.add(_box(0, cy + hh * 0.5, hw * 0.4, 0.06));
  } else if (kind == 'Frog') {
    holes.add(_sym(_c(-hw * 0.5, top - 0.02, 0.07)));
    holes.add(_box(0, cy + hh * 0.3, hw * 0.55, 0.035));
  } else if (kind == 'Pig') {
    holes.add(_sym(_c(-ex, ey, 0.06)));
    holes.add(_sym(_c(-0.09, cy + hh * 0.35, 0.05)));
  } else if (kind == 'Wizard') {
    holes.add(_sym(_c(-ex * 0.9, cy - hh * 0.15, 0.06)));
  } else {
    holes.add(_sym(_c(-ex, ey, 0.08)));
    holes.add(_c(0, cy + hh * 0.3, 0.06));
  }

  final body = _u(parts, kind == 'Robot' ? 0 : 0.06);
  return _Gen(
    kind!,
    animals.contains(kind) ? 'Animal' : 'Fantasy',
    d ? _sub(body, holes) : body,
  );
}

// 1 ------------------------------------------------------------- ROCKET
_Gen _rocket(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_rocketKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];

  if (kind == 'Shuttle') {
    parts.add(_ell(0, 0, 0.3, 0.95));
    parts.add(_poly([-0.2, -0.7, 0, -1.2, 0.2, -0.7]));
    parts.add(_sym(_poly([-0.25, 0.1, -r.range(0.9, 1.05), 0.85, -0.2, 0.7])));
    parts.add(_box(0, 0.95, 0.15, 0.1));
    holes.add(_c(0, -0.4, 0.1));
  } else if (kind == 'Missile') {
    parts.add(_box(0, 0, 0.16, 0.8, 0.08));
    parts.add(_poly([-0.16, -0.7, 0, -1.15, 0.16, -0.7]));
    parts.add(_sym(_poly([-0.14, 0.2, -0.5, 0.9, -0.14, 0.65])));
    parts.add(_sym(_poly([-0.14, -0.35, -0.4, -0.1, -0.14, 0.0])));
    holes.add(_c(0, -0.2, 0.06));
  } else if (kind == 'Capsule') {
    parts.add(_poly([-0.22, -1.0, 0.22, -1.0, 0.68, 0.55, -0.68, 0.55]));
    parts.add(_box(0, 0.62, 0.74, 0.08));
    parts.add(_sym(_cap(-0.45, 0.62, -r.range(0.7, 0.85), 1.0, 0.07)));
    holes.add(_c(0, -0.1, 0.16));
  } else if (kind == 'Ufo') {
    parts.add(_ell(0, 0.25, 1.0, 0.28));
    parts.add(_ell(0, -0.05, 0.5, 0.42));
    parts.add(_sym(_cap(-0.5, 0.45, -0.72, 0.9, 0.06)));
    holes.add(_c(-0.55, 0.25, 0.07));
    holes.add(_c(0, 0.25, 0.07));
    holes.add(_c(0.55, 0.25, 0.07));
    holes.add(_ell(0, -0.12, 0.2, 0.15));
  } else if (kind == 'Satellite') {
    parts.add(_box(0, 0, 0.3, 0.3, 0.05));
    parts.add(_sym(_cap(-0.3, 0, -0.55, 0, 0.05)));
    parts.add(_sym(_box(-0.82, 0, 0.3, 0.26)));
    parts.add(_cap(0, -0.3, 0, -0.7, 0.05));
    parts.add(_c(0, -0.78, 0.13));
    parts.add(_cap(0, 0.3, 0, 0.55, 0.05));
    holes.add(_c(0, 0, 0.12));
    holes.add(_sym(_c(-0.82, 0, 0.08)));
  } else {
    final w = r.range(0.26, 0.36);
    final bh = r.range(0.55, 0.68);
    parts.add(_box(0, 0, w, bh, w * 0.3));
    parts.add(_poly([-w, -bh + 0.1, 0, -bh - r.range(0.4, 0.5), w, -bh + 0.1]));
    parts.add(
      _sym(
        _poly([
          -w + 0.02,
          0.05,
          -w - r.range(0.3, 0.42),
          bh + 0.2,
          -w + 0.02,
          bh - 0.05,
          //
        ]),
      ),
    );
    parts.add(
      _poly([
        -w * 0.5,
        bh - 0.05,
        0,
        bh + r.range(0.35, 0.45),
        w * 0.5,
        bh - 0.05,
      ]),
    );
    holes.add(_c(0, -bh * 0.3, 0.13));
    if (c > 0.5) holes.add(_c(0, bh * 0.2, 0.09));
  }

  final body = _u(parts);
  return _Gen(kind!, 'Machine', d ? _sub(body, holes) : body);
}

// 2 ----------------------------------------------------------- VEHICLE
_Gen _vehicle(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_vehicleKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];
  final wheels = <double>[];
  var wheelY = 0.56;
  var wheelR = 0.24;
  var wheelHole = 0.08;

  if (kind == 'Plane') {
    // Top view.
    parts.add(_ell(0, 0, 0.16, 0.95));
    parts.add(_sym(_poly([-0.12, -0.2, -1.0, 0.4, -1.0, 0.56, -0.12, 0.25])));
    parts.add(_sym(_poly([-0.1, 0.7, -0.45, 0.95, -0.45, 1.05, -0.1, 0.95])));
    holes.add(_c(0, -0.55, 0.07));
  } else if (kind == 'Helicopter') {
    parts.add(_ell(0, 0.15, 0.55, 0.4));
    parts.add(_cap(0.4, 0.1, 1.0, -0.2, 0.07));
    parts.add(_c(1.0, -0.26, 0.12));
    parts.add(_cap(0, -0.2, 0, -0.5, 0.05));
    parts.add(_box(0, -0.55, 1.0, 0.07));
    parts.add(_cap(-0.5, 0.75, 0.5, 0.75, 0.05));
    parts.add(_cap(-0.25, 0.5, -0.25, 0.75, 0.05));
    parts.add(_cap(0.25, 0.5, 0.25, 0.75, 0.05));
    holes.add(_ell(-0.22, 0.1, 0.2, 0.17));
  } else if (kind == 'Train') {
    parts.add(_box(-0.15, 0.2, 0.85, 0.28, 0.05));
    parts.add(_box(0.55, -0.15, 0.3, 0.35, 0.04));
    parts.add(_box(-0.6, -0.3, 0.1, 0.2));
    parts.add(_box(-0.6, -0.5, 0.17, 0.05));
    parts.add(_c(-0.2, -0.15, 0.2));
    wheels.addAll([-0.65, -0.2, 0.25, 0.65]);
    wheelY = 0.55;
    wheelR = 0.2;
    wheelHole = 0.07;
    holes.add(_box(0.55, -0.2, 0.14, 0.14));
  } else if (kind == 'Tractor') {
    parts.add(_box(0.45, 0.1, 0.45, 0.22, 0.04));
    parts.add(_box(-0.3, -0.2, 0.38, 0.5, 0.05));
    parts.add(_cap(0.7, -0.1, 0.7, -0.55, 0.05));
    parts.add(_c(-0.45, 0.5, 0.45));
    parts.add(_c(0.6, 0.62, 0.28));
    holes.add(_box(-0.3, -0.3, 0.2, 0.22));
    holes.add(_c(-0.45, 0.5, 0.15));
    holes.add(_c(0.6, 0.62, 0.1));
  } else {
    final bw = r.range(0.82, 0.95);
    parts.add(_box(0, 0.25, bw, 0.26, 0.08));
    if (kind == 'Car') {
      parts.add(
        _poly([
          -bw * 0.58, 0.0, -bw * 0.36, -0.5, bw * 0.36, -0.5, bw * 0.66, 0.0, //
        ]),
      );
      holes.add(_box(0, -0.24, bw * 0.28, 0.13, 0.03));
      wheels.addAll([-bw * 0.55, bw * 0.55]);
    } else if (kind == 'Truck') {
      parts.add(_box(-bw * 0.35, -0.1, bw * 0.6, 0.4, 0.05));
      parts.add(_box(bw * 0.62, -0.05, bw * 0.33, 0.3, 0.05));
      holes.add(_box(bw * 0.68, -0.12, bw * 0.15, 0.1));
      wheels.addAll([-bw * 0.65, -bw * 0.25, bw * 0.62]);
    } else {
      parts.add(_box(0, -0.05, bw, 0.45, 0.1));
      final n = r.intIn(3, 5);
      for (var i = 0; i < n; i++) {
        holes.add(_box(-bw * 0.75 + i * (bw * 1.5 / (n - 1)), -0.2, 0.1, 0.1));
      }
      wheels.addAll([-bw * 0.55, bw * 0.55]);
    }
  }

  for (final x in wheels) {
    parts.add(_c(x, wheelY, wheelR));
    holes.add(_c(x, wheelY, wheelHole));
  }

  final body = _u(parts);
  return _Gen(kind!, 'Machine', d ? _sub(body, holes) : body);
}

// 3 --------------------------------------------------------------- BOAT
_Gen _boat(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_boatKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];

  if (kind == 'Sailboat') {
    parts.add(_poly([-0.95, 0.35, 0.95, 0.35, 0.6, 0.82, -0.6, 0.82]));
    parts.add(_box(0.0, -0.3, 0.05, 0.65));
    parts.add(_poly([-0.05, -0.95 + r.range(0, 0.1), -0.05, 0.2, -0.75, 0.2]));
    if (r.chance(0.5 + 0.4 * c)) {
      parts.add(_poly([0.07, -0.7, 0.07, 0.2, 0.65, 0.2]));
    }
    if (c > 0.3) parts.add(_poly([0, -0.95, 0.35, -0.85, 0, -0.75]));
  } else if (kind == 'Steamship') {
    parts.add(_poly([-0.95, 0.35, 0.95, 0.35, 0.6, 0.82, -0.6, 0.82]));
    parts.add(_box(0, 0.12, r.range(0.45, 0.6), 0.2));
    parts.add(_box(0.05, -0.2, 0.3, 0.14));
    if (r.chance(0.5)) {
      parts.add(_box(-0.1, -0.5, 0.09, 0.2));
      parts.add(_box(0.2, -0.5, 0.09, 0.2));
    } else {
      parts.add(_box(0.05, -0.5, 0.09, 0.2));
    }
    for (var i = 0; i < 3; i++) {
      holes.add(_c(-0.5 + i * 0.5, 0.55, 0.07));
    }
  } else if (kind == 'Submarine') {
    parts.add(_ell(0, 0.2, 0.95, 0.38));
    parts.add(_box(0.05, -0.25, 0.2, 0.2, 0.05));
    parts.add(_cap(0.05, -0.45, 0.05, -0.8, 0.045));
    parts.add(_cap(0.05, -0.8, -0.2, -0.8, 0.045));
    parts.add(_box(1.0, 0.2, 0.07, 0.3));
    holes.add(_c(-0.6, 0.2, 0.1));
    holes.add(_c(-0.25, 0.2, 0.1));
    holes.add(_c(0.45, 0.2, 0.1));
  } else {
    // Canoe with a paddler.
    parts.add(
      _poly([
        -1.05,
        0.0,
        -0.5,
        0.2,
        0.5,
        0.2,
        1.05,
        0.0,
        0.7,
        0.55,
        -0.7,
        0.55,
      ]),
    );
    parts.add(_c(0, -0.4, 0.18));
    parts.add(_ell(0, -0.05, 0.17, 0.25));
    parts.add(_cap(0.15, -0.2, 0.7, 0.45, 0.06));
    holes.add(_c(-0.55, 0.28, 0.05));
  }

  final body = _u(parts);
  return _Gen(
    kind!,
    'Machine',
    d && holes.isNotEmpty ? _sub(body, holes) : body,
  );
}

// 4 --------------------------------------------------------------- TREE
_Gen _tree(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_treeKinds);
  final parts = <_Sd>[];
  var k = 0.0;

  if (kind == 'Oak') {
    parts.add(_box(0, 0.65, 0.13, 0.4));
    parts.add(_c(0, -0.3, 0.5));
    final n = r.intIn(3, 5);
    final off = r.range(0.0, math.pi * 2);
    for (var i = 0; i < n; i++) {
      final a = off + i * math.pi * 2 / n;
      parts.add(
        _c(0.45 * math.cos(a), -0.25 + 0.4 * math.sin(a), r.range(0.28, 0.36)),
      );
    }
    k = 0.12;
  } else if (kind == 'Pine') {
    final n = r.intIn(2, 4) + (c > 0.5 ? 1 : 0);
    for (var i = 0; i < n; i++) {
      final y0 = -1.0 + i * (1.0 / n);
      final y1 = y0 + 1.3 / n;
      final hw = 0.35 + 0.55 * (i + 1) / n;
      parts.add(_poly([0, y0, -hw, y1, hw, y1]));
    }
    parts.add(_box(0, 0.5, 0.13, 0.4));
  } else if (kind == 'Palm') {
    final bend = r.range(0.15, 0.35);
    final pts = [
      [0.0, 0.95], [bend * 0.4, 0.4], [bend, -0.2], [bend * 1.2, -0.55], //
    ];
    for (var i = 0; i < pts.length - 1; i++) {
      parts.add(_cap(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 0.1));
    }
    final cx = bend * 1.2, cy = -0.55;
    final n = r.intIn(5, 7);
    for (var i = 0; i < n; i++) {
      final a = -math.pi * (0.95 - 0.9 * i / (n - 1));
      final len = r.range(0.62, 0.78) * (1 - 0.25 * math.sin(a).abs());
      final ex = cx + math.cos(a) * len;
      final ey = cy + math.sin(a) * len + 0.3 * math.cos(a).abs();
      parts.add(_cap(cx, cy, ex, ey, 0.1));
    }
    parts.add(_c(cx - 0.1, cy + 0.14, 0.1));
    parts.add(_c(cx + 0.1, cy + 0.14, 0.1));
    parts.add(_ell(0, 1.0, 0.4, 0.1));
  } else if (kind == 'Cypress') {
    parts.add(_ell(0, -0.1, r.range(0.34, 0.42), 0.9));
    parts.add(_box(0, 0.9, 0.09, 0.15));
    k = 0.04;
  } else if (kind == 'Baobab') {
    parts.add(_poly([-0.28, -0.2, 0.28, -0.2, 0.45, 1.0, -0.45, 1.0]));
    parts.add(_c(-0.38, -0.5, 0.28));
    parts.add(_c(0, -0.62, 0.3));
    parts.add(_c(0.38, -0.5, 0.28));
    parts.add(_cap(-0.2, -0.15, -0.55, -0.45, 0.08));
    parts.add(_cap(0.2, -0.15, 0.55, -0.45, 0.08));
    k = 0.05;
  } else {
    // Willow: round crown with hanging strands.
    parts.add(_c(0, -0.5, 0.5));
    parts.add(_box(0, 0.6, 0.12, 0.45));
    const n = 6;
    for (var i = 0; i < n; i++) {
      final x = -0.5 + i * (1.0 / (n - 1));
      final sway = i.isEven ? 0.08 : -0.08;
      parts.add(_cap(x, -0.3, x + sway, 0.2, 0.07));
      parts.add(_cap(x + sway, 0.2, x, 0.55, 0.07));
    }
    k = 0.05;
  }

  return _Gen(kind!, 'Nature', _u(parts, k));
}

// 5 ------------------------------------------------------------- FLOWER
_Gen _flower(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_flowerKinds);
  const cy = -0.3;
  final parts = <_Sd>[];
  final holes = <_Sd>[];

  if (kind == 'Daisy' || kind == 'Sunflower') {
    final sun = kind == 'Sunflower';
    final n = sun ? r.intIn(12, 16) : r.intIn(8, 12);
    final len = sun ? 0.72 : 0.62;
    final width = sun ? 0.11 : 0.14;
    for (var i = 0; i < n; i++) {
      final a = i * math.pi * 2 / n;
      parts.add(_cap(0, cy, len * math.cos(a), cy + len * math.sin(a), width));
    }
    parts.add(_c(0, cy, sun ? r.range(0.34, 0.4) : r.range(0.2, 0.28)));
    if (sun) holes.add(_c(0, cy, 0.14));
  } else if (kind == 'Tulip') {
    parts.add(_ell(0, -0.4, 0.35, 0.45));
    parts.add(_sym(_poly([-0.38, -0.5, -0.3, -0.98, -0.08, -0.62])));
    parts.add(_poly([-0.1, -0.65, 0, -1.05, 0.1, -0.65]));
  } else if (kind == 'Lotus') {
    parts.add(_poly([-0.22, 0.55, 0, -0.85, 0.22, 0.55]));
    parts.add(_sym(_poly([-0.15, 0.55, -0.5, -0.5, -0.78, 0.1, -0.55, 0.55])));
    parts.add(_sym(_poly([-0.3, 0.6, -0.9, -0.1, -1.0, 0.4, -0.7, 0.6])));
    parts.add(_ell(0, 0.68, 1.0, 0.14));
    return _Gen(kind!, 'Nature', _u(parts, 0.03));
  } else {
    final n = r.intIn(5, 8);
    for (var i = 0; i < n; i++) {
      final a = i * math.pi * 2 / n;
      parts.add(
        _c(0.45 * math.cos(a), cy + 0.45 * math.sin(a), r.range(0.26, 0.32)),
      );
    }
    parts.add(_c(0, cy, r.range(0.2, 0.28)));
  }

  parts.add(_box(0, 0.5, 0.08, 0.55));
  parts.add(_cap(0.05, 0.7, 0.45, 0.45, 0.1));
  if (c > 0.3 || kind == 'Tulip') parts.add(_cap(-0.05, 0.55, -0.45, 0.3, 0.1));

  final body = _u(parts, 0.04);
  return _Gen(
    kind!,
    'Nature',
    d && holes.isNotEmpty ? _sub(body, holes) : body,
  );
}

// 6 ----------------------------------------------------------- BUILDING
_Gen _building(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_buildingKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];

  if (kind == 'House') {
    final bw = r.range(0.6, 0.75);
    final floors = (c > 0.4 && r.chance(0.5)) ? 2 : 1;
    final bodyH = 0.55 * floors + 0.1;
    final top = 0.85 - bodyH;
    parts.add(_box(0, 0.85 - bodyH / 2, bw, bodyH / 2));
    final over = r.range(0.12, 0.22);
    parts.add(
      _poly([-bw - over, top, 0, top - r.range(0.45, 0.6), bw + over, top]),
    );
    if (r.chance(0.6)) parts.add(_box(bw * 0.55, top - 0.28, 0.09, 0.2));
    holes.add(_box(0, 0.6, 0.14, 0.25));
    for (var f = 0; f < floors; f++) {
      holes.add(_sym(_box(-bw * 0.55, top + 0.28 + f * 0.55, 0.1, 0.1)));
    }
  } else if (kind == 'Castle') {
    parts.add(_box(0, 0.3, 0.5, 0.6));
    for (var i = 0; i < 5; i++) {
      parts.add(_box(-0.4 + i * 0.2, -0.38, 0.07, 0.1));
    }
    parts.add(_sym(_box(-0.72, 0.05, 0.2, 0.85)));
    if (r.chance(0.5)) {
      parts.add(_sym(_poly([-0.95, -0.8, -0.72, -1.2, -0.49, -0.8])));
    } else {
      parts.add(_sym(_box(-0.8, -0.88, 0.06, 0.09)));
      parts.add(_sym(_box(-0.64, -0.88, 0.06, 0.09)));
    }
    if (c > 0.4 || r.chance(0.3)) {
      parts.add(_box(0, -0.15, 0.2, 0.75));
      parts.add(_poly([-0.26, -0.9, 0, -1.25, 0.26, -0.9]));
    }
    holes.add(_u([_box(0, 0.72, 0.15, 0.18), _c(0, 0.54, 0.15)]));
    holes.add(_sym(_box(-0.3, 0.15, 0.07, 0.12)));
    holes.add(_sym(_box(-0.72, -0.2, 0.04, 0.12)));
  } else if (kind == 'Lighthouse') {
    parts.add(_poly([-0.35, 0.9, -0.22, -0.5, 0.22, -0.5, 0.35, 0.9]));
    parts.add(_box(0, -0.62, 0.28, 0.14));
    parts.add(_poly([-0.36, -0.74, 0, -1.1, 0.36, -0.74]));
    parts.add(_box(0, -0.5, 0.34, 0.05));
    parts.add(_box(0, 0.95, 0.55, 0.1));
    holes.add(_c(0, -0.62, 0.09));
    holes.add(_box(0, 0.72, 0.1, 0.18));
    holes.add(_c(0, 0.1, 0.06));
  } else if (kind == 'Windmill') {
    parts.add(_poly([-0.35, 0.9, -0.22, -0.2, 0.22, -0.2, 0.35, 0.9]));
    parts.add(_poly([-0.3, -0.2, 0, -0.52, 0.3, -0.2]));
    for (final sx in [-1.0, 1.0]) {
      for (final sy in [-1.0, 1.0]) {
        parts.add(_cap(0, -0.35, 0.7 * sx, -0.35 + 0.7 * sy, 0.1));
      }
    }
    parts.add(_c(0, -0.35, 0.13));
    holes.add(_box(0, 0.72, 0.1, 0.18));
    holes.add(_c(0, 0.2, 0.07));
  } else if (kind == 'Pagoda') {
    for (var i = 0; i < 3; i++) {
      final y0 = 0.85 - i * 0.55;
      final bwid = 0.38 - 0.08 * i;
      final rw = 0.85 - 0.18 * i;
      final rin = 0.4 - 0.08 * i;
      parts.add(_box(0, y0 - 0.2, bwid, 0.22));
      parts.add(
        _poly([-rw, y0 - 0.35, -rin, y0 - 0.55, rin, y0 - 0.55, rw, y0 - 0.35]),
      );
    }
    parts.add(_cap(0, -0.8, 0, -1.1, 0.04));
    holes.add(_box(0, 0.7, 0.1, 0.14));
    holes.add(_c(0, 0.1, 0.07));
    holes.add(_c(0, -0.45, 0.07));
  } else if (kind == 'Church') {
    parts.add(_box(0, 0.45, 0.5, 0.45));
    parts.add(_poly([-0.6, 0.0, 0, -0.35, 0.6, 0.0]));
    parts.add(_box(0, -0.15, 0.2, 0.65));
    parts.add(_poly([-0.26, -0.78, 0, -1.15, 0.26, -0.78]));
    holes.add(_u([_box(0, 0.72, 0.12, 0.15), _c(0, 0.57, 0.12)]));
    holes.add(_sym(_box(-0.33, 0.35, 0.07, 0.14)));
    holes.add(_box(0, -0.4, 0.07, 0.15));
  } else if (kind == 'Tent') {
    parts.add(_poly([-0.95, 0.8, 0, -0.9, 0.95, 0.8]));
    parts.add(_cap(0, -0.9, 0, -1.12, 0.03));
    parts.add(_poly([0, -1.15, 0.3, -1.05, 0, -0.95]));
    holes.add(_poly([-0.22, 0.85, 0, 0.15, 0.22, 0.85]));
  } else {
    // Barn
    parts.add(_box(0, 0.4, 0.7, 0.5));
    parts.add(_poly([-0.78, -0.1, -0.5, -0.55, 0.5, -0.55, 0.78, -0.1]));
    holes.add(_box(0, 0.65, 0.25, 0.25));
    holes.add(_box(0, -0.3, 0.1, 0.1));
  }

  final body = _u(parts);
  return _Gen(kind!, 'Building', d ? _sub(body, holes) : body);
}

// 7 -------------------------------------------------------------- SYMBOL
_Gen _symbol(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_symbolKinds);

  if (kind == 'Star') {
    final n = r.intIn(5, 9);
    final sd = _poly(_starFlat(0, 0.03, 1.0, r.range(0.4, 0.55), n));
    return _Gen(
      n == 5 ? 'Star' : '$n-Point Star',
      'Symbol',
      (d && c > 0.5) ? _sub(sd, [_c(0, 0.03, 0.16)]) : sd,
    );
  }

  if (kind == 'Gear') {
    final n = r.intIn(6, 12);
    final depth = r.range(0.18, 0.28);
    final base = _polar((a) => math.cos(n * a) > -0.15 ? 0.95 : 0.95 - depth);
    final holes = <_Sd>[];
    if (c > 0.45) {
      final spokes = r.intIn(3, 5);
      holes.add((x, y) {
        final rr = math.sqrt(x * x + y * y);
        final a = math.atan2(y, x);
        final inRing = rr > 0.25 && rr < 0.6 && math.cos(spokes * a) > 0.45;
        return inRing ? -1.0 : 1.0;
      });
    } else {
      holes.add(_c(0, 0, r.range(0.2, 0.3)));
    }
    return _Gen('Gear', 'Machine', d ? _sub(base, holes) : base);
  }

  if (kind == 'Sun') {
    final n = r.intIn(8, 14);
    final p = r.range(4.0, 8.0);
    return _Gen(
      'Sun',
      'Symbol',
      _polar(
        (a) =>
            0.5 + 0.46 * math.pow(math.max(0.0, math.cos(n * a)), p).toDouble(),
      ),
    );
  }

  if (kind == 'Rosette') {
    final n = r.intIn(5, 10);
    final amp = r.range(0.12, 0.2);
    final base = _polar((a) => 0.8 + amp * math.cos(n * a));
    final holes = <_Sd>[_c(0, 0, 0.2)];
    if (c > 0.3) {
      for (var i = 0; i < n; i++) {
        final a = i * math.pi * 2 / n;
        holes.add(_c(0.55 * math.cos(a), 0.55 * math.sin(a), 0.07));
      }
    }
    return _Gen('Rosette', 'Symbol', d ? _sub(base, holes) : base);
  }

  if (kind == 'Shield') {
    final base = _int(_box(0, -0.05, 0.8, 0.95, 0.06), _c(0, -0.65, 1.65));
    final holes = <_Sd>[_poly(_starFlat(0, -0.15, 0.38, 0.16, 5))];
    return _Gen('Shield', 'Symbol', d ? _sub(base, holes) : base);
  }

  if (kind == 'Clover') {
    final parts = <_Sd>[_cap(0, 0.2, 0.25, 1.0, 0.08)];
    if (r.chance(0.5)) {
      for (final sx in [-1.0, 1.0]) {
        for (final sy in [-1.0, 1.0]) {
          parts.add(_c(0.38 * sx, 0.38 * sy - 0.1, 0.38));
        }
      }
    } else {
      for (var i = 0; i < 3; i++) {
        final a = -math.pi / 2 + i * math.pi * 2 / 3;
        parts.add(_c(0.42 * math.cos(a), 0.42 * math.sin(a) - 0.1, 0.4));
      }
    }
    return _Gen('Clover', 'Nature', _u(parts, 0.03));
  }

  if (kind == 'Cloud') {
    final parts = <_Sd>[
      _c(-0.5, 0.15, r.range(0.34, 0.4)),
      _c(0.0, -0.15, r.range(0.46, 0.52)),
      _c(0.5, 0.1, r.range(0.38, 0.44)),
      _box(0, 0.32, 0.85, 0.22, 0.1),
    ];
    return _Gen('Cloud', 'Nature', _u(parts, 0.05));
  }

  if (kind == 'Diamond') {
    final base = _poly([
      0,
      -1.0,
      r.range(0.65, 0.75),
      0,
      0,
      1.0,
      -r.range(0.65, 0.75),
      0,
    ]);
    return _Gen('Diamond', 'Symbol', d ? _sub(base, [_c(0, 0, 0.18)]) : base);
  }

  if (kind == 'Ring') {
    final band = _sub(_c(0, 0.2, 0.75), [_c(0, 0.2, 0.48)]);
    final gem = _poly([
      -0.2,
      -0.95,
      0.2,
      -0.95,
      0.35,
      -0.7,
      0,
      -0.45,
      -0.35,
      -0.7,
    ]);
    return _Gen('Ring', 'Object', _u([band, gem]));
  }

  if (kind == 'Badge') {
    final base = _poly([
      -0.8,
      -0.6,
      0,
      -1.0,
      0.8,
      -0.6,
      0.8,
      0.3,
      0,
      1.0,
      -0.8,
      0.3,
    ]);
    final holes = <_Sd>[_poly(_starFlat(0, -0.1, 0.4, 0.17, 5))];
    return _Gen('Badge', 'Symbol', d ? _sub(base, holes) : base);
  }

  if (kind == 'Hexagon') {
    final base = _poly(_regularFlat(0.95, 6));
    final holes = <_Sd>[_poly(_regularFlat(0.42, 6))];
    return _Gen('Hexagon', 'Symbol', d ? _sub(base, holes) : base);
  }

  if (kind == 'Sparkle') {
    return _Gen(
      'Sparkle',
      'Symbol',
      _poly(_starFlat(0, 0, 1.0, r.range(0.28, 0.34), 4)),
    );
  }

  return _Gen(
    'Cross',
    'Symbol',
    _u([_box(0, 0, 0.3, 0.95, 0.12), _box(0, 0, 0.95, 0.3, 0.12)], 0.04),
  );
}

// 8 ---------------------------------------------------------------- FISH
_Gen _fish(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_fishKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];
  var k = 0.03;

  if (kind == 'Fish') {
    parts.add(_ell(-0.1, 0, r.range(0.72, 0.85), r.range(0.38, 0.5)));
    if (r.chance(0.5)) {
      parts.add(_poly([0.5, 0, 1.0, -0.45, 0.85, 0, 1.0, 0.45]));
    } else {
      parts.add(_poly([0.55, 0, 1.0, -0.4, 1.0, 0.4]));
    }
    parts.add(_poly([-0.5, -0.3, -0.1, -0.75, 0.2, -0.3]));
    parts.add(_poly([-0.2, 0.35, 0, 0.65, 0.2, 0.35]));
    holes.add(_c(-0.5, -0.1, 0.07));
  } else if (kind == 'Shark') {
    parts.add(_ell(-0.05, 0, 0.95, 0.34));
    parts.add(_poly([-1.05, 0.05, -0.6, -0.3, -0.6, 0.3]));
    parts.add(_poly([-0.2, -0.28, 0.05, -0.85, 0.3, -0.25]));
    parts.add(_poly([0.75, 0, 1.1, -0.5, 0.95, 0, 1.1, 0.5]));
    parts.add(_poly([-0.3, 0.25, -0.1, 0.65, 0.15, 0.25]));
    holes.add(_c(-0.7, -0.08, 0.05));
  } else if (kind == 'Whale') {
    parts.add(_ell(-0.1, 0.2, 0.85, 0.55));
    parts.add(_cap(0.65, 0.2, 0.95, -0.25, 0.14));
    parts.add(_poly([0.95, -0.25, 0.7, -0.6, 0.85, -0.2]));
    parts.add(_poly([0.95, -0.25, 1.15, -0.65, 1.1, -0.2]));
    parts.add(_cap(-0.3, -0.3, -0.3, -0.7, 0.05));
    parts.add(_cap(-0.3, -0.7, -0.5, -0.95, 0.05));
    parts.add(_cap(-0.3, -0.7, -0.1, -0.95, 0.05));
    holes.add(_c(-0.7, 0.05, 0.06));
  } else if (kind == 'Dolphin') {
    parts.add(_cap(-0.6, 0.3, 0.4, -0.05, 0.25));
    parts.add(_cap(-1.0, 0.35, -0.65, 0.3, 0.1));
    parts.add(_poly([-0.1, -0.05, 0.0, -0.55, 0.25, -0.1]));
    parts.add(_cap(0.4, -0.05, 0.8, -0.4, 0.12));
    parts.add(_poly([0.8, -0.4, 0.55, -0.65, 0.7, -0.35]));
    parts.add(_poly([0.8, -0.4, 1.05, -0.65, 0.95, -0.35]));
    parts.add(_poly([-0.3, 0.3, -0.2, 0.7, 0.0, 0.25]));
    holes.add(_c(-0.7, 0.22, 0.05));
  } else if (kind == 'Octopus') {
    parts.add(_ell(0, -0.35, 0.55, 0.55));
    for (var i = 0; i < 6; i++) {
      final x = -0.5 + i * 0.2;
      final bend = i.isEven ? 0.1 : -0.1;
      parts.add(_cap(x, 0.0, x * 1.25, 0.5, 0.09));
      parts.add(_cap(x * 1.25, 0.5, x * 1.15 + bend, 0.9, 0.09));
    }
    holes.add(_sym(_c(-0.2, -0.4, 0.09)));
    k = 0.04;
  } else if (kind == 'Crab') {
    parts.add(_ell(0, 0.15, 0.6, 0.38));
    parts.add(_sym(_cap(-0.55, 0.0, -0.85, -0.4, 0.07)));
    parts.add(_sym(_c(-0.85, -0.6, 0.24)));
    for (var i = 0; i < 3; i++) {
      parts.add(_sym(_cap(-0.4, 0.25 + 0.1 * i, -0.95, 0.45 + 0.2 * i, 0.06)));
    }
    parts.add(_sym(_cap(-0.2, -0.15, -0.2, -0.4, 0.04)));
    parts.add(_sym(_c(-0.2, -0.45, 0.07)));
    holes.add(_sym(_c(-0.85, -0.6, 0.07)));
  } else if (kind == 'Starfish') {
    parts.add(_poly(_starFlat(0, 0.03, 1.0, r.range(0.42, 0.5), 5)));
    holes.add(_c(0, 0.03, 0.1));
  } else {
    // Jellyfish
    parts.add(_int(_c(0, -0.2, 0.7), _box(0, -0.7, 2.0, 0.5)));
    parts.add(_ell(0, -0.17, 0.7, 0.12));
    for (var i = 0; i < 5; i++) {
      final x = -0.45 + i * 0.225;
      final sway = i.isEven ? 0.1 : -0.1;
      parts.add(_cap(x, -0.1, x + sway, 0.4, 0.07));
      parts.add(_cap(x + sway, 0.4, x - sway * 0.5, 0.95, 0.07));
    }
    holes.add(_sym(_c(-0.22, -0.5, 0.07)));
  }

  final body = _u(parts, k);
  return _Gen(kind!, 'Animal', d ? _sub(body, holes) : body);
}

// 9 ----------------------------------------------------------------- BUG
_Gen _bug(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_bugKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];
  var name = kind;

  if (kind == 'Beetle') {
    parts.add(_ell(0, 0.15, 0.55, 0.68));
    parts.add(_c(0, -0.68, 0.25));
    for (var i = 0; i < 3; i++) {
      final y = -0.05 + i * 0.35;
      parts.add(_sym(_cap(-0.45, y, -0.95, y + (i - 1) * 0.18, 0.07)));
    }
    parts.add(_sym(_cap(-0.1, -0.85, -0.3, -1.1, 0.05)));
    if (r.chance(0.5)) {
      name = 'Ladybug';
      holes.add(_sym(_c(-0.2, 0.0, 0.09)));
      holes.add(_sym(_c(-0.22, 0.4, 0.08)));
    }
  } else if (kind == 'Ant') {
    parts.add(_c(0, -0.8, 0.2));
    parts.add(_ell(0, -0.3, 0.2, 0.25));
    parts.add(_ell(0, 0.45, 0.3, 0.45));
    for (var i = 0; i < 3; i++) {
      parts.add(_sym(_cap(-0.15, -0.3, -0.9, -0.6 + i * 0.45, 0.06)));
    }
    parts.add(_sym(_cap(-0.08, -0.95, -0.3, -1.1, 0.05)));
  } else if (kind == 'Spider') {
    parts.add(_c(0, 0.2, 0.35));
    parts.add(_c(0, -0.2, 0.22));
    final pairs = r.intIn(3, 4);
    for (var i = 0; i < pairs; i++) {
      final base = -0.25 + i * 0.18;
      final footY = 0.05 + i * (0.84 / (pairs - 1));
      parts.add(_sym(_cap(-0.15, base, -0.65, base - 0.35, 0.07)));
      parts.add(_sym(_cap(-0.65, base - 0.35, -1.0, footY, 0.07)));
    }
    holes.add(_sym(_c(-0.08, -0.24, 0.04)));
  } else if (kind == 'Bee') {
    parts.add(_ell(0, 0.2, 0.4, 0.55));
    parts.add(_c(0, -0.5, 0.25));
    parts.add(_sym(_ell(-0.55, -0.1, 0.32, 0.18)));
    parts.add(_poly([-0.1, 0.7, 0, 0.95, 0.1, 0.7]));
    parts.add(_sym(_cap(-0.1, -0.7, -0.25, -0.95, 0.04)));
    holes.add(_box(0, 0.1, 0.28, 0.05));
    holes.add(_box(0, 0.38, 0.26, 0.05));
  } else if (kind == 'Snail') {
    parts.add(_c(0.2, 0.0, 0.5));
    parts.add(_cap(-0.9, 0.65, 0.7, 0.65, 0.18));
    parts.add(_cap(-0.85, 0.6, -0.9, 0.0, 0.15));
    parts.add(_cap(-0.9, 0.0, -1.0, -0.4, 0.04));
    parts.add(_cap(-0.9, 0.0, -0.7, -0.4, 0.04));
    parts.add(_c(-1.0, -0.42, 0.07));
    parts.add(_c(-0.7, -0.42, 0.07));
    holes.add(_c(0.2, 0.0, 0.12));
  } else {
    // Caterpillar
    for (var i = 0; i < 4; i++) {
      final x = -0.8 + 0.4 * i;
      final y = 0.5 - 0.5 * math.sin(i * math.pi / 4);
      parts.add(_c(x, y, 0.26));
      parts.add(_cap(x, y + 0.2, x, 0.85, 0.05));
    }
    parts.add(_c(0.8, 0.5, 0.3));
    parts.add(_cap(0.8, 0.8, 0.8, 0.9, 0.05));
    parts.add(_cap(0.75, 0.25, 0.7, -0.15, 0.04));
    holes.add(_c(0.88, 0.45, 0.05));
  }

  final body = _u(parts, 0.02);
  return _Gen(
    name!,
    'Animal',
    d && holes.isNotEmpty ? _sub(body, holes) : body,
  );
}

// 10 --------------------------------------------------------------- BIRD
_Gen _bird(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_birdKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];
  var k = 0.04;

  if (kind == 'Bird') {
    parts.addAll([
      _ell(0.05, 0.35, 0.75, 0.5),
      _c(-0.5, -0.3, r.range(0.3, 0.38)),
      _cap(-0.4, -0.05, -0.3, 0.3, 0.28),
      _poly([-0.78, -0.38, -1.1, -0.25, -0.78, -0.12]),
      _cap(-0.05, 0.8, -0.05, 1.05, 0.06),
      _cap(0.25, 0.8, 0.25, 1.05, 0.06),
    ]);
    final feathers = r.intIn(1, 3);
    for (var i = 0; i < feathers; i++) {
      final ty = -0.25 + 0.3 * i;
      parts.add(_poly([0.55, 0.15, 1.05, ty - 0.1, 1.05, ty + 0.1]));
    }
    if (r.chance(0.4 + 0.4 * c)) {
      final n = r.intIn(1, 3);
      for (var i = 0; i < n; i++) {
        parts.add(
          _cap(-0.5 + (i - 1) * 0.12, -0.6, -0.45 + (i - 1) * 0.2, -0.95, 0.05),
        );
      }
    }
    holes.add(_c(-0.58, -0.36, 0.06));
  } else if (kind == 'Penguin') {
    parts.add(_ell(0, 0.15, 0.55, 0.8));
    parts.add(_c(-0.05, -0.6, 0.3));
    parts.add(_poly([-0.3, -0.65, -0.68, -0.55, -0.3, -0.48]));
    parts.add(_cap(0.45, -0.1, 0.85, 0.35, 0.1));
    parts.add(_sym(_ell(-0.2, 0.95, 0.2, 0.08)));
    holes.add(_c(-0.2, -0.64, 0.05));
    holes.add(_ell(-0.05, 0.3, 0.3, 0.45));
    k = 0.08;
  } else if (kind == 'Swan') {
    parts.add(_ell(0.1, 0.5, 0.75, 0.4));
    parts.add(_cap(-0.4, 0.35, -0.7, -0.2, 0.13));
    parts.add(_cap(-0.7, -0.2, -0.55, -0.7, 0.12));
    parts.add(_c(-0.5, -0.75, 0.17));
    parts.add(_poly([-0.62, -0.8, -0.95, -0.7, -0.62, -0.65]));
    parts.add(_poly([0.75, 0.35, 1.1, 0.1, 0.8, 0.6]));
    holes.add(_c(-0.52, -0.78, 0.04));
  } else if (kind == 'Chicken') {
    parts.add(_ell(0.1, 0.35, 0.7, 0.5));
    parts.add(_c(-0.5, -0.3, 0.3));
    parts.add(_cap(-0.4, -0.05, -0.3, 0.3, 0.28));
    parts.add(_c(-0.6, -0.65, 0.1));
    parts.add(_c(-0.48, -0.7, 0.1));
    parts.add(_c(-0.36, -0.65, 0.1));
    parts.add(_c(-0.75, -0.1, 0.09));
    parts.add(_poly([-0.78, -0.35, -1.05, -0.25, -0.78, -0.15]));
    parts.add(_poly([0.6, 0.2, 1.0, -0.4, 0.85, 0.1]));
    parts.add(_poly([0.6, 0.2, 1.05, -0.1, 0.9, 0.35]));
    parts.add(_cap(-0.05, 0.8, -0.05, 1.05, 0.06));
    parts.add(_cap(0.25, 0.8, 0.25, 1.05, 0.06));
    holes.add(_c(-0.58, -0.36, 0.05));
  } else {
    // Flamingo
    parts.add(_ell(0.1, 0.0, 0.55, 0.35));
    parts.add(_cap(-0.4, -0.1, -0.75, -0.4, 0.09));
    parts.add(_cap(-0.75, -0.4, -0.5, -0.75, 0.09));
    parts.add(_c(-0.45, -0.85, 0.12));
    parts.add(_poly([-0.56, -0.9, -0.85, -0.78, -0.56, -0.74]));
    parts.add(_poly([0.6, -0.1, 1.0, -0.2, 0.6, 0.15]));
    parts.add(_cap(0.05, 0.3, 0.05, 1.1, 0.05));
    parts.add(_cap(0.25, 0.3, 0.15, 0.7, 0.05));
    parts.add(_cap(0.15, 0.7, 0.35, 0.72, 0.05));
    holes.add(_c(-0.47, -0.87, 0.035));
  }

  final body = _u(parts, k);
  return _Gen(
    kind!,
    'Animal',
    d && holes.isNotEmpty ? _sub(body, holes) : body,
  );
}

// 11 ------------------------------------------------------------- OBJECT
_Gen _object(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_objectKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];
  var k = 0.0;

  if (kind == 'Potion') {
    if (r.chance(0.5)) {
      parts.add(_c(0, 0.4, 0.58));
      holes.add(_c(-0.2, 0.45, 0.08));
      holes.add(_c(0.15, 0.25, 0.06));
    } else {
      parts.add(_poly([-0.7, 0.9, -0.18, -0.4, 0.18, -0.4, 0.7, 0.9]));
      holes.add(_c(0, 0.5, 0.08));
    }
    parts.add(_box(0, -0.35, 0.17, 0.45));
    parts.add(_box(0, -0.85, 0.27, 0.07));
    parts.add(_box(0, -0.98, 0.19, 0.08));
  } else if (kind == 'Trophy') {
    parts.add(_int(_ell(0, -0.3, 0.55, 0.75), _box(0, -0.8, 2.0, 0.7)));
    parts.add(
      _sym(
        _int(
          _sub(_c(-0.62, -0.5, 0.3), [_c(-0.62, -0.5, 0.15)]),
          _box(-1.0, -0.5, 0.55, 1.0),
        ),
      ),
    );
    parts.add(_box(0, 0.15, 0.09, 0.3));
    parts.add(_box(0, 0.58, 0.38, 0.12, 0.04));
    parts.add(_box(0, 0.8, 0.5, 0.1, 0.04));
    holes.add(_poly(_starFlat(0, -0.4, 0.22, 0.1, 5)));
  } else if (kind == 'Sword') {
    final bw = r.range(0.1, 0.16);
    parts.add(_poly([0, -1.15, bw, -0.95, bw, 0.2, -bw, 0.2, -bw, -0.95]));
    parts.add(_box(0, 0.28, r.range(0.3, 0.4), 0.07, 0.03));
    parts.add(_box(0, 0.6, 0.07, 0.25));
    parts.add(_c(0, 0.9, 0.12));
  } else if (kind == 'Key') {
    parts.add(_c(-0.62, 0, 0.4));
    holes.add(_c(-0.62, 0, 0.16));
    parts.add(_box(0.28, 0, 0.7, 0.09));
    final teeth = r.intIn(2, 3);
    for (var i = 0; i < teeth; i++) {
      parts.add(_box(0.9 - i * 0.22, 0.17, 0.07, 0.17));
    }
  } else if (kind == 'Lamp') {
    parts.add(_poly([-0.4, -0.9, 0.4, -0.9, 0.75, -0.2, -0.75, -0.2]));
    parts.add(_box(0, 0.35, 0.07, 0.5));
    parts.add(_ell(0, 0.9, 0.45, 0.1));
    holes.add(_c(0, -0.55, 0.1));
  } else if (kind == 'Hammer') {
    parts.add(_box(0, -0.6, 0.55, 0.25, 0.04));
    parts.add(_box(0, 0.3, 0.1, 0.8));
    parts.add(_poly([0.55, -0.85, 0.95, -0.7, 0.55, -0.35]));
    holes.add(_c(0, -0.6, 0.08));
  } else if (kind == 'Book') {
    parts.add(
      _poly([
        0,
        -0.5,
        -0.55,
        -0.75,
        -1.0,
        -0.6,
        -1.0,
        0.55,
        -0.55,
        0.7,
        0,
        0.85,
      ]),
    );
    parts.add(
      _poly([0, -0.5, 0.55, -0.75, 1.0, -0.6, 1.0, 0.55, 0.55, 0.7, 0, 0.85]),
    );
    holes.add(_cap(0, -0.3, 0, 0.65, 0.025));
  } else if (kind == 'Guitar') {
    parts.add(_c(0, 0.5, 0.45));
    parts.add(_c(0, 0.0, 0.33));
    parts.add(_box(0, -0.62, 0.08, 0.5));
    parts.add(_box(0, -1.12, 0.13, 0.1));
    holes.add(_c(0, 0.3, 0.14));
    k = 0.1;
  } else if (kind == 'Hourglass') {
    parts.add(_poly([-0.6, -0.9, 0.6, -0.9, 0.0, 0.0]));
    parts.add(_poly([-0.6, 0.9, 0.6, 0.9, 0.0, 0.0]));
    parts.add(_box(0, 0, 0.06, 0.1));
    parts.add(_box(0, -0.95, 0.7, 0.07));
    parts.add(_box(0, 0.95, 0.7, 0.07));
  } else if (kind == 'Candle') {
    parts.add(_box(0, 0.4, 0.28, 0.55));
    parts.add(_poly([0, -1.1, 0.18, -0.6, 0, -0.4, -0.18, -0.6]));
    parts.add(_c(0, -0.55, 0.18));
    parts.add(_cap(0, -0.2, 0, -0.4, 0.04));
    parts.add(_ell(0, 0.95, 0.5, 0.1));
    holes.add(_c(0.1, 0.3, 0.06));
  } else if (kind == 'Teapot') {
    parts.add(_c(0, 0.2, 0.55));
    parts.add(_c(0, -0.4, 0.12));
    parts.add(_box(0, -0.3, 0.2, 0.07));
    parts.add(_cap(0.45, 0.2, 0.95, -0.35, 0.1));
    parts.add(_sub(_c(-0.6, 0.15, 0.35), [_c(-0.6, 0.15, 0.2)]));
  } else if (kind == 'Kite') {
    parts.add(_poly([0, -1.0, 0.6, -0.1, 0, 0.65, -0.6, -0.1]));
    parts.add(_cap(0, 0.65, 0.15, 0.9, 0.06));
    parts.add(_cap(0.15, 0.9, -0.1, 1.15, 0.06));
    parts.add(_c(0.15, 0.9, 0.12));
    parts.add(_c(-0.1, 1.15, 0.1));
  } else {
    // Balloon
    parts.add(_ell(0, -0.35, 0.55, 0.7));
    parts.add(_poly([-0.12, 0.5, 0.12, 0.5, 0, 0.33]));
    parts.add(_cap(0, 0.5, 0.15, 0.75, 0.05));
    parts.add(_cap(0.15, 0.75, -0.1, 1.0, 0.05));
    holes.add(_ell(-0.25, -0.6, 0.08, 0.14));
  }

  final body = _u(parts, k);
  return _Gen(kind!, 'Object', d ? _sub(body, holes) : body);
}

// 12 ------------------------------------------------------------- BEAST
_Gen _beast(_R r, double c, bool d, [String? forced]) {
  final kind = forced ?? r.pick(_beastKinds);
  final parts = <_Sd>[];
  final holes = <_Sd>[];

  if (kind == 'Elephant') {
    parts.add(_ell(0.15, 0.1, 0.65, 0.5));
    parts.add(_c(-0.55, -0.05, 0.4));
    parts.add(_ell(-0.25, -0.35, 0.25, 0.25));
    parts.add(_cap(-0.8, 0.1, -0.95, 0.5, 0.13));
    parts.add(_cap(-0.95, 0.5, -0.8, 0.85, 0.1));
    parts.add(_box(-0.3, 0.7, 0.14, 0.3));
    parts.add(_box(0.55, 0.7, 0.14, 0.3));
    parts.add(_cap(0.8, 0.0, 0.95, 0.5, 0.05));
    holes.add(_c(-0.6, -0.12, 0.05));
  } else if (kind == 'Dino') {
    parts.add(_ell(0.1, 0.1, 0.55, 0.42));
    parts.add(_cap(-0.35, -0.05, -0.6, -0.45, 0.2));
    parts.add(_ell(-0.72, -0.5, 0.32, 0.2));
    parts.add(_poly([0.55, -0.1, 1.1, 0.45, 0.5, 0.3]));
    parts.add(_box(0.0, 0.7, 0.14, 0.3));
    parts.add(_box(-0.05, 0.98, 0.22, 0.07));
    parts.add(_box(0.35, 0.7, 0.12, 0.3));
    parts.add(_box(0.3, 0.98, 0.2, 0.07));
    parts.add(_cap(-0.4, 0.2, -0.6, 0.35, 0.06));
    for (final x in [-0.15, 0.05, 0.25, 0.45]) {
      parts.add(_poly([x - 0.1, -0.25, x, -0.55, x + 0.1, -0.25]));
    }
    holes.add(_c(-0.82, -0.55, 0.05));
  } else if (kind == 'Cow') {
    parts.add(_box(0.1, 0.1, 0.65, 0.35, 0.1));
    parts.add(_ell(-0.8, 0.0, 0.27, 0.3));
    parts.add(_cap(-0.55, 0.0, -0.7, 0.0, 0.22));
    parts.add(_cap(-0.9, -0.28, -0.95, -0.5, 0.04));
    parts.add(_cap(-0.72, -0.28, -0.68, -0.5, 0.04));
    for (final x in [-0.45, -0.25, 0.45, 0.65]) {
      parts.add(_box(x, 0.75, 0.08, 0.3));
    }
    parts.add(_cap(0.75, -0.1, 0.9, 0.5, 0.04));
    parts.add(_c(0.2, 0.5, 0.12));
    holes.add(_c(0.0, 0.0, 0.14));
    holes.add(_c(0.4, 0.15, 0.1));
    holes.add(_c(-0.85, -0.05, 0.04));
  } else if (kind == 'Giraffe') {
    parts.add(_ell(0.1, 0.3, 0.5, 0.32));
    parts.add(_cap(-0.3, 0.15, -0.6, -0.7, 0.14));
    parts.add(_c(-0.62, -0.85, 0.16));
    parts.add(_ell(-0.8, -0.8, 0.16, 0.1));
    parts.add(_cap(-0.6, -1.0, -0.6, -1.15, 0.04));
    for (final x in [-0.25, -0.05, 0.35, 0.55]) {
      parts.add(_cap(x, 0.5, x, 1.05, 0.06));
    }
    parts.add(_cap(0.6, 0.2, 0.75, 0.6, 0.04));
    holes.add(_c(0.1, 0.3, 0.09));
    holes.add(_c(0.35, 0.35, 0.07));
    holes.add(_c(-0.45, -0.2, 0.05));
  } else if (kind == 'Horse') {
    parts.add(_ell(0.1, 0.2, 0.6, 0.35));
    parts.add(_cap(-0.4, 0.0, -0.7, -0.55, 0.17));
    parts.add(_cap(-0.65, -0.7, -0.95, -0.45, 0.14));
    parts.add(_poly([-0.62, -0.85, -0.55, -1.05, -0.5, -0.82]));
    for (final x in [-0.35, -0.15, 0.5, 0.7]) {
      parts.add(_cap(x, 0.45, x, 1.05, 0.07));
    }
    parts.add(_poly([0.65, 0.05, 1.05, 0.5, 0.55, 0.3]));
    holes.add(_c(-0.75, -0.65, 0.04));
  } else {
    // Dragon
    parts.add(_ell(0, 0.25, 0.55, 0.4));
    parts.add(_cap(-0.35, 0.05, -0.6, -0.4, 0.15));
    parts.add(_cap(-0.6, -0.5, -0.95, -0.45, 0.15));
    parts.add(_cap(-0.7, -0.6, -0.55, -0.9, 0.05));
    parts.add(_cap(-0.85, -0.6, -0.8, -0.85, 0.05));
    parts.add(
      _poly([
        0.05,
        -0.05,
        0.25,
        -0.95,
        0.45,
        -0.55,
        0.65,
        -0.9,
        0.8,
        -0.45,
        0.95,
        -0.7,
        0.9,
        0.0,
        //
      ]),
    );
    parts.add(_cap(0.45, 0.35, 0.85, 0.65, 0.13));
    parts.add(_cap(0.85, 0.65, 1.05, 0.4, 0.08));
    parts.add(_box(-0.25, 0.75, 0.12, 0.25));
    parts.add(_box(0.25, 0.75, 0.12, 0.25));
    holes.add(_c(-0.78, -0.55, 0.045));
  }

  final body = _u(parts, 0.03);
  return _Gen(kind!, 'Animal', d ? _sub(body, holes) : body);
}

// ----------------------------------------------------------------------------
// Public result
// ----------------------------------------------------------------------------

class GeneratedShape {
  final String name;
  final String category;
  final String world;
  final ShapeFn shape;

  /// True when every generated candidate failed validation and a curated
  /// shape was used instead (should be very rare).
  final bool fromFallback;

  const GeneratedShape({
    required this.name,
    required this.category,
    required this.world,
    required this.shape,
    this.fromFallback = false,
  });
}

// ----------------------------------------------------------------------------
// Generator
// ----------------------------------------------------------------------------

class ShapeGenerator {
  // Validation limits (tune these if you see odd shapes or too many retries).
  static const double extent = 1.3;
  static const int attempts = 10;
  static const double minAspect = 0.33; // width / height
  static const double maxAspect = 2.7;
  static const double minFill = 0.22; // silhouette area / bounding box area
  static const double maxFill = 0.90;
  static const double minSolid = 0.40; // share of cells that are not thin

  static const int levelsPerWorld = 25;

  static const List<String> _worldNames = [
    'Critters',
    'Machines',
    'Garden',
    'Kingdom',
    'Deep Sea',
  ];

  // Family indexes: 0 face, 1 rocket, 2 vehicle, 3 boat, 4 tree, 5 flower,
  // 6 building, 7 symbol, 8 fish, 9 bug, 10 bird, 11 object, 12 beast.
  static const List<List<int>> _worldFamilies = [
    [0, 9, 10, 8, 12], // Critters
    [1, 2, 3, 7, 11], // Machines
    [4, 5, 9, 6, 10], // Garden
    [6, 11, 0, 7, 12], // Kingdom
    [8, 3, 7, 11], // Deep Sea
  ];

  static final List<_GenFn> _families = [
    _face,
    _rocket,
    _vehicle,
    _boat,
    _tree,
    _flower,
    _building,
    _symbol,
    _fish,
    _bug,
    _bird,
    _object,
    _beast,
  ];

  // Kinds per family (same order as _families).
  static const List<List<String>> _kinds = [
    _faceKinds,
    _rocketKinds,
    _vehicleKinds,
    _boatKinds,
    _treeKinds,
    _flowerKinds,
    _buildingKinds,
    _symbolKinds,
    _fishKinds,
    _bugKinds,
    _birdKinds,
    _objectKinds,
    _beastKinds,
  ];

  static final Map<int, GeneratedShape> _cache = {};

  static void clearCache() => _cache.clear();

  static String worldName(int level) {
    final w = ((math.max(1, level) - 1) ~/ levelsPerWorld) % _worldNames.length;
    return _worldNames[w];
  }

  /// Unlimited: any level number gives the same shape every time.
  static GeneratedShape forLevel(int level) {
    final l = math.max(1, level);
    final cached = _cache[l];
    if (cached != null) return cached;

    final result = _build(l);

    if (_cache.length >= 128) _cache.remove(_cache.keys.first);
    _cache[l] = result;

    return result;
  }

  static GeneratedShape _build(int l) {
    final complexity = (math.max(0, l - ShapeLibrary.count) / 300.0)
        .clamp(0.0, 1.0)
        .toDouble();
    final detail = l >= ShapeLibrary.detailFromLevel;

    final worldRaw = (l - 1) ~/ levelsPerWorld;
    final world = _worldNames[worldRaw % _worldNames.length];
    final slot = _slotFor(l, worldRaw);

    for (var attempt = 0; attempt < attempts; attempt++) {
      // First 6 tries build the chosen kind; after that other families are
      // tried (random kind) so a level never gets stuck.
      final sameKind = attempt < 6;
      final index = sameKind ? slot.$1 : (slot.$1 + attempt) % _families.length;
      final String? forced = sameKind ? slot.$2 : null;

      final rng = _R(l * 104729 + attempt * 7919 + 13);
      final gen = _families[index](rng, complexity, detail, forced);

      final base = _asShape(gen.sd);
      final flip = rng.chance(0.5);
      final ShapeFn shape = flip ? (x, y) => base(-x, y) : base;

      if (_isGood(shape)) {
        return GeneratedShape(
          name: gen.name,
          category: gen.category,
          world: world,
          shape: shape,
        );
      }
    }

    // Safety net: a hand-made shape from the curated library.
    final entry = ShapeLibrary.all[l % ShapeLibrary.all.length];
    return GeneratedShape(
      name: entry.name,
      category: entry.category,
      world: world,
      shape: entry.build(detail),
      fromFallback: true,
    );
  }

  // --------------------------------------------------------------------------
  // No-repeat selection
  // --------------------------------------------------------------------------

  /// All (family, kind) pairs of a world, minus kinds the curated library
  /// already shows (so level 37 can never repeat level 29's rocket).
  static List<(int, String)> _pool(int worldRaw) {
    final used = ShapeLibrary.all.map((e) => e.name).toSet();
    return [
      for (final f in _worldFamilies[worldRaw % _worldFamilies.length])
        for (final k in _kinds[f])
          if (!used.contains(k)) (f, k),
    ];
  }

  /// Shuffled deck: every kind appears once per round, and the same family
  /// never comes twice in a row. Deterministic, no state needed.
  static List<(int, String)> _deck(int worldRaw, int round) {
    final order = _pool(worldRaw)
      ..shuffle(math.Random(worldRaw * 7919 + round * 104729 + 17));
    final prev = round > 0 ? _deck(worldRaw, round - 1).last : null;

    for (var i = 0; i < order.length; i++) {
      final before = i == 0 ? prev : order[i - 1];
      if (before == null || order[i].$1 != before.$1) continue;
      for (var j = i + 1; j < order.length; j++) {
        if (order[j].$1 != before.$1) {
          final t = order[i];
          order[i] = order[j];
          order[j] = t;
          break;
        }
      }
    }
    return order;
  }

  static (int, String) _slotFor(int l, int worldRaw) {
    final size = _pool(worldRaw).length;
    final pos = (l - 1) % levelsPerWorld;
    return _deck(worldRaw, pos ~/ size)[pos % size];
  }

  // --------------------------------------------------------------------------
  // Validation
  // --------------------------------------------------------------------------

  /// Raster check: is this silhouette good enough to play and to recognise?
  static bool _isGood(ShapeFn f) {
    const n = 56;
    const step = extent * 2 / n;

    final cells = List<bool>.filled(n * n, false);
    var hits = 0;
    var minX = n, maxX = -1, minY = n, maxY = -1;

    for (var y = 0; y < n; y++) {
      final py = -extent + (y + 0.5) * step;
      for (var x = 0; x < n; x++) {
        if (!f(-extent + (x + 0.5) * step, py)) continue;
        cells[y * n + x] = true;
        hits++;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }

    // Too small, or cut off by the sampling window.
    if (hits < 150) return false;
    if (minX == 0 || minY == 0 || maxX == n - 1 || maxY == n - 1) return false;

    final w = maxX - minX + 1;
    final h = maxY - minY + 1;

    final aspect = w / h;
    if (aspect < minAspect || aspect > maxAspect) return false;

    final fill = hits / (w * h);
    if (fill < minFill || fill > maxFill) return false;

    bool at(int x, int y) =>
        x >= 0 && x < n && y >= 0 && y < n && cells[y * n + x];

    // Thin parts: cells whose four neighbours are all filled.
    var solid = 0;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (cells[y * n + x] &&
            at(x - 1, y) &&
            at(x + 1, y) &&
            at(x, y - 1) &&
            at(x, y + 1)) {
          solid++;
        }
      }
    }
    if (solid / hits < minSolid) return false;

    // One connected piece (8 neighbours, same rule as LevelDesign.toGrid).
    final start = cells.indexOf(true);
    final seen = List<bool>.filled(n * n, false);
    final queue = <int>[start];
    seen[start] = true;
    var head = 0;

    while (head < queue.length) {
      final cur = queue[head++];
      final cx = cur % n, cy = cur ~/ n;

      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          final nx = cx + dx, ny = cy + dy;
          if (!at(nx, ny)) continue;
          final id = ny * n + nx;
          if (seen[id]) continue;
          seen[id] = true;
          queue.add(id);
        }
      }
    }

    return queue.length >= hits * 0.985;
  }
}
