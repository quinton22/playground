import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../src/layout.dart';
import '../src/paper.dart';
import '../src/print_controller.dart';
import '../src/print_settings.dart';
import '../src/print_source.dart';
import '../src/units.dart';
import 'calibration_dialog.dart';
import 'length_field.dart';
import 'preview_pane.dart';
import 'text_box_section.dart';

/// Below this effective resolution prints start to look soft.
const double lowDpiThreshold = 150;

/// Wide screens show settings and preview side by side; narrow screens show
/// settings with a button that opens the preview.
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.controller});

  final PrintController controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 840;
      return Scaffold(
        appBar: AppBar(
          title: const Text('True Size Print'),
          actions: [
            IconButton(
              tooltip: 'Calibrate printer',
              icon: const Icon(Icons.tune),
              onPressed: () => CalibrationDialog.show(context, controller),
            ),
          ],
        ),
        body: wide
            ? Row(
                children: [
                  SizedBox(
                    width: 400,
                    child: SettingsPanel(controller: controller),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: PreviewPane(controller: controller)),
                ],
              )
            : SettingsPanel(controller: controller),
        floatingActionButton: wide
            ? null
            : ListenableBuilder(
                listenable: controller,
                builder: (context, _) => controller.source == null
                    ? const SizedBox.shrink()
                    : FloatingActionButton.extended(
                        icon: const Icon(Icons.print),
                        label: const Text('Preview & print'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => Scaffold(
                              appBar: AppBar(title: const Text('Preview')),
                              body: PreviewPane(controller: controller),
                            ),
                          ),
                        ),
                      ),
              ),
      );
    });
  }
}

/// All the controls, as a scrolling list of sections.
class SettingsPanel extends StatelessWidget {
  const SettingsPanel({super.key, required this.controller});

  final PrintController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.settings;
        final source = controller.source;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            _SourceSection(controller: controller),
            if (controller.error != null) ...[
              const SizedBox(height: 8),
              _ErrorCard(
                  message: controller.error!, onClose: controller.clearError),
            ],
            const SizedBox(height: 16),
            _SizeSection(controller: controller, settings: s, source: source),
            const SizedBox(height: 16),
            _PaperSection(controller: controller, settings: s),
            const SizedBox(height: 16),
            _CopiesSection(controller: controller, settings: s),
            const SizedBox(height: 16),
            TextBoxSection(controller: controller),
            const SizedBox(height: 16),
            _SummaryCard(controller: controller),
          ],
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

// --- What to print -------------------------------------------------------

class _SourceSection extends StatelessWidget {
  const _SourceSection({required this.controller});

  final PrintController controller;

  Future<void> _pick() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'heic', 'heif', 'pdf',
      ],
    );
    if (files.isEmpty) return;
    final file = files.first;
    await controller.openFile(file.name, await file.readAsBytes());
  }

  @override
  Widget build(BuildContext context) {
    final source = controller.source;
    final theme = Theme.of(context);
    return _Section(
      title: '1. What to print',
      children: [
        if (source != null)
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 72,
                  height: 72,
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Image.memory(source.imageBytes,
                      fit: BoxFit.contain, gaplessPlayback: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(source.name,
                        style: theme.textTheme.bodyLarge,
                        overflow: TextOverflow.ellipsis),
                    Text(
                      '${source.pixelWidth} × ${source.pixelHeight} px'
                      '${source.kind == SourceKind.pdf ? ' · PDF' : ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (source != null && source.pdfPageCount > 1) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: source.pdfPageIndex,
            decoration: const InputDecoration(
              labelText: 'PDF page',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              for (var i = 0; i < source.pdfPageCount; i++)
                DropdownMenuItem(
                    value: i,
                    child: Text('Page ${i + 1} of ${source.pdfPageCount}')),
            ],
            onChanged: controller.loading
                ? null
                : (i) => i == null ? null : controller.selectPdfPage(i),
          ),
        ],
        if (source != null) const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: controller.loading ? null : _pick,
          icon: controller.loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.upload_file),
          label: Text(source == null ? 'Choose image or PDF' : 'Choose another'),
        ),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.errorContainer,
      child: ListTile(
        leading: Icon(Icons.error_outline, color: scheme.onErrorContainer),
        title: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
        trailing: IconButton(
          icon: const Icon(Icons.close),
          onPressed: onClose,
        ),
      ),
    );
  }
}

