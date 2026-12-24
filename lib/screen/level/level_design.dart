import 'dart:math' as math;

import 'package:arrow/screen/level/shape_library.dart';

// =============================================================================
// LEVEL GRID
// =============================================================================

class LevelGrid {
  final int cols;
  final int rows;
  final Set<int> allowed;

  const LevelGrid(this.cols, this.rows, this.allowed);

  bool contains(int x, int y) =>
      x >= 0 &&
          x < cols &&
          y >= 0 &&
          y < rows &&
          allowed.contains(y * cols + x);

  int get cellCount => allowed.length;
}

// =============================================================================
// SHAPE HELPERS
// =============================================================================

typedef ShapeFn = bool Function(double x, double y);

// Must match GameController.boardAspect. Used to size a board from a design.
const double _boardAspect = 0.82;

String _repeat(String value, int count) =>
    count <= 0 ? '' : List.filled(count, value).join();
// =============================================================================
// LEVEL DESIGN
// =============================================================================

class LevelDesign {
  final String name;
  final String category;
  final int preferredLongSide;

  final ShapeFn _shape;
  final double _minX;
  final double _maxX;
  final double _minY;
  final double _maxY;
  final bool _crisp;

  const LevelDesign._(
      this.name,
      this.category,
      this.preferredLongSide,
      this._shape,
      this._minX,
      this._maxX,
      this._minY,
      this._maxY,
      this._crisp,
      );

  /// Builds a design from a shape function.
  ///
  /// When [targetCells] is given, the board size is NOT taken from
  /// [preferredLongSide]. It is calculated from the real silhouette: its
  /// filled area (holes included), its width and height. That way a thin or
  /// wide design gets a bigger board than a solid one, so every design ends up
  /// with about [targetCells] playable cells. The result is limited to
  /// [minSide]..[maxSide].
  factory LevelDesign.shape(
      String name,
      String category,
      ShapeFn shape, {
        int preferredLongSide = 24,
        double extent = 1.3,
        int? targetCells,
        int minSide = 6,
        int maxSide = 66,
      }) {
    const samples = 180;
    final step = extent * 2 / samples;

    var minX = double.infinity;
    var maxX = -double.infinity;
    var minY = double.infinity;
    var maxY = -double.infinity;
    var hits = 0;

    for (var row = 0; row < samples; row++) {
      final y = -extent + (row + 0.5) * step;

      for (var col = 0; col < samples; col++) {
        final x = -extent + (col + 0.5) * step;

        if (!shape(x, y)) continue;

        hits++;

        minX = math.min(minX, x);
        maxX = math.max(maxX, x);
        minY = math.min(minY, y);
        maxY = math.max(maxY, y);
      }
    }

    if (!minX.isFinite) {
      return LevelDesign._(
        name,
        category,
        1,
            (_, _) => false,
        0,
        1,
        0,
        1,
        true,
      );
    }

    var side = preferredLongSide;

    if (targetCells != null && hits > 0) {
      final w = maxX - minX + step;
      final h = maxY - minY + step;
      final area = hits * step * step;

      // The long side of the board follows the wider (or taller) edge of the
      // silhouette, the same way toGrid() picks its cell size.
      final longDim = (w / h >= _boardAspect) ? w : h;

      // 0.95: edge cells with partial coverage add a few extra cells.
      side = (longDim * math.sqrt(targetCells * 0.95 / area))
          .round()
          .clamp(minSide, maxSide)
          .toInt();
    }

    return LevelDesign._(
      name,
      category,
      side,
      shape,
      minX - step / 2,
      maxX + step / 2,
      minY - step / 2,
      maxY + step / 2,
      false,
    );
  }

