import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../src/calibration.dart';
import '../src/print_controller.dart';
import '../src/print_settings.dart';
import '../src/units.dart';
import 'length_field.dart';

/// Two-step printer calibration: print a sheet with rulers of known length,
/// then type in what they actually measure.
class CalibrationDialog extends StatefulWidget {
  const CalibrationDialog({super.key, required this.controller});

  final PrintController controller;

  static Future<void> show(BuildContext context, PrintController controller) =>
      showDialog(
        context: context,
        builder: (_) => CalibrationDialog(controller: controller),
      );

  @override
  State<CalibrationDialog> createState() => _CalibrationDialogState();
}

class _CalibrationDialogState extends State<CalibrationDialog> {
  late final CalibrationLines _lines;
  late double _measuredA;
  late double _measuredB;

  PrintSettings get _settings => widget.controller.settings;

  @override
  void initState() {
    super.initState();
    _lines = calibrationLinesFor(_settings.paper, _settings.unit);
    // Start from what the current calibration implies.
    _measuredA = _lines.unit.toPoints(_lines.horizontal) / _settings.calibrationX;
    _measuredB = _lines.unit.toPoints(_lines.vertical) / _settings.calibrationY;
  }

  Future<void> _printSheet() async {
    await Printing.layoutPdf(
      name: 'Printer calibration',
      format: _toFormat(),
      onLayout: (format) =>
          buildCalibrationPdf(_settings.paper, _settings.unit, format: format),
    );
  }

  PdfPageFormat _toFormat() {
    final sheet = _settings.paper.oriented(landscape: false);
    return PdfPageFormat(sheet.width, sheet.height);
  }

  void _save() {
    final expectedA = _lines.unit.toPoints(_lines.horizontal);
    final expectedB = _lines.unit.toPoints(_lines.vertical);
    widget.controller.update((s) => s.copyWith(
          calibrationX:
              calibrationFactor(expected: expectedA, measured: _measuredA),
          calibrationY:
              calibrationFactor(expected: expectedB, measured: _measuredB),
        ));
    Navigator.of(context).pop();
  }

  void _reset() {
    widget.controller
        .update((s) => s.copyWith(calibrationX: 1, calibrationY: 1));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final unit = _lines.unit;
    final a = formatLength(_lines.horizontal, unit);
    final b = formatLength(_lines.vertical, unit);
    return AlertDialog(
      title: const Text('Calibrate printer'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Most printers print exactly at 100%. If yours is slightly '
                'off, calibrating corrects every future print.',
              ),
              const SizedBox(height: 16),
              Text('1. Print the calibration sheet',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text('Choose "Actual size" / 100% scale in the print dialog. '
                  'Line A should be $a, line B $b.'),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _printSheet,
                icon: const Icon(Icons.print_outlined),
                label: const Text('Print calibration sheet'),
              ),
              const SizedBox(height: 16),
              Text('2. Measure the lines and enter what you get',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 12),
              LengthField(
                label: 'Line A measures',
                valuePt: _measuredA,
                unit: unit,
                onChanged: (v) => setState(() => _measuredA = v),
              ),
              const SizedBox(height: 12),
              LengthField(
                label: 'Line B measures',
                valuePt: _measuredB,
                unit: unit,
                onChanged: (v) => setState(() => _measuredB = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _reset, child: const Text('Reset')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