// --- Size ----------------------------------------------------------------

typedef _Preset = ({String label, double w, double h, LengthUnit unit});

const List<_Preset> _sizePresets = [
  (label: '1 × 1 in', w: 1, h: 1, unit: LengthUnit.inch),
  (label: '2 × 2 in', w: 2, h: 2, unit: LengthUnit.inch),
  (label: '3 × 3 in', w: 3, h: 3, unit: LengthUnit.inch),
  (label: '4 × 4 in', w: 4, h: 4, unit: LengthUnit.inch),
  (label: '4 × 6 in', w: 4, h: 6, unit: LengthUnit.inch),
  (label: '5 × 7 in', w: 5, h: 7, unit: LengthUnit.inch),
  (label: '8 × 10 in', w: 8, h: 10, unit: LengthUnit.inch),
  (label: '5 × 5 cm', w: 5, h: 5, unit: LengthUnit.cm),
  (label: '10 × 15 cm', w: 10, h: 15, unit: LengthUnit.cm),
  (label: '35 × 45 mm', w: 35, h: 45, unit: LengthUnit.mm),
];

class _SizeSection extends StatelessWidget {
  const _SizeSection({
    required this.controller,
    required this.settings,
    required this.source,
  });

  final PrintController controller;
  final PrintSettings settings;
  final PrintSource? source;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final src = source;
    final theme = Theme.of(context);
    final aspectMismatch = src != null &&
        ((s.aspectRatio / src.aspectRatio) - 1).abs() > 0.005;

    return _Section(
      title: '2. Printed size',
      children: [
        SegmentedButton<LengthUnit>(
          segments: [
            for (final u in LengthUnit.values)
              ButtonSegment(value: u, label: Text(u.symbol), tooltip: u.label),
          ],
          selected: {s.unit},
          onSelectionChanged: (v) =>
              controller.update((s) => s.copyWith(unit: v.first)),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LengthField(
                key: const ValueKey('width'),
                label: 'Width',
                valuePt: s.widthPt,
                unit: s.unit,
                onChanged: (pt) => controller
                    .update((s) => s.withWidth(s.unit.fromPoints(pt))),
              ),
            ),
            IconButton(
              tooltip: s.lockAspect
                  ? 'Aspect ratio locked'
                  : 'Aspect ratio unlocked',
              isSelected: s.lockAspect,
              icon: const Icon(Icons.link_off),
              selectedIcon: const Icon(Icons.link),
              onPressed: () => controller
                  .update((s) => s.copyWith(lockAspect: !s.lockAspect)),
            ),
            Expanded(
              child: LengthField(
                key: const ValueKey('height'),
                label: 'Height',
                valuePt: s.heightPt,
                unit: s.unit,
                onChanged: (pt) => controller
                    .update((s) => s.withHeight(s.unit.fromPoints(pt))),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (src != null && src.hasNaturalSize)
              ActionChip(
                avatar: const Icon(Icons.description_outlined, size: 18),
                label: const Text('Original PDF size'),
                onPressed: () => controller.update((s) => s.copyWith(
                    widthPt: src.naturalWidthPt,
                    heightPt: src.naturalHeightPt)),
              ),
            for (final p in _sizePresets)
              ActionChip(
                label: Text(p.label),
                onPressed: () => controller.update((s) => s.copyWith(
                      widthPt: p.unit.toPoints(p.w),
                      heightPt: p.unit.toPoints(p.h),
                      unit: p.unit,
                    )),
              ),
          ],
        ),
        if (aspectMismatch) ...[
          const SizedBox(height: 16),
          Text('The image is a different shape than this size:',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          SegmentedButton<FitMode>(
            segments: [
              for (final f in FitMode.values)
                ButtonSegment(
                    value: f, label: Text(f.label), tooltip: f.description),
            ],
            selected: {s.fit},
            onSelectionChanged: (v) =>
                controller.update((s) => s.copyWith(fit: v.first)),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.aspect_ratio),
              label: const Text('Match the image shape'),
              onPressed: () => controller.update((s) => s
                  .matchAspect(src.pixelWidth.toDouble(),
                      src.pixelHeight.toDouble())
                  .copyWith(lockAspect: true)),
            ),
          ),
        ],
        if (src != null) ...[
          const SizedBox(height: 8),
          _ResolutionNote(settings: s, source: src),
        ],
      ],
    );
  }
}