  factory LevelDesign.rows(
      String name,
      String category,
      List<String> rows, {
        int? preferredLongSide,
      }) {
    var minX = 1 << 30;
    var maxX = -1;
    var minY = 1 << 30;
    var maxY = -1;

    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        if (rows[y][x] != '#') continue;

        minX = math.min(minX, x);
        maxX = math.max(maxX, x);
        minY = math.min(minY, y);
        maxY = math.max(maxY, y);
      }
    }

    if (maxX < 0) {
      return LevelDesign._(
        name,
        category,
        1,
            (_, _) => false,
        0,
        1,
        0,
        1,
        true,
      );
    }

    final width = maxX - minX + 1;
    final height = maxY - minY + 1;

    return LevelDesign._(
      name,
      category,
      preferredLongSide ?? math.max(width, height),
          (x, y) {
        final ix = x.floor();
        final iy = y.floor();

        return iy >= 0 &&
            iy < rows.length &&
            ix >= 0 &&
            ix < rows[iy].length &&
            rows[iy][ix] == '#';
      },
      minX.toDouble(),
      (maxX + 1).toDouble(),
      minY.toDouble(),
      (maxY + 1).toDouble(),
      true,
    );
  }

  factory LevelDesign.text(String name, List<String> lines, {int scale = 1}) {
    final s = math.max(1, scale);
    final source = lines.map((e) => e.toUpperCase()).toList();

    final width = source.fold<int>(
      0,
          (value, line) => math.max(value, line.length),
    );

    final result = <String>[];

    for (var i = 0; i < source.length; i++) {
      final line = source[i];
      final padding = (width - line.length) ~/ 2;

      for (var row = 0; row < 5; row++) {
        final buffer = StringBuffer(_repeat('.', padding * 4 * s));

        for (var j = 0; j < line.length; j++) {
          if (j > 0) buffer.write(_repeat('.', s));

          final glyph = _font[line[j]] ?? _font['?']!;

          buffer.write(
            glyph[row].split('').map((pixel) => _repeat(pixel, s)).join(),
          );
        }

        for (var repeat = 0; repeat < s; repeat++) {
          result.add(buffer.toString());
        }
      }

      if (i < source.length - 1) {
        for (var gap = 0; gap < s; gap++) {
          result.add('');
        }
      }
    }

    return LevelDesign.rows(name, 'Name', result);
  }

  LevelDesign mirrored() => LevelDesign._(
    name,
    category,
    preferredLongSide,
        (x, y) => _shape(-x, y),
    -_maxX,
    -_minX,
    _minY,
    _maxY,
    _crisp,
  );

  LevelDesign carved(ShapeFn hole) => LevelDesign._(
    name,
    category,
    preferredLongSide,
        (x, y) => _shape(x, y) && !hole(x, y),
    _minX,
    _maxX,
    _minY,
    _maxY,
    _crisp,
  );

  List<String> preview([int? longSide]) {
    final grid = toGrid(1, longSide: longSide);

    return List.generate(
      grid.rows,
          (y) => List.generate(
        grid.cols,
            (x) => grid.contains(x, y) ? '#' : '.',
      ).join(),
    );
  }

  // ===========================================================================
  // GRID GENERATION
  // ===========================================================================

  LevelGrid toGrid(double aspect, {int? longSide}) {
    final a = aspect.isFinite && aspect > 0 ? aspect : 1.0;
    final width = _maxX - _minX;
    final height = _maxY - _minY;

    if (width <= 0 || height <= 0) {
      return const LevelGrid(1, 1, <int>{});
    }

    final base = math.max(2, longSide ?? preferredLongSide);

    late final int cols;
    late final int rows;

    if (width / height >= a) {
      cols = base;
      rows = math.max(1, (cols / a).round());
    } else {
      rows = base;
      cols = math.max(1, (rows * a).round());
    }

    // Equal cell dimensions preserve the original silhouette proportions.
    final cell = math.max(width / cols, height / rows);
    final centerX = (_minX + _maxX) / 2;
    final centerY = (_minY + _maxY) / 2;

    final sampled = List<bool>.filled(cols * rows, false);

    const samplesPerAxis = 5;
    const totalSamples = samplesPerAxis * samplesPerAxis;
    const coverageThreshold = 0.30;
    final requiredHits = (totalSamples * coverageThreshold).ceil();

    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final left = centerX + (x - cols / 2) * cell;
        final top = centerY + (y - rows / 2) * cell;

        var hits = 0;
        final count = _crisp ? 1 : samplesPerAxis;

        for (var sy = 0; sy < count; sy++) {
          for (var sx = 0; sx < count; sx++) {
            final px = left + (sx + 0.5) / count * cell;
            final py = top + (sy + 0.5) / count * cell;

            if (_shape(px, py)) hits++;
          }
        }

        sampled[y * cols + x] = _crisp ? hits > 0 : hits >= requiredHits;
      }
    }

    bool at(int x, int y) =>
        x >= 0 && x < cols && y >= 0 && y < rows && sampled[y * cols + x];

    // Pixel-art and text designs must retain their exact block structure.
    if (_crisp) {
      final allowed = <int>{};

      for (var i = 0; i < sampled.length; i++) {
        if (sampled[i]) allowed.add(i);
      }

      return LevelGrid(cols, rows, allowed);
    }

    // Find connected components and remove isolated sampling noise.
    final visited = List<bool>.filled(cols * rows, false);
    final components = <List<int>>[];

    const directions = <(int, int)>[
      (0, -1),
      (1, 0),
      (0, 1),
      (-1, 0),
      (1, -1),
      (1, 1),
      (-1, 1),
      (-1, -1),
    ];

    for (var start = 0; start < sampled.length; start++) {
      if (!sampled[start] || visited[start]) continue;

      final component = <int>[];
      final queue = <int>[start];

      visited[start] = true;
      var head = 0;

      while (head < queue.length) {
        final current = queue[head++];
        component.add(current);

        final x = current % cols;
        final y = current ~/ cols;

        for (final direction in directions) {
          final nx = x + direction.$1;
          final ny = y + direction.$2;

          if (!at(nx, ny)) continue;

          final next = ny * cols + nx;

          if (visited[next]) continue;

          visited[next] = true;
          queue.add(next);
        }
      }

      components.add(component);
    }

    final allowed = <int>{};

    if (components.isNotEmpty) {
      final largestSize = components.fold<int>(
        0,
            (largest, component) => math.max(largest, component.length),
      );

      final minimumComponentSize = math.max(2, (largestSize * 0.025).ceil());

      for (final component in components) {
        if (component.length >= minimumComponentSize) {
          allowed.addAll(component);
        }
      }

      if (allowed.isEmpty) {
        final largest = components.reduce(
              (a, b) => a.length >= b.length ? a : b,
        );

        allowed.addAll(largest);
      }
    }

    return LevelGrid(cols, rows, allowed);
  }

  // ===========================================================================
  // PIXEL FONT
  // ===========================================================================

  static const Map<String, List<String>> _font = {
    'A': ['.#.', '#.#', '###', '#.#', '#.#'],
    'B': ['##.', '#.#', '##.', '#.#', '##.'],
    'C': ['.##', '#..', '#..', '#..', '.##'],
    'D': ['##.', '#.#', '#.#', '#.#', '##.'],
    'E': ['###', '#..', '##.', '#..', '###'],
    'F': ['###', '#..', '##.', '#..', '#..'],
    'G': ['.##', '#..', '#.#', '#.#', '.##'],
    'H': ['#.#', '#.#', '###', '#.#', '#.#'],
    'I': ['###', '.#.', '.#.', '.#.', '###'],
    'J': ['..#', '..#', '..#', '#.#', '.#.'],
    'K': ['#.#', '#.#', '##.', '#.#', '#.#'],
    'L': ['#..', '#..', '#..', '#..', '###'],
    'M': ['#.#', '###', '###', '#.#', '#.#'],
    'N': ['#.#', '###', '###', '###', '#.#'],
    'O': ['.#.', '#.#', '#.#', '#.#', '.#.'],
    'P': ['##.', '#.#', '##.', '#..', '#..'],
    'Q': ['.#.', '#.#', '#.#', '.##', '..#'],
    'R': ['##.', '#.#', '##.', '#.#', '#.#'],
    'S': ['.##', '#..', '.#.', '..#', '##.'],
    'T': ['###', '.#.', '.#.', '.#.', '.#.'],
    'U': ['#.#', '#.#', '#.#', '#.#', '###'],
    'V': ['#.#', '#.#', '#.#', '#.#', '.#.'],
    'W': ['#.#', '#.#', '###', '###', '#.#'],
    'X': ['#.#', '#.#', '.#.', '#.#', '#.#'],
    'Y': ['#.#', '#.#', '.#.', '.#.', '.#.'],
    'Z': ['###', '..#', '.#.', '#..', '###'],
    '0': ['###', '#.#', '#.#', '#.#', '###'],
    '1': ['.#.', '##.', '.#.', '.#.', '###'],
    '2': ['##.', '..#', '.#.', '#..', '###'],
    '3': ['##.', '..#', '.##', '..#', '##.'],
    '4': ['#.#', '#.#', '###', '..#', '..#'],
    '5': ['###', '#..', '##.', '..#', '##.'],
    '6': ['.##', '#..', '###', '#.#', '.#.'],
    '7': ['###', '..#', '.#.', '.#.', '.#.'],
    '8': ['.#.', '#.#', '.#.', '#.#', '.#.'],
    '9': ['.#.', '#.#', '.##', '..#', '##.'],
    '?': ['##.', '..#', '.#.', '...', '.#.'],
  };
}

