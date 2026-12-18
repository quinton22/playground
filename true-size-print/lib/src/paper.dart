import 'units.dart';

/// A sheet of paper, stored in portrait orientation in PDF points.
class PaperSize {
  const PaperSize(this.name, this.widthPt, this.heightPt);

  PaperSize.inches(this.name, double width, double height)
      : widthPt = width * pointsPerInch,
        heightPt = height * pointsPerInch;

  PaperSize.millimeters(this.name, double width, double height)
      : widthPt = LengthUnit.mm.toPoints(width),
        heightPt = LengthUnit.mm.toPoints(height);

  /// A user-defined sheet. Named [customPaperName] so it can be told apart
  /// from the presets.
  PaperSize.custom(this.widthPt, this.heightPt) : name = customPaperName;

  final String name;
  final double widthPt;
  final double heightPt;

  bool get isCustom => name == customPaperName;

  /// Width/height for the given orientation.
  ({double width, double height}) oriented({required bool landscape}) {
    final short = widthPt < heightPt ? widthPt : heightPt;
    final long = widthPt < heightPt ? heightPt : widthPt;
    return landscape
        ? (width: long, height: short)
        : (width: short, height: long);
  }

  /// "8.5 × 11 in" or "210 × 297 mm" depending on [unit].
  String describe(LengthUnit unit) =>
      '${formatLength(unit.fromPoints(widthPt), unit, withSymbol: false)} × '
      '${formatLength(unit.fromPoints(heightPt), unit)}';

  @override
  bool operator ==(Object other) =>
      other is PaperSize &&
      other.name == name &&
      other.widthPt == widthPt &&
      other.heightPt == heightPt;

  @override
  int get hashCode => Object.hash(name, widthPt, heightPt);

  @override
  String toString() => 'PaperSize($name)';
}

/// Name of the user-defined paper size.
const String customPaperName = 'Custom';

/// Smallest and largest custom sheet edge. 14400 pt (200 in) is the PDF
/// spec's practical limit.
const double minCustomPaperPt = 36; // 0.5 in
const double maxCustomPaperPt = 14400;

/// Common paper sizes.
final List<PaperSize> paperPresets = [
  PaperSize.inches('US Letter', 8.5, 11),
  PaperSize.inches('US Legal', 8.5, 14),
  PaperSize.inches('Tabloid', 11, 17),
  PaperSize.millimeters('A5', 148, 210),
  PaperSize.millimeters('A4', 210, 297),
  PaperSize.millimeters('A3', 297, 420),
  PaperSize.inches('Photo 4 × 6', 4, 6),
  PaperSize.inches('Photo 5 × 7', 5, 7),
];

PaperSize get defaultPaper => paperPresets.first;