class _ResolutionNote extends StatelessWidget {
  const _ResolutionNote({required this.settings, required this.source});

  final PrintSettings settings;
  final PrintSource source;

  @override
  Widget build(BuildContext context) {
    final dpi = [
      effectiveDpi(source.pixelWidth, settings.widthPt),
      effectiveDpi(source.pixelHeight, settings.heightPt),
    ].reduce((a, b) => a < b ? a : b);
    final low = dpi < lowDpiThreshold;
    final scheme = Theme.of(context).colorScheme;
    final color = low ? scheme.error : scheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(low ? Icons.warning_amber : Icons.check_circle_outline,
            size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            low
                ? 'About ${dpi.round()} DPI at this size — may look blurry.'
                : 'About ${dpi.round()} DPI at this size — good quality.',
            style: TextStyle(color: color),
          ),
        ),
      ],
    );
  }
}

// --- Paper ---------------------------------------------------------------

class _PaperSection extends StatelessWidget {
  const _PaperSection({required this.controller, required this.settings});

  final PrintController controller;
  final PrintSettings settings;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final displayUnit =
        s.unit == LengthUnit.inch ? LengthUnit.inch : LengthUnit.mm;
    return _Section(
      title: '3. Paper',
      children: [
        DropdownButtonFormField<String>(
          // Re-create when the choice changes from outside the dropdown.
          key: ValueKey(s.paper.name),
          initialValue: s.paper.name,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Paper size',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: [
            for (final p in paperPresets)
              DropdownMenuItem(
                value: p.name,
                child: Text('${p.name}  (${p.describe(displayUnit)})',
                    overflow: TextOverflow.ellipsis),
              ),
            const DropdownMenuItem(
              value: customPaperName,
              child: Text('Custom size…'),
            ),
          ],
          onChanged: (name) {
            if (name == null || name == s.paper.name) return;
            if (name == customPaperName) {
              // Start from the current sheet so nothing jumps.
              controller.update((s) => s.copyWith(
                  paper: PaperSize.custom(s.paper.widthPt, s.paper.heightPt)));
            } else {
              controller.update((s) => s.copyWith(
                  paper: paperPresets.firstWhere((p) => p.name == name)));
            }
          },
        ),
        if (s.paper.isCustom) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LengthField(
                  key: const ValueKey('paperWidth'),
                  label: 'Paper width',
                  valuePt: s.paper.widthPt,
                  unit: s.unit,
                  onChanged: (pt) => controller.update((s) => s.copyWith(
                      paper: PaperSize.custom(pt, s.paper.heightPt))),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LengthField(
                  key: const ValueKey('paperHeight'),
                  label: 'Paper height',
                  valuePt: s.paper.heightPt,
                  unit: s.unit,
                  onChanged: (pt) => controller.update((s) => s.copyWith(
                      paper: PaperSize.custom(s.paper.widthPt, pt))),
                ),
              ),
            ],
          ),
          if (s.paper.widthPt < minCustomPaperPt ||
              s.paper.heightPt < minCustomPaperPt ||
              s.paper.widthPt > maxCustomPaperPt ||
              s.paper.heightPt > maxCustomPaperPt)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Paper must be between '
                '${formatLength(s.unit.fromPoints(minCustomPaperPt), s.unit)} '
                'and ${formatLength(s.unit.fromPoints(maxCustomPaperPt), s.unit)} '
                'on each side.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
                value: false,
                label: Text('Portrait'),
                icon: Icon(Icons.crop_portrait)),
            ButtonSegment(
                value: true,
                label: Text('Landscape'),
                icon: Icon(Icons.crop_landscape)),
          ],
          selected: {s.landscape},
          onSelectionChanged: (v) =>
              controller.update((s) => s.copyWith(landscape: v.first)),
        ),
        const SizedBox(height: 12),
        LengthField(
          label: 'Margin (unprintable border)',
          valuePt: s.marginPt,
          unit: s.unit,
          allowZero: true,
          onChanged: (pt) => controller.update((s) => s.copyWith(marginPt: pt)),
        ),
      ],
    );
  }
}