// =============================================================================
// LEVEL DESIGNS — 80 LEVELS, SMOOTH DIFFICULTY CURVE
//
//   Level 1        Tutorial        exactly 3 separate vertical arrows (heads up)
//                                  (NOT a 3x3 board)
//   Levels  2- 6   Easy            solid convex shapes, small board
//   Levels  7-10   Easy+           rounder shapes, still solid
//   Levels 11-15   Normal          first concave shapes
//   Levels 16-20   Medium          icons with small details
//   Levels 21-25   Medium-Hard     bigger icons, first interior holes
//   Levels 26-30   Hard            animals with limbs / heads
//   Levels 31-35   Hard            larger animals and objects
//   Levels 36-40   Very Hard       complex silhouettes
//   Levels 41-80   Expert          thin parts first, then denser, fuller
//                                  silhouettes as the arrow count peaks
//
// Difficulty only goes up. Three things are tied together on every level:
//   1. the arrow count (smooth curve, no sudden jumps),
//   2. the arrow size (longest allowed arrow grows with the level),
//   3. the design size: the board is sized from the real silhouette (its
//      area, width and height, holes included), so every design ends up with
//      the number of playable cells that its arrow count and arrow size need.
//      Thin or wide designs get a bigger board, solid designs a smaller one.
//
// Expert designs are ordered from thin to solid. Thin silhouettes sit where
// the arrow count is still moderate, and the fullest silhouettes sit at the
// end, where the arrow count peaks and the board needs the most cells.
// =============================================================================

