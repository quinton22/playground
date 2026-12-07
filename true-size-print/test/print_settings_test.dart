import 'package:flutter_test/flutter_test.dart';
import 'package:true_size_print/src/print_settings.dart';
import 'package:true_size_print/src/units.dart';

void main() {
  test('locked aspect ratio follows width and height edits', () {
    final s = PrintSettings(widthPt: 288, heightPt: 144); // 4 × 2 in
    final wider = s.withWidth(6);
    expect(wider.width, 6);
    expect(wider.height, 3);
    final taller = s.withHeight(4);
    expect(taller.width, 8);
  });

  test('unlocked aspect ratio edits one side only', () {
    final s = PrintSettings(widthPt: 288, heightPt: 144, lockAspect: false);
    final edited = s.withWidth(6);
    expect(edited.width, 6);
    expect(edited.height, 2);
  });

  test('edits are interpreted in the current unit', () {
    final s = PrintSettings(unit: LengthUnit.cm, lockAspect: false)
        .withWidth(10);
    expect(s.widthPt, closeTo(LengthUnit.cm.toPoints(10), 1e-9));
  });

  test('matchAspect keeps the width', () {
    final s = PrintSettings().matchAspect(1920, 1080);
    expect(s.width, 4);
    expect(s.height, closeTo(2.25, 1e-9));
  });

  test('calibration factor', () {
    expect(calibrationFactor(expected: 6, measured: 5.94), closeTo(1.0101, 1e-4));
    expect(calibrationFactor(expected: 6, measured: 0), 1);
  });

  test('effective DPI', () {
    expect(effectiveDpi(1200, 4 * pointsPerInch), 300);
  });
}
