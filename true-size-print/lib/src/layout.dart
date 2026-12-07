import 'dart:math' as math;

/// Small tolerance (in points) so that an item that fits exactly is not
/// rejected because of floating point noise.
const double _epsilon = 1e-6;

/// An axis-aligned rectangle with a top-left origin, in PDF points.
class Box {
  const Box(this.x, this.y, this.width, this.height);

  final double x;
  final double y;
  final double width;
  final double height;

  double get right => x + width;
  double get bottom => y + height;

  @override
  bool operator ==(Object other) =>
      other is Box &&
      (other.x - x).abs() < 1e-6 &&
      (other.y - y).abs() < 1e-6 &&
      (other.width - width).abs() < 1e-6 &&
      (other.height - height).abs() < 1e-6;

  @override
  int get hashCode => Object.hash(
      x.toStringAsFixed(4), y.toStringAsFixed(4),
      width.toStringAsFixed(4), height.toStringAsFixed(4));

  @override
  String toString() =>
      'Box(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)}, '
      '${width.toStringAsFixed(2)} × ${height.toStringAsFixed(2)})';
}

/// How the picked image is mapped into the requested width × height when the
/// two have different aspect ratios.
enum FitMode {
  /// Fill the exact size, distorting the image if needed.
  stretch('Stretch', 'Fill the exact size; may distort'),

  /// Show the whole image inside the box, leaving blank space.
  contain('Fit', 'Show whole image; may leave blank space'),

  /// Cover the whole box, cropping the overflow.
  cover('Fill & crop', 'Fill the exact size; crops edges');

  const FitMode(this.label, this.description);

  final String label;
  final String description;
}

/// Where an image of [imageWidth] × [imageHeight] pixels should be drawn
/// inside a box of [boxWidth] × [boxHeight] points, relative to the box.
///
/// For [FitMode.cover] the returned rect is larger than the box and must be
/// clipped by the caller.
Box fitImage({
  required double boxWidth,
  required double boxHeight,
  required double imageWidth,
  required double imageHeight,
  required FitMode mode,
}) {
  if (mode == FitMode.stretch || imageWidth <= 0 || imageHeight <= 0) {
    return Box(0, 0, boxWidth, boxHeight);
  }
  final scaleX = boxWidth / imageWidth;
  final scaleY = boxHeight / imageHeight;
  final scale = mode == FitMode.contain
      ? math.min(scaleX, scaleY)
      : math.max(scaleX, scaleY);
  final w = imageWidth * scale;
  final h = imageHeight * scale;
  return Box((boxWidth - w) / 2, (boxHeight - h) / 2, w, h);
}

/// Everything the layout engine needs. All lengths are PDF points.
class LayoutRequest {
  const LayoutRequest({
    required this.itemWidth,
    required this.itemHeight,
    required this.paperWidth,
    required this.paperHeight,
    this.margin = 18,
    this.gap = 9,
    this.copies = 1,
    this.fillPage = false,
    this.allowRotation = true,
    this.posterOverlap = 18,
  });

  /// Real-world size of one printed item.
  final double itemWidth;
  final double itemHeight;

  /// Sheet size, already oriented.
  final double paperWidth;
  final double paperHeight;

  /// Blank border kept on every side of the sheet (printers can't print to
  /// the very edge).
  final double margin;

  /// Space between copies on the same sheet.
  final double gap;

  /// How many copies to print (ignored when [fillPage] is true).
  final int copies;

  /// Print as many copies as fit on one sheet.
  final bool fillPage;

  /// Allow turning the item 90° when that is the only way it fits, or when
  /// it needs fewer sheets. Rotation never changes the printed size.
  final bool allowRotation;

  /// When an item is larger than a sheet it is split into tiles; adjacent
  /// tiles repeat this much of the image so they can be overlapped and
  /// glued/taped.
  final double posterOverlap;

  double get printableWidth => paperWidth - 2 * margin;
  double get printableHeight => paperHeight - 2 * margin;
}

enum LayoutMode {
  /// One or more whole copies per sheet.
  grid,

  /// A single item split across several sheets.
  poster,
}

/// One visible piece of the item on a sheet.
class Placement {
  const Placement({
    required this.page,
    required this.frame,
    required this.source,
    required this.rotated,
    this.tileRow,
    this.tileColumn,
  });

  /// Zero-based sheet index.
  final int page;

  /// Where on the sheet this piece is drawn (top-left origin, points).
  final Box frame;

  /// Which region of the (possibly rotated) item is visible in [frame], in
  /// item coordinates. For whole copies this is the full item.
  final Box source;

  /// Whether the item is turned 90° clockwise.
  final bool rotated;

  /// Poster tile coordinates (zero based), null for whole copies.
  final int? tileRow;
  final int? tileColumn;
}

class PrintLayout {
  const PrintLayout({
    required this.mode,
    required this.pageCount,
    required this.placements,
    required this.rotated,
    required this.columns,
    required this.rows,
    required this.copies,
  });

  final LayoutMode mode;
  final int pageCount;
  final List<Placement> placements;

  /// Whether the item was rotated 90° to fit better.
  final bool rotated;

  /// Grid mode: copies per row/column on a sheet.
  /// Poster mode: number of tile columns/rows that make up one copy.
  final int columns;
  final int rows;

  /// Number of complete copies produced.
  final int copies;

  int get perPage => mode == LayoutMode.grid ? columns * rows : 1;

  Iterable<Placement> onPage(int page) =>
      placements.where((p) => p.page == page);
}