class LevelDesigns {
  static const int totalLevels =
  1000000000; // Practical unlimited-level ceiling.

  // Keep the existing difficulty multiplier.
  static const double difficultyBoost = 1.25;

  static const int minArrows = 3;
  static const int maxArrows = 625;
  static const int tutorialArrows = 3;

  static const int _holesFromLevel = 21;

  static const int _minSide = 6;

  // Automatically larger boards for the new levels.
  static const int _maxSide = 96;

  static const double _avgLengthShare = 0.62;
  static const double _slack = 1.05;
  static const double _expertSlack = 1.08;

  static bool isTutorial(int level) => false;

  static String difficultyForLevel(int level) {
    final arrows = arrowCountForLevel(level);
    if (arrows < 20) return 'Easy';
    if (arrows < 60) return 'Normal';
    if (arrows < 150) return 'Hard';
    if (arrows < 300) return 'Expert';
    return 'Legendary';
  }

  /// Gentle start for new players: [level, arrows] points, joined by straight
  /// lines. From the last point on, the procedural curve takes over.
  static const List<List<int>> _earlyCurve = [
    [1, 3],
    [3, 6],
    [5, 9],
    [10, 18],
    [15, 28],
    [20, 40],
    [30, 70],
    [40, 110],
    [60, 220],
    [80, 354],
  ];

  static int arrowCountForLevel(int level) {
    final l = math.max(1, level).toInt();

    for (var i = 1; i < _earlyCurve.length; i++) {
      final from = _earlyCurve[i - 1];
      final to = _earlyCurve[i];
      if (l <= to[0]) {
        final t = (l - from[0]) / (to[0] - from[0]);
        return (from[1] + (to[1] - from[1]) * t).round();
      }
    }

    final progress = (l - 1) / 119.0;
    final generated = 3 + (497 * math.pow(progress, 0.85)).round();
    return generated.clamp(minArrows, maxArrows).toInt();
  }

  static int safeArrowCount(
      int level,
      LevelGrid grid, {
        int cellsPerArrow = 3,
      }) {
    final byLevel = arrowCountForLevel(level);
    final byGrid = grid.cellCount ~/ math.max(1, cellsPerArrow);

    return math
        .min(byLevel, math.max(minArrows, byGrid))
        .clamp(1, maxArrows)
        .toInt();
  }

