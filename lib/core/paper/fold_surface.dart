import 'dart:math' as math;
import 'dart:typed_data';

/// One crease in a sheet of paper: a straight line through [x], [y] in
/// direction [angle], raised (ridge, [slope] > 0) or sunk (valley) with a
/// tent profile [halfWidth] wide on each side, fading out [reach] away from
/// the point along the line ([double.infinity] = across the whole sheet).
class Fold {
  const new({
    required this.x,
    required this.y,
    required this.angle,
    required this.slope,
    required this.halfWidth,
    this.reach = double.infinity,
    this.round = 0.02,
  });

  final double x;
  final double y;
  final double angle;

  /// Steepness of the two faces (height per unit of distance), signed.
  final double slope;
  final double halfWidth;
  final double reach;

  /// Rounding of the crease line, as a fraction of [halfWidth]: 0 is a
  /// knife-edge fold.
  final double round;

  /// Height this fold adds at ([px], [py]).
  double heightAt(double px, double py) {
    final dx = px - x;
    final dy = py - y;
    final c = math.cos(angle);
    final s = math.sin(angle);
    // Distance across the crease, and along it.
    final across = (-dx * s + dy * c) / halfWidth;
    final t = across.abs();
    if (t >= 1) return 0;
    // Flat faces: a tent, sharp at the crease (softened by [round]) and
    // folding back to the sheet at its half width.
    double bend(double v) => math.sqrt(v * v + round * round) - round;
    final tent = 1 - bend(t) / bend(1);
    var taper = 1.0;
    if (reach.isFinite) {
      // Short creases die out in a point, as in a crumpled sheet.
      final along = (dx * c + dy * s).abs() / reach;
      if (along >= 1) return 0;
      taper = 1 - along;
    }
    return slope * halfWidth * tent * taper;
  }
}

/// The creases of one [width] × [length] piece of a sheet, [top] px down it.
List<Fold> _folds({
  required math.Random random,
  required double width,
  required double length,
  required double top,
  required double creases,
  required double crumple,
  required double round,
}) {
  double between(double a, double b) => a + random.nextDouble() * (b - a);
  double sign() => random.nextBool() ? 1 : -1;
  final folds = <Fold>[];
  // Long folds, roughly across the sheet, spread along its length.
  final expected = creases * length / (width * 0.8);
  final long = (expected + random.nextDouble()).floor();
  for (var i = 0; i < long; i++) {
    folds.add(
      Fold(
        x: width * between(0.3, 0.7),
        y: top + length * (i + between(0.2, 0.8)) / long,
        angle: between(-0.12, 0.12),
        slope: sign() * between(0.18, 0.35),
        halfWidth: width * between(0.3, 0.6),
        round: round,
      ),
    );
  }
  // Short crumple creases in any direction.
  final short = (crumple * 6 * length / width).round();
  for (var i = 0; i < short; i++) {
    folds.add(
      Fold(
        x: width * random.nextDouble(),
        y: top + length * random.nextDouble(),
        angle: between(0, math.pi),
        slope: sign() * between(0.15, 0.45),
        halfWidth: width * between(0.06, 0.22),
        reach: width * between(0.15, 0.5),
        round: round,
      ),
    );
  }
  return folds;
}

/// A crumpled-then-flattened sheet as a height field: the sum of [folds].
///
/// The sheet is [width] × [length] logical pixels, sampled on a
/// [columns] × [rows] grid. The same seed and size always give the same
/// surface, so a receipt keeps its creases.
class FoldSurface {
  new _({
    required this.width,
    required this.length,
    required this.columns,
    required this.rows,
    required this.folds,
    required this.heights,
  });

