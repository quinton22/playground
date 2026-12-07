import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'paper.dart';
import 'units.dart';

/// Lengths of the two reference lines on the calibration sheet.
class CalibrationLines {
  const CalibrationLines({
    required this.unit,
    required this.horizontal,
    required this.vertical,
  });

  final LengthUnit unit;

  /// Line lengths in [unit].
  final double horizontal;
  final double vertical;
}

/// Picks reference line lengths: the longest whole number of inches (or
/// centimeters) that fits each direction with a comfortable border.
CalibrationLines calibrationLinesFor(PaperSize paper, LengthUnit unit) {
  final step = unit == LengthUnit.inch ? LengthUnit.inch : LengthUnit.cm;
  final sheet = paper.oriented(landscape: false);
  const border = 1.25 * pointsPerInch;
  int fit(double available) =>
      math.max(1, step.fromPoints(available - 2 * border).floor());
  return CalibrationLines(
    unit: step,
    horizontal: fit(sheet.width).toDouble(),
    vertical: fit(sheet.height).toDouble(),
  );
}

/// A one-page PDF with two rulers of known length. Print it at 100%, measure
/// the lines, and enter the measurements to correct for printer scaling.
Future<Uint8List> buildCalibrationPdf(PaperSize paper, LengthUnit unit,
    {PdfPageFormat? format}) async {
  final sheet = format == null
      ? paper.oriented(landscape: false)
      : (
          width: math.min(format.width, format.height),
          height: math.max(format.width, format.height),
        );
  final lines = calibrationLinesFor(
      PaperSize('sheet', sheet.width, sheet.height), unit);
  final step = lines.unit.toPoints(1);
  final hLen = lines.unit.toPoints(lines.horizontal);
  final vLen = lines.unit.toPoints(lines.vertical);
  const left = 1.25 * pointsPerInch;
  const top = 1.25 * pointsPerInch;
  final sym = lines.unit.symbol;

  final doc = pw.Document(title: 'Printer calibration', creator: 'True Size Print');
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat(sheet.width, sheet.height),
    margin: pw.EdgeInsets.zero,
    build: (context) => pw.Stack(children: [
      pw.Positioned(
        left: left,
        top: 0.5 * pointsPerInch,
        child: pw.SizedBox(
          width: sheet.width - 2 * left,
          child: pw.Text(
            'Printer calibration - print at 100% / "Actual size" '
            '(turn OFF "Fit to page"). Measure line A and line B with a '
            'ruler and enter the results in the app.',
            style: const pw.TextStyle(fontSize: 9),
          ),
        ),
      ),
      // Line A: horizontal ruler.
      pw.Positioned(
        left: left,
        top: top,
        child: _ruler(hLen, step, horizontal: true),
      ),
      pw.Positioned(
        left: left,
        top: top + 14,
        child: pw.Text(
            'A: ${formatNumber(lines.horizontal, 0)} $sym (horizontal)',
            style: const pw.TextStyle(fontSize: 9)),
      ),
      // Line B: vertical ruler.
      pw.Positioned(
        left: left,
        top: top + 40,
        child: _ruler(vLen, step, horizontal: false),
      ),
      pw.Positioned(
        left: left + 16,
        top: top + 40 + vLen / 2,
        child: pw.Text('B: ${formatNumber(lines.vertical, 0)} $sym (vertical)',
            style: const pw.TextStyle(fontSize: 9)),
      ),
    ]),
  ));
  return doc.save();
}

pw.Widget _ruler(double length, double step, {required bool horizontal}) {
  const thickness = 10.0;
  final size = horizontal
      ? PdfPoint(length, thickness)
      : PdfPoint(thickness, length);
  return pw.SizedBox(
    width: size.x,
    height: size.y,
    child: pw.CustomPaint(
      size: size,
      painter: (canvas, s) {
        canvas
          ..setStrokeColor(PdfColors.black)
          ..setLineWidth(0.5);
        final ticks = (length / step).round();
        if (horizontal) {
          // PDF canvas origin is bottom-left.
          canvas
            ..moveTo(0, s.y / 2)
            ..lineTo(s.x, s.y / 2);
          for (var i = 0; i <= ticks; i++) {
            final x = math.min(i * step, s.x);
            final full = i == 0 || i == ticks;
            canvas
              ..moveTo(x, full ? 0 : s.y * 0.25)
              ..lineTo(x, full ? s.y : s.y * 0.75);
          }
        } else {
          canvas
            ..moveTo(s.x / 2, 0)
            ..lineTo(s.x / 2, s.y);
          for (var i = 0; i <= ticks; i++) {
            final y = s.y - math.min(i * step, s.y);
            final full = i == 0 || i == ticks;
            canvas
              ..moveTo(full ? 0 : s.x * 0.25, y)
              ..lineTo(full ? s.x : s.x * 0.75, y);
          }
        }
        canvas.strokePath();
      },
    ),
  );
}
