import 'dart:math' as math;

/// How text lines up inside a [TextBoxSpec].
enum TextBoxAlign { left, center, right }

/// A block of text placed on the sheet.
///
/// Positions and sizes are PDF points measured from the sheet's top-left
/// corner. The box is [widthPt] × [heightPt] before rotation; [rotationDeg]
/// turns it clockwise around its own center.
class TextBoxSpec {
  const TextBoxSpec({
    required this.id,
    this.text = 'Text',
    this.xPt = 36,
    this.yPt = 36,
    this.widthPt = 144,
    this.heightPt = 36,
    this.fontSize = 18,
    this.colorValue = 0xFF000000,
    this.rotationDeg = 0,
    this.bold = false,
    this.italic = false,
    this.align = TextBoxAlign.left,
  });

  final int id;
  final String text;
  final double xPt;
  final double yPt;
  final double widthPt;
  final double heightPt;

  /// Font size in points.
  final double fontSize;

  /// 0xAARRGGBB.
  final int colorValue;
  final double rotationDeg;
  final bool bold;
  final bool italic;
  final TextBoxAlign align;

  /// Rotation in radians, clockwise.
  double get rotationRad => rotationDeg * math.pi / 180;

  TextBoxSpec copyWith({
    String? text,
    double? xPt,
    double? yPt,
    double? widthPt,
    double? heightPt,
    double? fontSize,
    int? colorValue,
    double? rotationDeg,
    bool? bold,
    bool? italic,
    TextBoxAlign? align,
  }) =>
      TextBoxSpec(
        id: id,
        text: text ?? this.text,
        xPt: xPt ?? this.xPt,
        yPt: yPt ?? this.yPt,
        widthPt: widthPt ?? this.widthPt,
        heightPt: heightPt ?? this.heightPt,
        fontSize: fontSize ?? this.fontSize,
        colorValue: colorValue ?? this.colorValue,
        rotationDeg: rotationDeg ?? this.rotationDeg,
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        align: align ?? this.align,
      );
}
