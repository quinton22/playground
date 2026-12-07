import 'dart:typed_data';

/// What kind of file the user picked.
enum SourceKind { image, pdf }

/// A picked file, ready to place on paper.
///
/// [imageBytes] is always a PNG or JPEG bitmap (PDF pages are rasterized, and
/// other image formats are converted when loaded).
class PrintSource {
  const PrintSource({
    required this.name,
    required this.kind,
    required this.imageBytes,
    required this.pixelWidth,
    required this.pixelHeight,
    this.pdfBytes,
    this.pdfPageIndex = 0,
    this.pdfPageCount = 1,
    this.naturalWidthPt,
    this.naturalHeightPt,
  });

  final String name;
  final SourceKind kind;
  final Uint8List imageBytes;
  final int pixelWidth;
  final int pixelHeight;

  /// Original document, kept so another page can be selected.
  final Uint8List? pdfBytes;
  final int pdfPageIndex;
  final int pdfPageCount;

  /// Physical size the source declares (PDF pages have one, plain images
  /// usually don't).
  final double? naturalWidthPt;
  final double? naturalHeightPt;

  bool get hasNaturalSize => naturalWidthPt != null && naturalHeightPt != null;

  double get aspectRatio => pixelWidth / pixelHeight;
}
