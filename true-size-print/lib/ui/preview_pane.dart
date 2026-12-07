import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../src/pdf_builder.dart';
import '../src/print_controller.dart';

/// Live PDF preview with print and share/save buttons.
class PreviewPane extends StatelessWidget {
  const PreviewPane({super.key, required this.controller});

  final PrintController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final source = controller.source;
        final error = controller.layoutError;
        if (source == null) {
          return const _Placeholder(
            icon: Icons.image_outlined,
            text: 'Choose an image or PDF to see the print preview.',
          );
        }
        if (error != null) {
          return _Placeholder(icon: Icons.error_outline, text: error);
        }

        final settings = controller.settings;
        final sheet = settings.orientedPaper;
        final baseName = source.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
        return Column(
          children: [
            const _ActualSizeBanner(),
            Expanded(
              child: PdfPreview(
                // Rebuild the document whenever any setting changes.
                key: ValueKey(Object.hash(settings, source)),
                build: (format) => buildPrintPdf(
                  source: source,
                  settings: settings,
                  format: format,
                ),
                initialPageFormat: PdfPageFormat(sheet.width, sheet.height),
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                pdfFileName: '$baseName-true-size.pdf',
                loadingWidget: const CircularProgressIndicator(),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ActualSizeBanner extends StatelessWidget {
  const _ActualSizeBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.straighten, color: scheme.onTertiaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'In the print dialog choose "Actual size" or 100% scale and '
                'turn off "Fit to page", or the print will be resized.',
                style: TextStyle(color: scheme.onTertiaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: color),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: color)),
          ],
        ),
      ),
    );
  }
}