// --- Copies & extras ----------------------------------------------------

class _CopiesSection extends StatelessWidget {
  const _CopiesSection({required this.controller, required this.settings});

  final PrintController controller;
  final PrintSettings settings;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final poster = controller.layout?.mode == LayoutMode.poster;
    return _Section(
      title: '4. Copies & options',
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Fill the page'),
          subtitle: const Text('Print as many copies as fit on one sheet'),
          value: s.fillPage,
          onChanged: poster
              ? null
              : (v) => controller.update((s) => s.copyWith(fillPage: v)),
        ),
        if (!s.fillPage || poster)
          Row(
            children: [
              const Expanded(child: Text('Copies')),
              IconButton.outlined(
                tooltip: 'Fewer copies',
                icon: const Icon(Icons.remove),
                onPressed: s.copies > 1
                    ? () => controller
                        .update((s) => s.copyWith(copies: s.copies - 1))
                    : null,
              ),
              SizedBox(
                width: 48,
                child: Text('${s.copies}',
                    key: const ValueKey('copies'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              IconButton.outlined(
                tooltip: 'More copies',
                icon: const Icon(Icons.add),
                onPressed: () =>
                    controller.update((s) => s.copyWith(copies: s.copies + 1)),
              ),
            ],
          ),
        const SizedBox(height: 8),
        if (!poster)
          LengthField(
            label: 'Space between copies',
            valuePt: s.gapPt,
            unit: s.unit,
            allowZero: true,
            onChanged: (pt) => controller.update((s) => s.copyWith(gapPt: pt)),
          )
        else
          LengthField(
            label: 'Tile overlap (for taping sheets together)',
            valuePt: s.overlapPt,
            unit: s.unit,
            allowZero: true,
            onChanged: (pt) =>
                controller.update((s) => s.copyWith(overlapPt: pt)),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Rotate to fit'),
          subtitle: const Text('Turn 90° if that fits more on a sheet'),
          value: s.allowRotation,
          onChanged: (v) =>
              controller.update((s) => s.copyWith(allowRotation: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Cut guides'),
          subtitle: const Text('Thin outline around each copy'),
          value: s.cutGuides,
          onChanged: (v) => controller.update((s) => s.copyWith(cutGuides: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Scale check bar'),
          subtitle: const Text('A 1 in / 2 cm bar in the margin to measure'),
          value: s.scaleBar,
          onChanged: (v) => controller.update((s) => s.copyWith(scaleBar: v)),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.controller});

  final PrintController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.settings;
    final layout = controller.layout;
    final scheme = Theme.of(context).colorScheme;
    final size = '${formatLength(s.width, s.unit, withSymbol: false)} × '
        '${formatLength(s.height, s.unit)}';

    final lines = <String>[];
    if (layout == null) {
      lines.add(controller.layoutError ?? 'Cannot lay out this size.');
    } else if (layout.mode == LayoutMode.grid) {
      lines.add('Prints at exactly $size.');
      lines.add('${layout.copies} ${layout.copies == 1 ? 'copy' : 'copies'} '
          'on ${layout.pageCount} '
          '${layout.pageCount == 1 ? 'sheet' : 'sheets'} '
          '(up to ${layout.perPage} per sheet).');
      if (layout.rotated) lines.add('Rotated 90° to fit the paper.');
    } else {
      lines.add('Prints at exactly $size.');
      lines.add('Too big for one sheet: split into '
          '${layout.columns} × ${layout.rows} tiles '
          '(${layout.pageCount} sheets). Trim and tape them together.');
    }
    if (s.isCalibrated) {
      lines.add('Printer calibration applied '
          '(${(s.calibrationX * 100).toStringAsFixed(1)}% × '
          '${(s.calibrationY * 100).toStringAsFixed(1)}%).');
    }

    return Card(
      margin: EdgeInsets.zero,
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(l,
                    style: TextStyle(color: scheme.onSecondaryContainer)),
              ),
          ],
        ),
      ),
    );
  }
}