/// Thrown when a layout cannot be produced at all (e.g. margins larger than
/// the paper).
class LayoutException implements Exception {
  LayoutException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Computes where every copy (or poster tile) goes.
PrintLayout computeLayout(LayoutRequest r) {
  if (r.itemWidth <= 0 || r.itemHeight <= 0) {
    throw LayoutException('Width and height must be greater than zero.');
  }
  if (r.printableWidth <= 0 || r.printableHeight <= 0) {
    throw LayoutException('Margins are too large for this paper.');
  }

  final upright = _gridFit(r.itemWidth, r.itemHeight, r);
  final turned = r.allowRotation
      ? _gridFit(r.itemHeight, r.itemWidth, r)
      : (columns: 0, rows: 0);
  final uprightCount = upright.columns * upright.rows;
  final turnedCount = turned.columns * turned.rows;

  if (uprightCount > 0 || turnedCount > 0) {
    // Only rotate when it saves sheets (or is the only way to fit): a
    // single copy that fits upright stays upright.
    final bool rotate;
    if (uprightCount == 0) {
      rotate = true;
    } else if (turnedCount == 0) {
      rotate = false;
    } else if (r.fillPage) {
      rotate = turnedCount > uprightCount;
    } else {
      final copies = math.max(1, r.copies);
      rotate = (copies / turnedCount).ceil() < (copies / uprightCount).ceil();
    }
    return _gridLayout(r, rotate, rotate ? turned : upright);
  }
  return _posterLayout(r);
}

({int columns, int rows}) _gridFit(double w, double h, LayoutRequest r) {
  int count(double available, double size) {
    if (size > available + _epsilon) return 0;
    return ((available + r.gap + _epsilon) / (size + r.gap)).floor();
  }

  return (
    columns: count(r.printableWidth, w),
    rows: count(r.printableHeight, h),
  );
}

PrintLayout _gridLayout(
    LayoutRequest r, bool rotated, ({int columns, int rows}) fit) {
  final w = rotated ? r.itemHeight : r.itemWidth;
  final h = rotated ? r.itemWidth : r.itemHeight;
  final perPage = fit.columns * fit.rows;
  final total = r.fillPage ? perPage : math.max(1, r.copies);
  final pageCount = (total / perPage).ceil();

  final placements = <Placement>[];
  for (var page = 0; page < pageCount; page++) {
    final onThisPage = math.min(perPage, total - page * perPage);
    final usedColumns = math.min(onThisPage, fit.columns);
    final usedRows = (onThisPage / fit.columns).ceil();
    final blockWidth = usedColumns * w + (usedColumns - 1) * r.gap;
    final blockHeight = usedRows * h + (usedRows - 1) * r.gap;
    final left = r.margin + (r.printableWidth - blockWidth) / 2;
    final top = r.margin + (r.printableHeight - blockHeight) / 2;

    for (var i = 0; i < onThisPage; i++) {
      final col = i % fit.columns;
      final row = i ~/ fit.columns;
      placements.add(Placement(
        page: page,
        frame: Box(left + col * (w + r.gap), top + row * (h + r.gap), w, h),
        source: Box(0, 0, w, h),
        rotated: rotated,
      ));
    }
  }

  return PrintLayout(
    mode: LayoutMode.grid,
    pageCount: pageCount,
    placements: placements,
    rotated: rotated,
    columns: fit.columns,
    rows: fit.rows,
    copies: total,
  );
}

({int columns, int rows}) _tileCount(double w, double h, LayoutRequest r) {
  final overlap = _clampOverlap(r);
  int count(double size, double available) {
    if (size <= available + _epsilon) return 1;
    return ((size - overlap - _epsilon) / (available - overlap)).ceil();
  }

  return (
    columns: count(w, r.printableWidth),
    rows: count(h, r.printableHeight),
  );
}

double _clampOverlap(LayoutRequest r) => r.posterOverlap.clamp(
    0.0, math.min(r.printableWidth, r.printableHeight) / 2);

PrintLayout _posterLayout(LayoutRequest r) {
  final upright = _tileCount(r.itemWidth, r.itemHeight, r);
  final turned = r.allowRotation
      ? _tileCount(r.itemHeight, r.itemWidth, r)
      : upright;
  final rotated = turned.columns * turned.rows < upright.columns * upright.rows;
  final tiles = rotated ? turned : upright;
  final w = rotated ? r.itemHeight : r.itemWidth;
  final h = rotated ? r.itemWidth : r.itemHeight;
  final overlap = _clampOverlap(r);
  final stepX = r.printableWidth - overlap;
  final stepY = r.printableHeight - overlap;
  final copies = math.max(1, r.copies);

  final placements = <Placement>[];
  var page = 0;
  for (var copy = 0; copy < copies; copy++) {
    for (var row = 0; row < tiles.rows; row++) {
      for (var col = 0; col < tiles.columns; col++) {
        final sx = col * stepX;
        final sy = row * stepY;
        final sw = math.min(r.printableWidth, w - sx);
        final sh = math.min(r.printableHeight, h - sy);
        placements.add(Placement(
          page: page++,
          frame: Box(r.margin, r.margin, sw, sh),
          source: Box(sx, sy, sw, sh),
          rotated: rotated,
          tileRow: row,
          tileColumn: col,
        ));
      }
    }
  }

  return PrintLayout(
    mode: LayoutMode.poster,
    pageCount: page,
    placements: placements,
    rotated: rotated,
    columns: tiles.columns,
    rows: tiles.rows,
    copies: copies,
  );
}
