/// Real-world length units and conversions to PDF points.
///
/// PDF (and the `pdf` package) measures everything in points, where
/// 1 inch == 72 points. Placing content at an exact point size in a PDF and
/// printing it at 100% scale ("Actual size") reproduces it at that physical
/// size on paper.
library;

const double pointsPerInch = 72.0;
const double mmPerInch = 25.4;

enum LengthUnit {
  inch('in', 'Inches', pointsPerInch),
  cm('cm', 'Centimeters', pointsPerInch / (mmPerInch / 10)),
  mm('mm', 'Millimeters', pointsPerInch / mmPerInch);

  const LengthUnit(this.symbol, this.label, this.pointsPerUnit);

  /// Short symbol, e.g. `in`.
  final String symbol;

  /// Human readable name, e.g. `Inches`.
  final String label;

  /// How many PDF points make up one of this unit.
  final double pointsPerUnit;

  double toPoints(double value) => value * pointsPerUnit;

  double fromPoints(double points) => points / pointsPerUnit;

  /// Converts [value] in this unit to [target].
  double convert(double value, LengthUnit target) =>
      target.fromPoints(toPoints(value));

  /// Number of decimals that reads naturally for this unit.
  int get displayDecimals => switch (this) {
        LengthUnit.inch => 3,
        LengthUnit.cm => 2,
        LengthUnit.mm => 1,
      };
}

/// Formats [value] (in [unit]) with trailing zeros trimmed, e.g. `4 in`,
/// `10.16 cm`.
String formatLength(double value, LengthUnit unit, {bool withSymbol = true}) {
  final text = formatNumber(value, unit.displayDecimals);
  return withSymbol ? '$text ${unit.symbol}' : text;
}

/// Formats a number with at most [decimals] decimals and no trailing zeros.
String formatNumber(double value, int decimals) {
  var text = value.toStringAsFixed(decimals);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'0+$'), '');
    text = text.replaceFirst(RegExp(r'\.$'), '');
  }
  if (text == '-0') text = '0';
  return text;
}

/// Parses a user-entered length. Accepts plain numbers ("4", "4.25") and
/// simple fractions ("4 1/4", "3/8"). Returns null when the text is not a
/// positive finite number.
double? parseLength(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;

  double? value;
  final mixed = RegExp(r'^(\d+(?:\.\d+)?)\s+(\d+)\s*/\s*(\d+)$').firstMatch(text);
  final fraction = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(text);
  if (mixed != null) {
    final whole = double.parse(mixed.group(1)!);
    final den = double.parse(mixed.group(3)!);
    if (den == 0) return null;
    value = whole + double.parse(mixed.group(2)!) / den;
  } else if (fraction != null) {
    final den = double.parse(fraction.group(2)!);
    if (den == 0) return null;
    value = double.parse(fraction.group(1)!) / den;
  } else {
    value = double.tryParse(text);
  }

  if (value == null || !value.isFinite || value <= 0) return null;
  return value;
}
