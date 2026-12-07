import 'package:material_ui/material_ui.dart';

import '../src/units.dart';

/// A text field for a length in [unit]. Accepts decimals and fractions
/// ("4 1/4"). Reports changes as the user types and picks up external value
/// changes (e.g. aspect-ratio lock) without fighting the cursor.
class LengthField extends StatefulWidget {
  const LengthField({
    super.key,
    required this.label,
    required this.valuePt,
    required this.unit,
    required this.onChanged,
    this.allowZero = false,
  });

  final String label;
  final double valuePt;
  final LengthUnit unit;

  /// Called with the new value in **points**.
  final ValueChanged<double> onChanged;

  /// Margins and gaps may be zero; sizes may not.
  final bool allowZero;

  @override
  State<LengthField> createState() => _LengthFieldState();
}

class _LengthFieldState extends State<LengthField> {
  late final TextEditingController _controller;
  String? _error;

  String _format(double pt) => formatLength(
      widget.unit.fromPoints(pt), widget.unit,
      withSymbol: false);

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _format(widget.valuePt));
  }

  @override
  void didUpdateWidget(LengthField old) {
    super.didUpdateWidget(old);
    final typed = _parse(_controller.text);
    final typedPt = typed == null ? null : widget.unit.toPoints(typed);
    final unitChanged = old.unit != widget.unit;
    final drifted =
        typedPt == null || (typedPt - widget.valuePt).abs() > 0.01;
    if (unitChanged || (drifted && _error == null)) {
      _controller.text = _format(widget.valuePt);
    }
  }

  double? _parse(String text) {
    if (widget.allowZero && double.tryParse(text.trim()) == 0) return 0;
    return parseLength(text);
  }

  void _onChanged(String text) {
    final value = _parse(text);
    setState(() => _error = value == null ? 'Enter a number' : null);
    if (value != null) widget.onChanged(widget.unit.toPoints(value));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: widget.label,
        suffixText: widget.unit.symbol,
        errorText: _error,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onChanged: _onChanged,
    );
  }
}
