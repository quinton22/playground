import 'package:flutter_test/flutter_test.dart';
import 'package:true_size_print/src/layout.dart';

const inch = 72.0;

LayoutRequest letter({
  required double w,
  required double h,
  int copies = 1,
  bool fillPage = false,
  bool allowRotation = true,
  double margin = 0.25 * inch,
  double gap = 0.125 * inch,
  double overlap = 0.25 * inch,
}) =>
    LayoutRequest(
      itemWidth: w,
      itemHeight: h,
      paperWidth: 8.5 * inch,
      paperHeight: 11 * inch,
      margin: margin,
      gap: gap,
      copies: copies,
      fillPage: fillPage,
      allowRotation: allowRotation,
      posterOverlap: overlap,
    );

void main() {
  group('grid layout', () {
    test('a single 4×4 in copy is centered at its exact size', () {
      final layout = computeLayout(letter(w: 4 * inch, h: 4 * inch));
      expect(layout.mode, LayoutMode.grid);
      expect(layout.pageCount, 1);
      expect(layout.placements, hasLength(1));
      final p = layout.placements.single;
      expect(p.frame, Box(2.25 * inch, 3.5 * inch, 4 * inch, 4 * inch));
      expect(p.source, Box(0, 0, 4 * inch, 4 * inch));
      expect(p.rotated, isFalse);
    });

    test('fill page packs as many as fit', () {
      // Printable 8 × 10.5 in, gap 1/8 in → 3 across, 4 down for 2.5 in.
      final layout = computeLayout(
          letter(w: 2.5 * inch, h: 2.5 * inch, fillPage: true));
      expect(layout.columns, 3);
      expect(layout.rows, 4);
      expect(layout.copies, 12);
      expect(layout.pageCount, 1);
      for (final p in layout.placements) {
        expect(p.frame.width, 2.5 * inch);
        expect(p.frame.height, 2.5 * inch);
        expect(p.frame.x, greaterThanOrEqualTo(0.25 * inch - 1e-9));
        expect(p.frame.right, lessThanOrEqualTo(8.25 * inch + 1e-9));
        expect(p.frame.bottom, lessThanOrEqualTo(10.75 * inch + 1e-9));
      }
    });

    test('copies never overlap and keep the gap', () {
      final layout = computeLayout(
          letter(w: 2 * inch, h: 3 * inch, copies: 6));
      final frames = layout.placements.map((p) => p.frame).toList();
      for (var i = 0; i < frames.length; i++) {
        for (var j = i + 1; j < frames.length; j++) {
          final a = frames[i], b = frames[j];
          final separated = a.right + 0.125 * inch <= b.x + 1e-6 ||
              b.right + 0.125 * inch <= a.x + 1e-6 ||
              a.bottom + 0.125 * inch <= b.y + 1e-6 ||
              b.bottom + 0.125 * inch <= a.y + 1e-6;
          expect(separated, isTrue, reason: '$a overlaps $b');
        }
      }
    });

    test('extra copies flow onto more pages', () {
      final layout =
          computeLayout(letter(w: 4 * inch, h: 5 * inch, copies: 5));
      // Two 4 in items need 8.125 in with the gap but only 8 in is
      // printable, so 1 × 2 fit upright (rotated is also 1 × 2).
      expect(layout.perPage, 2);
      expect(layout.pageCount, 3);
      expect(layout.onPage(2), hasLength(1));
    });

    test('an item that fits exactly is accepted', () {
      final layout = computeLayout(letter(w: 8 * inch, h: 10.5 * inch));
      expect(layout.mode, LayoutMode.grid);
      expect(layout.placements.single.frame,
          Box(0.25 * inch, 0.25 * inch, 8 * inch, 10.5 * inch));
    });

    test('rotates a wide item that only fits sideways', () {
      final layout = computeLayout(letter(w: 10 * inch, h: 6 * inch));
      expect(layout.mode, LayoutMode.grid);
      expect(layout.rotated, isTrue);
      final p = layout.placements.single;
      expect(p.frame.width, 6 * inch);
      expect(p.frame.height, 10 * inch);
    });

    test('does not rotate when rotation is disabled', () {
      final layout = computeLayout(
          letter(w: 10 * inch, h: 6 * inch, allowRotation: false));
      expect(layout.mode, LayoutMode.poster);
      expect(layout.rotated, isFalse);
    });

    test('keeps a single copy upright when it fits upright', () {
      // 4 × 2 in fits more copies sideways, but one copy needs no rotation.
      final layout = computeLayout(letter(w: 4 * inch, h: 2 * inch));
      expect(layout.rotated, isFalse);
    });

    test('rotates when that needs fewer sheets', () {
      // 4 × 2 in: 5 per sheet upright, 6 rotated. 6 copies → 1 sheet rotated.
      final six = computeLayout(letter(w: 4 * inch, h: 2 * inch, copies: 6));
      expect(six.rotated, isTrue);
      expect(six.pageCount, 1);
      // 5 copies fit upright on one sheet either way.
      final five = computeLayout(letter(w: 4 * inch, h: 2 * inch, copies: 5));
      expect(five.rotated, isFalse);
    });

    test('fill page rotates when that fits more copies', () {
      // Upright 3.5 × 2 in: 2 across × 5 down = 10. Rotated 2 × 3.5:
      // 3 across × 2 down = 6. Upright wins.
      final upright = computeLayout(
          letter(w: 3.5 * inch, h: 2 * inch, fillPage: true));
      expect(upright.rotated, isFalse);
      expect(upright.perPage, 10);

      // Upright 5 × 2.5 in: 1 × 4 = 4. Rotated 2.5 × 5: 3 × 2 = 6.
      final rotated = computeLayout(
          letter(w: 5 * inch, h: 2.5 * inch, fillPage: true));
      expect(rotated.rotated, isTrue);
      expect(rotated.perPage, 6);
    });
  });

  group('poster layout', () {
    test('splits an oversized item into overlapping tiles', () {
      final layout = computeLayout(letter(
          w: 20 * inch, h: 20 * inch, allowRotation: false));
      expect(layout.mode, LayoutMode.poster);
      // Step is 8 - 0.25 = 7.75 in wide, 10.25 in tall.
      expect(layout.columns, 3);
      expect(layout.rows, 2);
      expect(layout.pageCount, 6);

      // Tiles cover the whole item.
      var coveredRight = 0.0, coveredBottom = 0.0;
      for (final p in layout.placements) {
        expect(p.frame.x, 0.25 * inch);
        expect(p.frame.y, 0.25 * inch);
        expect(p.frame.width, p.source.width);
        expect(p.frame.height, p.source.height);
        if (p.source.right > coveredRight) coveredRight = p.source.right;
        if (p.source.bottom > coveredBottom) coveredBottom = p.source.bottom;
      }
      expect(coveredRight, closeTo(20 * inch, 1e-9));
      expect(coveredBottom, closeTo(20 * inch, 1e-9));

      // Neighbouring tiles overlap by exactly the requested amount.
      final first = layout.placements[0];
      final second = layout.placements[1];
      expect(first.source.right - second.source.x, closeTo(0.25 * inch, 1e-9));
    });

    test('repeats the tile set for each copy', () {
      final layout = computeLayout(letter(
          w: 12 * inch, h: 10 * inch, copies: 2, allowRotation: false));
      expect(layout.pageCount, 4);
      expect(layout.placements.map((p) => p.page), [0, 1, 2, 3]);
    });

    test('rotates when that needs fewer sheets', () {
      // 16 × 10 in: upright 3 × 1 = 3 sheets; rotated 10 × 16: 2 × 2 = 4.
      final a = computeLayout(letter(w: 16 * inch, h: 10 * inch));
      expect(a.pageCount, 3);
      expect(a.rotated, isFalse);
      // 10 × 16 in: upright 2 × 2 = 4; rotated 16 × 10: 3 × 1 = 3.
      final b = computeLayout(letter(w: 10 * inch, h: 16 * inch));
      expect(b.pageCount, 3);
      expect(b.rotated, isTrue);
    });
  });

  group('fitImage', () {
    test('stretch fills the box', () {
      expect(
          fitImage(
              boxWidth: 100, boxHeight: 50, imageWidth: 10, imageHeight: 10,
              mode: FitMode.stretch),
          const Box(0, 0, 100, 50));
    });

    test('contain letterboxes', () {
      expect(
          fitImage(
              boxWidth: 100, boxHeight: 50, imageWidth: 10, imageHeight: 10,
              mode: FitMode.contain),
          const Box(25, 0, 50, 50));
    });

    test('cover overflows and centers', () {
      expect(
          fitImage(
              boxWidth: 100, boxHeight: 50, imageWidth: 10, imageHeight: 10,
              mode: FitMode.cover),
          const Box(0, -25, 100, 100));
    });
  });

  test('rejects margins larger than the paper', () {
    expect(
      () => computeLayout(letter(w: inch, h: inch, margin: 5 * inch)),
      throwsA(isA<LayoutException>()),
    );
  });
}