  /// Creases of a [width] × [length] sheet from [seed]: [creases] scales the
  /// long folds across the sheet (folded to fit a pocket), [crumple] the
  /// short random ones (balled up), [sharpness] how knife-edged the creases are
  /// (0 rounded, 1 sharp). [texel] is the grid step in logical px;
  /// it grows for huge sheets so the grid stays within [maxRows].
  ///
  /// With a [segment] length the creases are made [segment] by [segment]
  /// from the top, each piece from its own seed: a sheet that grows (a
  /// scrolling receipt whose content got longer) keeps every crease it had
  /// and only gains new ones below. Without it the whole length is one
  /// piece.
  factory generate({
    required double width,
    required double length,
    required int seed,
    double creases = 1,
    double crumple = 1,
    double sharpness = 0.85,
    double? segment,
    double texel = 2,
    int maxColumns = 512,
    int maxRows = 4096,
  }) {
    assert(width > 0 && length > 0, 'empty sheet');
    assert(segment == null || segment > 0, 'empty segment');
    final round = 0.004 + 0.12 * (1 - sharpness.clamp(0.0, 1.0));
    final piece = segment ?? length;
    final pieces = math.max(1, (length / piece - 1e-6).ceil());

    final folds = <Fold>[
      for (var i = 0; i < pieces; i++)
        ..._folds(
          // The first piece keeps the plain seed: an unsegmented sheet's
          // creases are the ones it always had.
          random: math.Random(i == 0 ? seed : Object.hash(seed, i)),
          width: width,
          length: piece,
          top: i * piece,
          creases: creases,
          crumple: crumple,
          round: round,
        ),
    ];

    return FoldSurface.fromFolds(
      folds,
      width: width,
      length: length,
      texel: texel,
      maxColumns: maxColumns,
      maxRows: maxRows,
    );
  }

  /// The sheet shaped by exactly [folds].
  factory fromFolds(
    List<Fold> folds, {
    required double width,
    required double length,
    double texel = 2,
    int maxColumns = 512,
    int maxRows = 4096,
  }) {
    final columns = (width / texel).ceil().clamp(2, maxColumns);
    final rows = (length / texel).ceil().clamp(2, maxRows);
    final heights = Float32List(columns * rows);
    final stepX = width / columns;
    final stepY = length / rows;
    for (var r = 0; r < rows; r++) {
      final py = (r + 0.5) * stepY;
      for (var c = 0; c < columns; c++) {
        final px = (c + 0.5) * stepX;
        var h = 0.0;
        for (final fold in folds) {
          h += fold.heightAt(px, py);
        }
        heights[r * columns + c] = h;
      }
    }
    return FoldSurface._(
      width: width,
      length: length,
      columns: columns,
      rows: rows,
      folds: List.unmodifiable(folds),
      heights: heights,
    );
  }

  final double width;
  final double length;
  final int columns;
  final int rows;
  final List<Fold> folds;

  /// Height of each grid cell centre in logical px, row by row.
  final Float32List heights;

  double get stepX => width / columns;
  double get stepY => length / rows;

  double heightOf(int column, int row) =>
      heights[row.clamp(0, rows - 1) * columns + column.clamp(0, columns - 1)];

  /// Largest absolute height, at least a hair so dividing by it is safe.
  double get maxHeight {
    var max = 1e-6;
    for (final h in heights) {
      if (h.abs() > max) max = h.abs();
    }
    return max;
  }

  /// Slope (dh/dx, dh/dy) at a grid cell, by central differences.
  (double, double) gradientOf(int column, int row) {
    final gx =
        (heightOf(column + 1, row) - heightOf(column - 1, row)) / (2 * stepX);
    final gy =
        (heightOf(column, row + 1) - heightOf(column, row - 1)) / (2 * stepY);
    return (gx, gy);
  }

  /// Unit surface normal (x right, y down, z towards the viewer).
  (double, double, double) normalOf(int column, int row) {
    final (gx, gy) = gradientOf(column, row);
    final length = math.sqrt(gx * gx + gy * gy + 1);
    return (-gx / length, -gy / length, 1 / length);
  }

  /// The map the shader reads, RGBA bytes row by row: R and G the slope
  /// (dh/dx, dh/dy, -1..1 → 0..255, 128 = flat), B the height scaled by
  /// [maxHeight] (128 = the flat sheet), A opaque (so nothing is
  /// premultiplied away).
  Uint8List toRgba() {
    final bytes = Uint8List(columns * rows * 4);
    final scale = maxHeight;
    int encode(double v) => ((v.clamp(-1.0, 1.0) * 0.5 + 0.5) * 255).round();
    var i = 0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < columns; c++) {
        final (gx, gy) = gradientOf(c, r);
        bytes[i++] = encode(gx);
        bytes[i++] = encode(gy);
        bytes[i++] = encode(heightOf(c, r) / scale);
        bytes[i++] = 255;
      }
    }
    return bytes;
  }
}
