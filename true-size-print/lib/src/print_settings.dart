import 'layout.dart';
import 'paper.dart';
import 'text_box.dart';
import 'units.dart';

/// Every user choice that affects the printed output.
///
/// All lengths are stored in PDF points (1/72 in) so that switching the
/// display [unit] never introduces rounding drift; the UI converts on the
/// way in and out.
class PrintSettings {
  PrintSettings({
    this.widthPt = 4 * pointsPerInch,
    this.heightPt = 4 * pointsPerInch,
    this.unit = LengthUnit.inch,
    this.lockAspect = true,
    this.fit = FitMode.stretch,
    PaperSize? paper,
    this.landscape = false,
    this.marginPt = 0.25 * pointsPerInch,
    this.gapPt = 0.125 * pointsPerInch,
    this.copies = 1,
    this.fillPage = false,
    this.allowRotation = true,
    this.cutGuides = true,
    this.scaleBar = true,
    this.overlapPt = 0.25 * pointsPerInch,
    this.calibrationX = 1,
    this.calibrationY = 1,
    this.textBoxes = const [],
  }) : paper = paper ?? defaultPaper;

  final double widthPt;
  final double heightPt;
  final LengthUnit unit;
  final bool lockAspect;
  final FitMode fit;
  final PaperSize paper;
  final bool landscape;
  final double marginPt;
  final double gapPt;
  final int copies;
  final bool fillPage;
  final bool allowRotation;

  /// Draw a thin outline around each copy to cut along.
  final bool cutGuides;

  /// Draw a 1 in / 2 cm reference bar in the margin so the print can be
  /// checked with a ruler.
  final bool scaleBar;

  /// Overlap between poster tiles.
  final double overlapPt;

  /// Correction multipliers for printers that don't print at exactly 100%.
  /// See [calibrationFactor].
  final double calibrationX;
  final double calibrationY;

  /// Text placed on every sheet (not drawn on poster tiles).
  final List<TextBoxSpec> textBoxes;

  double get width => unit.fromPoints(widthPt);
  double get height => unit.fromPoints(heightPt);
  double get aspectRatio => widthPt / heightPt;

  /// Width that is actually laid out after printer calibration.
  double get calibratedWidthPt => widthPt * calibrationX;
  double get calibratedHeightPt => heightPt * calibrationY;

  bool get isCalibrated => calibrationX != 1 || calibrationY != 1;

  PrintSettings copyWith({
    double? widthPt,
    double? heightPt,
    LengthUnit? unit,
    bool? lockAspect,
    FitMode? fit,
    PaperSize? paper,
    bool? landscape,
    double? marginPt,
    double? gapPt,
    int? copies,
    bool? fillPage,
    bool? allowRotation,
    bool? cutGuides,
    bool? scaleBar,
    double? overlapPt,
    double? calibrationX,
    double? calibrationY,
    List<TextBoxSpec>? textBoxes,
  }) =>
      PrintSettings(
        widthPt: widthPt ?? this.widthPt,
        heightPt: heightPt ?? this.heightPt,
        unit: unit ?? this.unit,
        lockAspect: lockAspect ?? this.lockAspect,
        fit: fit ?? this.fit,
        paper: paper ?? this.paper,
        landscape: landscape ?? this.landscape,
        marginPt: marginPt ?? this.marginPt,
        gapPt: gapPt ?? this.gapPt,
        copies: copies ?? this.copies,
        fillPage: fillPage ?? this.fillPage,
        allowRotation: allowRotation ?? this.allowRotation,
        cutGuides: cutGuides ?? this.cutGuides,
        scaleBar: scaleBar ?? this.scaleBar,
        overlapPt: overlapPt ?? this.overlapPt,
        calibrationX: calibrationX ?? this.calibrationX,
        calibrationY: calibrationY ?? this.calibrationY,
        textBoxes: textBoxes ?? this.textBoxes,
      );

  /// Sets the width (in the current [unit]); keeps the aspect ratio when
  /// [lockAspect] is on.
  PrintSettings withWidth(double value) {
    final w = unit.toPoints(value);
    return copyWith(
      widthPt: w,
      heightPt: lockAspect ? w / aspectRatio : heightPt,
    );
  }

  /// Sets the height (in the current [unit]); keeps the aspect ratio when
  /// [lockAspect] is on.
  PrintSettings withHeight(double value) {
    final h = unit.toPoints(value);
    return copyWith(
      heightPt: h,
      widthPt: lockAspect ? h * aspectRatio : widthPt,
    );
  }

  /// Resizes to match a new source's aspect ratio, keeping the current width.
  PrintSettings matchAspect(double sourceWidth, double sourceHeight) {
    if (sourceWidth <= 0 || sourceHeight <= 0) return this;
    return copyWith(heightPt: widthPt * sourceHeight / sourceWidth);
  }

  ({double width, double height}) get orientedPaper =>
      paper.oriented(landscape: landscape);

  LayoutRequest layoutRequest({double? paperWidth, double? paperHeight}) {
    final sheet = orientedPaper;
    return LayoutRequest(
      itemWidth: calibratedWidthPt,
      itemHeight: calibratedHeightPt,
      paperWidth: paperWidth ?? sheet.width,
      paperHeight: paperHeight ?? sheet.height,
      margin: marginPt,
      gap: gapPt,
      copies: copies,
      fillPage: fillPage,
      allowRotation: allowRotation,
      posterOverlap: overlapPt,
    );
  }
}

/// Correction multiplier given what a calibration line *should* measure and
/// what it *actually* measured on paper. Returns 1 for invalid input.
double calibrationFactor({required double expected, required double measured}) {
  if (expected <= 0 || measured <= 0) return 1;
  return expected / measured;
}

/// Effective print resolution of an image of [pixels] stretched over
/// [lengthPt] points.
double effectiveDpi(int pixels, double lengthPt) =>
    lengthPt <= 0 ? 0 : pixels / (lengthPt / pointsPerInch);
