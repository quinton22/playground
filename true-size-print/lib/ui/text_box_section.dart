import 'package:material_ui/material_ui.dart';

import '../src/print_controller.dart';
import '../src/text_box.dart';
import '../src/units.dart';
import 'length_field.dart';

/// Swatches offered for text color.
const List<int> textColorChoices = [
  0xFF000000,
  0xFF616161,
  0xFFD32F2F,
  0xFFEF6C00,
  0xFFF9A825,
  0xFF2E7D32,
  0xFF1565C0,
  0xFF6A1B9A,
  0xFFC2185B,
  0xFFFFFFFF,
];

/// Add, edit, and remove text boxes placed on the sheet.
class TextBoxSection extends StatelessWidget {
  const TextBoxSection({super.key, required this.controller});

  final PrintController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.settings;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('5. Text boxes',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Placed on the sheet, measured from its top-left corner, and '
              'printed on every sheet. Not drawn on poster tiles.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            for (final box in s.textBoxes) ...[
              _TextBoxEditor(
                key: ValueKey('textBox${box.id}'),
                box: box,
                unit: s.unit,
                controller: controller,
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.tonalIcon(
              onPressed: controller.addTextBox,
              icon: const Icon(Icons.text_fields),
              label: const Text('Add text box'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextBoxEditor extends StatefulWidget {
  const _TextBoxEditor({
    super.key,
    required this.box,
    required this.unit,
    required this.controller,
  });

  final TextBoxSpec box;
  final LengthUnit unit;
  final PrintController controller;

  @override
  State<_TextBoxEditor> createState() => _TextBoxEditorState();
}

class _TextBoxEditorState extends State<_TextBoxEditor> {
  late final TextEditingController _text;
  late final TextEditingController _hex;

  TextBoxSpec get box => widget.box;

  static String _hexOf(int v) =>
      (v & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: box.text);
    _hex = TextEditingController(text: _hexOf(box.colorValue));
  }

  @override
  void didUpdateWidget(_TextBoxEditor old) {
    super.didUpdateWidget(old);
    // Keep the hex field in step when a swatch is tapped.
    final typed = int.tryParse(_hex.text, radix: 16);
    if (typed != (box.colorValue & 0xFFFFFF)) {
      _hex.text = _hexOf(box.colorValue);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _hex.dispose();
    super.dispose();
  }

  void _edit(TextBoxSpec Function(TextBoxSpec b) change) =>
      widget.controller.updateTextBox(box.id, change);

  @override
  Widget build(BuildContext context) {
    final unit = widget.unit;
    final scheme = Theme.of(context).colorScheme;
    final preview = box.text.trim().isEmpty ? 'Empty text box' : box.text.trim();
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(Icons.text_fields, color: Color(box.colorValue)),
        title: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          tooltip: 'Delete text box',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => widget.controller.removeTextBox(box.id),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          TextField(
            controller: _text,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Text',
              helperText: 'Latin characters only; others print as ?',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (t) => _edit((b) => b.copyWith(text: t)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Font size'),
              IconButton.outlined(
                tooltip: 'Smaller text',
                icon: const Icon(Icons.remove),
                onPressed: box.fontSize > 4
                    ? () => _edit((b) => b.copyWith(fontSize: b.fontSize - 1))
                    : null,
              ),
              SizedBox(
                width: 56,
                child: Text('${_trim(box.fontSize)} pt',
                    key: ValueKey('fontSize${box.id}'),
                    textAlign: TextAlign.center),
              ),
              IconButton.outlined(
                tooltip: 'Larger text',
                icon: const Icon(Icons.add),
                onPressed: box.fontSize < 400
                    ? () => _edit((b) => b.copyWith(fontSize: b.fontSize + 1))
                    : null,
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Bold',
                isSelected: box.bold,
                icon: const Icon(Icons.format_bold),
                onPressed: () => _edit((b) => b.copyWith(bold: !b.bold)),
              ),
              IconButton(
                tooltip: 'Italic',
                isSelected: box.italic,
                icon: const Icon(Icons.format_italic),
                onPressed: () => _edit((b) => b.copyWith(italic: !b.italic)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SegmentedButton<TextBoxAlign>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                  value: TextBoxAlign.left,
                  icon: Icon(Icons.format_align_left),
                  tooltip: 'Align left'),
              ButtonSegment(
                  value: TextBoxAlign.center,
                  icon: Icon(Icons.format_align_center),
                  tooltip: 'Align center'),
              ButtonSegment(
                  value: TextBoxAlign.right,
                  icon: Icon(Icons.format_align_right),
                  tooltip: 'Align right'),
            ],
            selected: {box.align},
            onSelectionChanged: (v) => _edit((b) => b.copyWith(align: v.first)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final c in textColorChoices)
                Semantics(
                  button: true,
                  label: 'Text color ${_hexOf(c)}',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _edit((b) => b.copyWith(colorValue: c)),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: box.colorValue == c
                              ? scheme.primary
                              : scheme.outlineVariant,
                          width: box.colorValue == c ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: 120,
                child: TextField(
                  key: ValueKey('hex${box.id}'),
                  controller: _hex,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: 'Hex color',
                    prefixText: '#',
                    counterText: '',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (t) {
                    final v = t.length == 6 ? int.tryParse(t, radix: 16) : null;
                    if (v != null) {
                      _edit((b) => b.copyWith(colorValue: 0xFF000000 | v));
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Rotation'),
              Expanded(
                child: Slider(
                  min: -180,
                  max: 180,
                  divisions: 72,
                  value: _wrap(box.rotationDeg),
                  label: '${_trim(_wrap(box.rotationDeg))}°',
                  onChanged: (v) => _edit((b) => b.copyWith(rotationDeg: v)),
                ),
              ),
              SizedBox(
                width: 48,
                child: Text('${_trim(_wrap(box.rotationDeg))}°',
                    key: ValueKey('rotation${box.id}'),
                    textAlign: TextAlign.end),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final d in const [0.0, 90.0, 180.0, -90.0])
                ActionChip(
                  label: Text('${d.round()}°'),
                  onPressed: () => _edit((b) => b.copyWith(rotationDeg: d)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LengthField(
                  key: ValueKey('x${box.id}'),
                  label: 'Left',
                  valuePt: box.xPt,
                  unit: unit,
                  allowZero: true,
                  onChanged: (pt) => _edit((b) => b.copyWith(xPt: pt)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LengthField(
                  key: ValueKey('y${box.id}'),
                  label: 'Top',
                  valuePt: box.yPt,
                  unit: unit,
                  allowZero: true,
                  onChanged: (pt) => _edit((b) => b.copyWith(yPt: pt)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LengthField(
                  key: ValueKey('w${box.id}'),
                  label: 'Box width',
                  valuePt: box.widthPt,
                  unit: unit,
                  onChanged: (pt) => _edit((b) => b.copyWith(widthPt: pt)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LengthField(
                  key: ValueKey('h${box.id}'),
                  label: 'Box height',
                  valuePt: box.heightPt,
                  unit: unit,
                  onChanged: (pt) => _edit((b) => b.copyWith(heightPt: pt)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static double _wrap(double deg) {
    var d = deg % 360;
    if (d > 180) d -= 360;
    if (d < -180) d += 360;
    return d;
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
}
