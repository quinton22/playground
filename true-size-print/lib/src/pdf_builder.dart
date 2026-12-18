import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'layout.dart';
import 'print_settings.dart';
import 'print_source.dart';
import 'text_box.dart';
import 'units.dart';

const _guideColor = PdfColor(0.6, 0.6, 0.6);
const _guideWidth = 0.4;

/// Sheet size for a print job. When the print dialog hands us a [format]
/// (the user may have picked different paper there) that paper is used, in
/// the orientation chosen in the app; otherwise the app's own paper is.
({double width, double height}) sheetSize(
    PrintSettings settings, PdfPageFormat? format) {
  if (format == null) return settings.orientedPaper;
  final short = math.min(format.width, format.height);
  final long = math.max(format.width, format.height);
  return settings.landscape
      ? (width: long, height: short)
      : (width: short, height: long);
}

/// Lays out [source] according to [settings] and returns the PDF bytes.
///
/// Every element is placed at an exact size in points, so printing the PDF
/// at 100% ("Actual size", no "Fit to page") gives the requested real-world
/// size.
Future<Uint8List> buildPrintPdf({
  required PrintSource source,
  required PrintSettings settings,
  PdfPageFormat? format,
  bool compress = true,
}) async {
  final sheet = sheetSize(settings, format);
  final layout = computeLayout(
      settings.layoutRequest(paperWidth: sheet.width, paperHeight: sheet.height));
  final image = pw.MemoryImage(source.imageBytes);
  final pageFormat = PdfPageFormat(sheet.width, sheet.height);

  final doc = pw.Document(
    title: source.name,
    creator: 'True Size Print',
    compress: compress,
  );

  for (var page = 0; page < layout.pageCount; page++) {
    final placements = layout.onPage(page).toList();
    doc.addPage(pw.Page(
      pageFormat: pageFormat,
      margin: pw.EdgeInsets.zero,
      build: (context) => pw.SizedBox(
        width: sheet.width,
        height: sheet.height,
        child: pw.Stack(
          children: [
            for (final p in placements)
              _placementWidget(p, image, source, settings),
            if (layout.mode == LayoutMode.poster)
              _tileLabel(placements.first, layout, sheet.height, settings),
            if (layout.mode == LayoutMode.grid)
              for (final box in settings.textBoxes) _textBoxWidget(box),
            if (settings.scaleBar)
              ..._scaleBar(settings, sheet.width, sheet.height),
          ],
        ),
      ),
    ));
  }

  return doc.save();
}

