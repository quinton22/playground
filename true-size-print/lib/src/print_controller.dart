import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout.dart';
import 'paper.dart';
import 'print_settings.dart';
import 'print_source.dart';
import 'text_box.dart';
import 'source_loader.dart' as loader;
import 'units.dart';

typedef SourceLoader = Future<PrintSource> Function(
    String name, Uint8List bytes);

/// App state: the picked file plus the print settings.
class PrintController extends ChangeNotifier {
  PrintController({
    PrintSettings? settings,
    SourceLoader? loadSource,
    SharedPreferencesAsync? preferences,
  })  : _settings = settings ?? PrintSettings(),
        _loadSource = loadSource ?? loader.loadSource,
        _prefs = preferences;

  final SourceLoader _loadSource;
  final SharedPreferencesAsync? _prefs;

  PrintSettings _settings;
  PrintSettings get settings => _settings;

  PrintSource? _source;
  PrintSource? get source => _source;

  bool _loading = false;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  /// Current layout, or null with [layoutError] set when impossible.
  PrintLayout? get layout {
    if (_paperError != null) return null;
    try {
      return computeLayout(_settings.layoutRequest());
    } on LayoutException {
      return null;
    }
  }

  String? get _paperError {
    final p = _settings.paper;
    if (!p.isCustom) return null;
    final bad = [p.widthPt, p.heightPt]
        .any((v) => v < minCustomPaperPt || v > maxCustomPaperPt);
    return bad ? 'The custom paper size is out of range.' : null;
  }

  String? get layoutError {
    final paperError = _paperError;
    if (paperError != null) return paperError;
    try {
      computeLayout(_settings.layoutRequest());
      return null;
    } on LayoutException catch (e) {
      return e.message;
    }
  }

  void update(PrintSettings Function(PrintSettings s) change) {
    final previous = _settings;
    _settings = change(_settings);
    notifyListeners();
    _persist(previous);
  }

  // --- Text boxes ---

  /// Adds a text box, centered in the printable area, and returns its id.
  int addTextBox() {
    final s = _settings;
    final sheet = s.orientedPaper;
    final id = s.textBoxes.fold<int>(0, (m, b) => b.id > m ? b.id : m) + 1;
    const w = 144.0, h = 36.0;
    final box = TextBoxSpec(
      id: id,
      xPt: ((sheet.width - w) / 2).clamp(0, double.infinity).toDouble(),
      yPt: ((sheet.height - h) / 2).clamp(0, double.infinity).toDouble(),
      widthPt: w,
      heightPt: h,
    );
    update((s) => s.copyWith(textBoxes: [...s.textBoxes, box]));
    return id;
  }

  void updateTextBox(int id, TextBoxSpec Function(TextBoxSpec b) change) =>
      update((s) => s.copyWith(textBoxes: [
            for (final b in s.textBoxes) b.id == id ? change(b) : b,
          ]));

  void removeTextBox(int id) => update((s) => s.copyWith(
      textBoxes: [for (final b in s.textBoxes) if (b.id != id) b]));

  Future<void> openFile(String name, Uint8List bytes) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final source = await _loadSource(name, bytes);
      _source = source;
      _settings = _initialSizeFor(source);
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> selectPdfPage(int index) async {
    final current = _source;
    if (current?.pdfBytes == null || current!.pdfPageIndex == index) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _source = await loader.loadPdfPage(current.name, current.pdfBytes!, index);
      _settings = _settings.matchAspect(
          _source!.pixelWidth.toDouble(), _source!.pixelHeight.toDouble());
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Shows [message] in the error card, e.g. when a shared file can't be read.
  void reportError(String message) {
    _error = message;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// A PDF page starts at its own size; an image keeps the current width and
  /// takes the image's aspect ratio.
  PrintSettings _initialSizeFor(PrintSource source) {
    if (source.hasNaturalSize) {
      return _settings.copyWith(
        widthPt: source.naturalWidthPt,
        heightPt: source.naturalHeightPt,
        lockAspect: true,
      );
    }
    return _settings
        .copyWith(lockAspect: true)
        .matchAspect(source.pixelWidth.toDouble(), source.pixelHeight.toDouble());
  }

  // --- Persistence of preferences that should survive restarts. ---

  static const _kUnit = 'unit';
  static const _kPaper = 'paper';
  static const _kPaperW = 'customPaperWidthPt';
  static const _kPaperH = 'customPaperHeightPt';
  static const _kCalX = 'calibrationX';
  static const _kCalY = 'calibrationY';
  static const _kMargin = 'marginPt';

  Future<void> restore() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      final unitName = await prefs.getString(_kUnit);
      final paperName = await prefs.getString(_kPaper);
      final customW = await prefs.getDouble(_kPaperW);
      final customH = await prefs.getDouble(_kPaperH);
      PaperSize? paper =
          paperPresets.where((p) => p.name == paperName).firstOrNull;
      if (paperName == customPaperName && customW != null && customH != null) {
        paper = PaperSize.custom(
          customW.clamp(minCustomPaperPt, maxCustomPaperPt).toDouble(),
          customH.clamp(minCustomPaperPt, maxCustomPaperPt).toDouble(),
        );
      }
      final calX = await prefs.getDouble(_kCalX);
      final calY = await prefs.getDouble(_kCalY);
      final margin = await prefs.getDouble(_kMargin);
      _settings = _settings.copyWith(
        unit: LengthUnit.values.where((u) => u.name == unitName).firstOrNull,
        paper: paper,
        calibrationX: calX,
        calibrationY: calY,
        marginPt: margin,
      );
      notifyListeners();
    } catch (_) {
      // Preferences are a convenience; ignore storage failures.
    }
  }

  Future<void> _persist(PrintSettings previous) async {
    final prefs = _prefs;
    if (prefs == null) return;
    final s = _settings;
    try {
      if (s.unit != previous.unit) await prefs.setString(_kUnit, s.unit.name);
      if (s.paper != previous.paper) {
        await prefs.setString(_kPaper, s.paper.name);
        if (s.paper.isCustom) {
          await prefs.setDouble(_kPaperW, s.paper.widthPt);
          await prefs.setDouble(_kPaperH, s.paper.heightPt);
        }
      }
      if (s.calibrationX != previous.calibrationX) {
        await prefs.setDouble(_kCalX, s.calibrationX);
      }
      if (s.calibrationY != previous.calibrationY) {
        await prefs.setDouble(_kCalY, s.calibrationY);
      }
      if (s.marginPt != previous.marginPt) {
        await prefs.setDouble(_kMargin, s.marginPt);
      }
    } catch (_) {}
  }
}
