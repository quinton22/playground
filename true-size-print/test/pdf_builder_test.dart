import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:true_size_print/src/calibration.dart';
import 'package:true_size_print/src/layout.dart';
import 'package:true_size_print/src/paper.dart';
import 'package:true_size_print/src/pdf_builder.dart';
import 'package:true_size_print/src/print_settings.dart';
import 'package:true_size_print/src/print_source.dart';
import 'package:true_size_print/src/text_box.dart';
import 'package:true_size_print/src/units.dart';

PrintSource pngSource(int w, int h) => PrintSource(
      name: 'test.png',
      kind: SourceKind.image,
      imageBytes:
          Uint8List.fromList(img.encodePng(img.Image(width: w, height: h))),
      pixelWidth: w,
      pixelHeight: h,
    );

Future<String> pdfText(PrintSource source, PrintSettings settings,
        {PdfPageFormat? format}) async =>
    latin1.decode(await buildPrintPdf(
        source: source, settings: settings, format: format, compress: false));

/// Image placement matrices ("w 0 0 h x y cm /I.. Do") in the PDF.
List<List<double>> imageDraws(String pdf) => RegExp(
        r'([\d.-]+) ([\d.-]+) ([\d.-]+) ([\d.-]+) ([\d.-]+) ([\d.-]+) cm /I\d+ Do')
    .allMatches(pdf)
    .map((m) => [for (var i = 1; i <= 6; i++) double.parse(m.group(i)!)])
    .toList();

int pageCount(String pdf) => RegExp(r'/Type/Page\b').allMatches(pdf).length;

void main() {
  test('draws a 4 × 4 in image at exactly 288 × 288 pt', () async {
    final pdf = await pdfText(pngSource(400, 400), PrintSettings());
    expect(pdf, contains('/MediaBox[0 0 612 792]'));
    final draws = imageDraws(pdf);
    expect(draws, hasLength(1));
    expect(draws.single[0], 288); // width
    expect(draws.single[3], 288); // height
  });

  test('millimeter sizes are exact too', () async {
    final settings = PrintSettings(
      widthPt: LengthUnit.mm.toPoints(35),
      heightPt: LengthUnit.mm.toPoints(45),
      unit: LengthUnit.mm,
    );
    final draws = imageDraws(await pdfText(pngSource(350, 450), settings));
    expect(draws.single[0], closeTo(99.213, 0.001));
    expect(draws.single[3], closeTo(127.559, 0.001));
  });

  test('fill page produces one image per copy', () async {
    final settings = PrintSettings(
        widthPt: 2 * pointsPerInch, heightPt: 2 * pointsPerInch, fillPage: true);
    final pdf = await pdfText(pngSource(100, 100), settings);
    final expected = computeLayout(settings.layoutRequest()).copies;
    expect(imageDraws(pdf), hasLength(expected));
    expect(pageCount(pdf), 1);
  });

  test('poster mode emits one page per tile, image always full size',
      () async {
    final settings = PrintSettings(
        widthPt: 20 * pointsPerInch,
        heightPt: 20 * pointsPerInch,
        allowRotation: false);
    final pdf = await pdfText(pngSource(100, 100), settings);
    expect(pageCount(pdf), 6);
    for (final d in imageDraws(pdf)) {
      expect(d[0], 20 * pointsPerInch);
      expect(d[3], 20 * pointsPerInch);
    }
    expect(pdf, contains('(Tile)'));
  });

  test('contain mode letterboxes the image inside the box', () async {
    final settings = PrintSettings(
        widthPt: 4 * pointsPerInch,
        heightPt: 2 * pointsPerInch,
        fit: FitMode.contain);
    final d = imageDraws(await pdfText(pngSource(100, 100), settings)).single;
    expect(d[0], 144);
    expect(d[3], 144);
  });

  test('calibration scales the drawn size', () async {
    final settings = PrintSettings(calibrationX: 1.02, calibrationY: 0.98);
    final d = imageDraws(await pdfText(pngSource(10, 10), settings)).single;
    expect(d[0], closeTo(288 * 1.02, 0.001));
    expect(d[3], closeTo(288 * 0.98, 0.001));
  });

  test('uses the print dialog paper in the chosen orientation', () async {
    final settings = PrintSettings(landscape: true);
    final pdf =
        await pdfText(pngSource(10, 10), settings, format: PdfPageFormat.a4);
    expect(pdf, contains('/MediaBox[0 0 841.88976 595.27559]'));
  });

  test('calibration sheet fits whole units on the paper', () async {
    final letter = paperPresets.first;
    final lines = calibrationLinesFor(letter, LengthUnit.inch);
    expect(lines.horizontal, 6);
    expect(lines.vertical, 8);
    final metric = calibrationLinesFor(letter, LengthUnit.mm);
    expect(metric.unit, LengthUnit.cm);
    expect(metric.horizontal, 15);
    final bytes = await buildCalibrationPdf(letter, LengthUnit.inch);
    expect(bytes.length, greaterThan(100));
  });

  test('custom paper sets the page size', () async {
    final settings =
        PrintSettings(paper: PaperSize.custom(5 * 72, 8 * 72), marginPt: 18);
    final pdf = await pdfText(pngSource(100, 100), settings);
    expect(pdf, contains('/MediaBox[0 0 360 576]'));
  });

  test('text boxes are drawn with their font size and color', () async {
    final settings = PrintSettings(textBoxes: const [
      TextBoxSpec(
          id: 1, text: 'Hello', fontSize: 30, colorValue: 0xFFFF0000),
    ]);
    final pdf = await pdfText(pngSource(100, 100), settings);
    expect(pdf, contains('[(Hello)]TJ'));
    expect(pdf, contains('1 0 0 rg')); // red
    expect(pdf, matches(RegExp(r'/F\d+ 30 Tf')));
  });

  test('a rotated text box adds a rotation matrix', () async {
    final plain = await pdfText(
        pngSource(100, 100),
        PrintSettings(textBoxes: const [TextBoxSpec(id: 1, text: 'Hi')]));
    final rotated = await pdfText(
        pngSource(100, 100),
        PrintSettings(textBoxes: const [
          TextBoxSpec(id: 1, text: 'Hi', rotationDeg: 90)
        ]));
    // 90° clockwise on screen is [0 -1 1 0] in PDF's y-up space.
    final turn = RegExp(r'0 -1 1 0 [\d.-]+ [\d.-]+ cm');
    expect(turn.hasMatch(rotated), isTrue);
    expect(turn.hasMatch(plain), isFalse);
  });

  test('text outside Latin-1 does not break the PDF', () async {
    final settings = PrintSettings(
        textBoxes: const [TextBoxSpec(id: 1, text: 'Caf\u00e9 \u4e2d')]);
    final pdf = await pdfText(pngSource(100, 100), settings);
    expect(pdf, contains('[(Caf'));
    expect(pdf, contains('?'));
  });

  test('text boxes are skipped on poster tiles', () async {
    final settings = PrintSettings(
      widthPt: 20 * 72,
      heightPt: 20 * 72,
      textBoxes: const [TextBoxSpec(id: 1, text: 'Hello')],
    );
    final pdf = await pdfText(pngSource(100, 100), settings);
    expect(pdf, isNot(contains('[(Hello)]TJ')));
  });
}