pw.Widget _placementWidget(
  Placement p,
  pw.ImageProvider image,
  PrintSource source,
  PrintSettings settings,
) {
  final itemW = settings.calibratedWidthPt;
  final itemH = settings.calibratedHeightPt;
  final imageRect = fitImage(
    boxWidth: itemW,
    boxHeight: itemH,
    imageWidth: source.pixelWidth.toDouble(),
    imageHeight: source.pixelHeight.toDouble(),
    mode: settings.fit,
  );

  // The item at its real size, in its own (unrotated) coordinates.
  pw.Widget item = pw.SizedBox(
    width: itemW,
    height: itemH,
    child: pw.Stack(
      overflow: pw.Overflow.clip,
      children: [
        pw.Positioned(
          left: imageRect.x,
          top: imageRect.y,
          child: pw.Image(
            image,
            width: imageRect.width,
            height: imageRect.height,
            fit: pw.BoxFit.fill,
          ),
        ),
      ],
    ),
  );
  if (p.rotated) {
    item = pw.Transform.rotateBox(angle: -math.pi / 2, child: item);
  }

  final orientedW = p.rotated ? itemH : itemW;
  final orientedH = p.rotated ? itemW : itemH;
  final showGuide = settings.cutGuides && p.tileRow == null;

  return pw.Positioned(
    left: p.frame.x,
    top: p.frame.y,
    child: pw.SizedBox(
      width: p.frame.width,
      height: p.frame.height,
      child: pw.Stack(
        overflow: pw.Overflow.clip,
        children: [
          pw.Positioned(
            left: -p.source.x,
            top: -p.source.y,
            child: pw.SizedBox(width: orientedW, height: orientedH, child: item),
          ),
          if (showGuide)
            pw.Positioned.fill(
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _guideColor, width: _guideWidth),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

pw.Widget _tileLabel(Placement p, PrintLayout layout, double sheetHeight,
    PrintSettings settings) {
  final overlap = formatLength(
      settings.unit.fromPoints(settings.overlapPt), settings.unit);
  final text = 'Tile row ${p.tileRow! + 1}/${layout.rows}, '
      'column ${p.tileColumn! + 1}/${layout.columns}'
      '${settings.overlapPt > 0 ? '  -  overlap $overlap' : ''}';
  return pw.Positioned(
    right: settings.marginPt,
    top: math.max(0, settings.marginPt / 2 - 3.5),
    child: pw.Text(text,
        style: const pw.TextStyle(fontSize: 6, color: _guideColor)),
  );
}

// Note: text drawn into the PDF uses the built-in Helvetica font, which only
// covers Latin-1, so keep it ASCII.

/// A reference bar of a known length drawn in the bottom margin.
List<pw.Widget> _scaleBar(PrintSettings settings, double sheetW, double sheetH) {
  final margin = settings.marginPt;
  if (margin < 12) return const [];
  final metric = settings.unit != LengthUnit.inch;
  final lengthPt =
      metric ? LengthUnit.cm.toPoints(2) : LengthUnit.inch.toPoints(1);
  final label = metric ? '2 cm' : '1 in';
  final y = sheetH - margin / 2;
  const tick = 4.0;

  return [
    pw.Positioned(
      left: margin,
      top: y - tick / 2,
      child: pw.SizedBox(
        width: lengthPt,
        height: tick,
        child: pw.CustomPaint(
          size: PdfPoint(lengthPt, tick),
          painter: (canvas, size) {
            canvas
              ..setStrokeColor(PdfColors.black)
              ..setLineWidth(0.5)
              ..moveTo(0, size.y / 2)
              ..lineTo(size.x, size.y / 2)
              ..moveTo(0, 0)
              ..lineTo(0, size.y)
              ..moveTo(size.x, 0)
              ..lineTo(size.x, size.y)
              ..strokePath();
          },
        ),
      ),
    ),
    pw.Positioned(
      left: margin + lengthPt + 4,
      top: y - 3.5,
      child: pw.Text('$label scale check',
          style: const pw.TextStyle(fontSize: 6, color: _guideColor)),
    ),
  ];
}

PdfColor _pdfColor(int argb) => PdfColor.fromInt(argb | 0xFF000000);

/// A text box at its exact position and size, turned around its center.
///
/// Built-in Helvetica only covers Latin-1; characters outside it are
/// replaced with "?" so the PDF never fails to build.
pw.Widget _textBoxWidget(TextBoxSpec box) {
  final text = box.text.runes
      .map((r) => r < 256 ? String.fromCharCode(r) : '?')
      .join();
  final align = switch (box.align) {
    TextBoxAlign.left => pw.TextAlign.left,
    TextBoxAlign.center => pw.TextAlign.center,
    TextBoxAlign.right => pw.TextAlign.right,
  };
  pw.Widget child = pw.SizedBox(
    width: box.widthPt,
    height: box.heightPt,
    child: pw.Stack(
      overflow: pw.Overflow.visible,
      children: [
        pw.Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: pw.Text(
            text,
            textAlign: align,
            style: pw.TextStyle(
              font: _fontFor(box),
              fontSize: box.fontSize,
              color: _pdfColor(box.colorValue),
            ),
          ),
        ),
      ],
    ),
  );
  if (box.rotationDeg % 360 != 0) {
    // Transform.rotate turns around the center; the layout box stays put.
    child = pw.Transform.rotate(angle: -box.rotationRad, child: child);
  }
  return pw.Positioned(left: box.xPt, top: box.yPt, child: child);
}

pw.Font _fontFor(TextBoxSpec box) => box.bold
    ? (box.italic ? pw.Font.helveticaBoldOblique() : pw.Font.helveticaBold())
    : (box.italic ? pw.Font.helveticaOblique() : pw.Font.helvetica());