  /// Longest allowed arrow, in cells. Same formula as the controller's
  /// maximum arrow length (5 + level ~/ 4, from 5 to 12).
  static int maxArrowLength(int level) {
    final l = level.clamp(1, totalLevels).toInt();
    return (5 + l ~/ 4).clamp(5, 12).toInt();
  }

  /// Playable cells a level needs: arrow count * average arrow length, plus
  /// a little slack. Together with the real silhouette this decides how big
  /// the board is.
  static int targetCellsForLevel(int level) {
    final l = level.clamp(1, totalLevels).toInt();

    final arrows = arrowCountForLevel(l);
    final avgLength = maxArrowLength(l) * _avgLengthShare;

    final slack = l >= 41 ? _expertSlack : _slack;

    return math.max(arrows * 2, (arrows * avgLength * slack).round());
  }

  /// Rough board size that does not know the silhouette. Kept as a fallback;
  /// [forLevel] sizes the board from the real design instead.
  static int longSideForLevel(int level, String name) {
    final l = level.clamp(1, totalLevels).toInt();

    // Tutorial: 5 columns wide (3 arrows + 2 gap columns).
    if (l == 1) return 5;

    final cellsNeeded = targetCellsForLevel(l);

    // About 0.75 * side^2 playable cells on an average silhouette.
    final side = math.sqrt(cellsNeeded / 0.75).round();

    return side.clamp(_minSide, _maxSide).toInt();
  }

  /// Generates a silhouette mathematically from the level number.
  /// No manually authored level list or per-level shape selection is used.
  // static ShapeFn _generatedShape(int level) {
  //   final rng = math.Random(level * 104729 + 7919);
  //   final lobes = 4 + rng.nextInt(7);
  //   final frequencyA = 2 + rng.nextInt(5);
  //   final frequencyB = 3 + rng.nextInt(7);
  //   final frequencyC = 5 + rng.nextInt(8);
  //   final phaseA = rng.nextDouble() * math.pi * 2;
  //   final phaseB = rng.nextDouble() * math.pi * 2;
  //   final phaseC = rng.nextDouble() * math.pi * 2;
  //   final amplitudeA = 0.04 + rng.nextDouble() * 0.12;
  //   final amplitudeB = 0.025 + rng.nextDouble() * 0.075;
  //   final amplitudeC = 0.01 + rng.nextDouble() * 0.045;
  //   final rotation = rng.nextDouble() * math.pi * 2;
  //   final innerCut = level < 8 ? 0.0 : rng.nextDouble() * 0.16;
  //   final holeCount = level < 18 ? 0 : rng.nextInt(4);
  //   final holePhase = rng.nextDouble() * math.pi * 2;
  //   final holeSize = 0.035 + rng.nextDouble() * 0.055;
  //
  //   return (double x, double y) {
  //     final radius = math.sqrt(x * x + y * y);
  //     if (radius > 1.12) return false;
  //
  //     final angle = math.atan2(y, x) + rotation;
  //     final boundary =
  //         0.78 +
  //             math.sin(angle * lobes + phaseA) * amplitudeA +
  //             math.sin(angle * frequencyA + phaseB) * amplitudeB +
  //             math.cos(angle * frequencyB + phaseC) * amplitudeC +
  //             math.sin(angle * frequencyC + phaseA) * 0.025;
  //
  //     if (radius > boundary) return false;
  //     if (innerCut > 0 && radius < innerCut) return false;
  //
  //     if (holeCount > 0) {
  //       for (var i = 0; i < holeCount; i++) {
  //         final a = holePhase + (math.pi * 2 * i / holeCount);
  //         final dx = x - math.cos(a) * 0.43;
  //         final dy = y - math.sin(a) * 0.43;
  //         if (dx * dx + dy * dy < holeSize * holeSize) return false;
  //       }
  //     }
  //     return true;
  //   };
  // }

  static LevelDesign forLevel(int level) {
    final l = math.max(1, level).toInt();
    final entry = ShapeLibrary.forLevel(l); // name, category, shape

    return LevelDesign.shape(
      entry.name,
      entry.category,
      entry.shape,
      preferredLongSide: longSideForLevel(l, entry.name),
      targetCells: targetCellsForLevel(l),
      minSide: _minSide,
      maxSide: _maxSide,
    );
  }
}
