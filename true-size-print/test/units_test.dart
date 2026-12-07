import 'package:flutter_test/flutter_test.dart';
import 'package:true_size_print/src/paper.dart';
import 'package:true_size_print/src/units.dart';

void main() {
  group('LengthUnit', () {
    test('converts to PDF points', () {
      expect(LengthUnit.inch.toPoints(4), 288);
      expect(LengthUnit.mm.toPoints(25.4), closeTo(72, 1e-9));
      expect(LengthUnit.cm.toPoints(2.54), closeTo(72, 1e-9));
    });

    test('converts between units', () {
      expect(LengthUnit.inch.convert(1, LengthUnit.mm), closeTo(25.4, 1e-9));
      expect(LengthUnit.cm.convert(10, LengthUnit.inch),
          closeTo(3.937007874, 1e-9));
    });
  });

  group('parseLength', () {
    test('parses decimals', () {
      expect(parseLength('4'), 4);
      expect(parseLength(' 4.25 '), 4.25);
      expect(parseLength('.5'), 0.5);
    });

    test('parses fractions and mixed numbers', () {
      expect(parseLength('3/8'), 0.375);
      expect(parseLength('4 1/4'), 4.25);
    });

    test('rejects invalid, zero and negative input', () {
      expect(parseLength(''), isNull);
      expect(parseLength('abc'), isNull);
      expect(parseLength('0'), isNull);
      expect(parseLength('-2'), isNull);
      expect(parseLength('1/0'), isNull);
    });
  });

  test('formatLength trims trailing zeros', () {
    expect(formatLength(4, LengthUnit.inch), '4 in');
    expect(formatLength(10.16, LengthUnit.cm), '10.16 cm');
    expect(formatLength(101.6, LengthUnit.mm, withSymbol: false), '101.6');
    expect(formatLength(3.14159, LengthUnit.inch), '3.142 in');
  });

  group('PaperSize', () {
    test('letter is 612 × 792 pt', () {
      final letter = paperPresets.firstWhere((p) => p.name == 'US Letter');
      expect(letter.widthPt, 612);
      expect(letter.heightPt, 792);
    });

    test('orients', () {
      final a4 = paperPresets.firstWhere((p) => p.name == 'A4');
      final landscape = a4.oriented(landscape: true);
      expect(landscape.width, greaterThan(landscape.height));
      expect(landscape.width, closeTo(841.89, 0.01));
    });
  });
}
