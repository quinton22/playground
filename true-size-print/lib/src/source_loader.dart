import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:printing/printing.dart';

import 'print_source.dart';
import 'units.dart';

/// Resolution PDF pages are rasterized at. 300 DPI is print quality for
/// pages printed at (or below) their natural size.
const double pdfRasterDpi = 300;

/// Thrown when a picked file can't be used.
class SourceLoadException implements Exception {
  SourceLoadException(this.message);
  final String message;
  @override
  String toString() => message;
}

bool isPdf(Uint8List bytes) =>
    bytes.length > 4 &&
    bytes[0] == 0x25 && // %
    bytes[1] == 0x50 && // P
    bytes[2] == 0x44 && // D
    bytes[3] == 0x46; // F

bool isPng(Uint8List bytes) =>
    bytes.length > 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;

bool isJpeg(Uint8List bytes) =>
    bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;

/// Loads an image (PNG, JPEG, GIF, WebP, BMP, HEIC where the platform
/// supports it…) or a PDF.
Future<PrintSource> loadSource(String name, Uint8List bytes) {
  if (isPdf(bytes)) return loadPdfPage(name, bytes, 0);
  return loadImage(name, bytes);
}

Future<PrintSource> loadImage(String name, Uint8List bytes) async {
  final ui.Image image;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    image = (await codec.getNextFrame()).image;
  } catch (_) {
    throw SourceLoadException(
        'Could not read "$name". Pick a PNG, JPEG or other image, or a PDF.');
  }

  var printable = bytes;
  if (!isPng(bytes) && !isJpeg(bytes)) {
    // The PDF writer embeds PNG/JPEG directly; convert everything else.
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw SourceLoadException('Could not convert "$name" for printing.');
    }
    printable = data.buffer.asUint8List();
  }

  final source = PrintSource(
    name: name,
    kind: SourceKind.image,
    imageBytes: printable,
    pixelWidth: image.width,
    pixelHeight: image.height,
  );
  image.dispose();
  return source;
}

/// Rasterizes page [pageIndex] (zero based) of a PDF.
Future<PrintSource> loadPdfPage(
    String name, Uint8List pdf, int pageIndex) async {
  try {
    // Cheap low-resolution pass just to count pages.
    final pageCount = await Printing.raster(pdf, dpi: 1).length;
    if (pageCount == 0) throw SourceLoadException('"$name" has no pages.');
    final index = pageIndex.clamp(0, pageCount - 1);

    final raster =
        await Printing.raster(pdf, pages: [index], dpi: pdfRasterDpi).first;
    final png = await raster.toPng();
    return PrintSource(
      name: name,
      kind: SourceKind.pdf,
      imageBytes: png,
      pixelWidth: raster.width,
      pixelHeight: raster.height,
      pdfBytes: pdf,
      pdfPageIndex: index,
      pdfPageCount: pageCount,
      naturalWidthPt: raster.width / pdfRasterDpi * pointsPerInch,
      naturalHeightPt: raster.height / pdfRasterDpi * pointsPerInch,
    );
  } on SourceLoadException {
    rethrow;
  } catch (e) {
    throw SourceLoadException('Could not open PDF "$name": $e');
  }
}
