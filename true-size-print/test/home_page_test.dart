import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:true_size_print/main.dart';
import 'package:true_size_print/src/print_controller.dart';
import 'package:true_size_print/src/print_source.dart';

PrintController fakeController() => PrintController(
      loadSource: (name, bytes) async => PrintSource(
        name: name,
        kind: SourceKind.image,
        imageBytes: Uint8List.fromList(
            img.encodePng(img.Image(width: 12, height: 6))),
        pixelWidth: 1200,
        pixelHeight: 600,
      ),
    );

void main() {
  testWidgets('shows the picker first', (tester) async {
    await tester.pumpWidget(TrueSizePrintApp(controller: fakeController()));
    expect(find.text('Choose image or PDF'), findsOneWidget);
    expect(find.text('Preview & print'), findsNothing);
  });

  testWidgets('shows an ad placeholder', (tester) async {
    await tester.pumpWidget(TrueSizePrintApp(controller: fakeController()));
    expect(find.byKey(const ValueKey('ad-placeholder')), findsOneWidget);
  });

  testWidgets('a loaded image takes its aspect ratio and reports DPI',
      (tester) async {
    final controller = fakeController();
    await tester.pumpWidget(TrueSizePrintApp(controller: controller));
    await controller.openFile('photo.png', Uint8List(0));
    await tester.pump();

    expect(controller.settings.width, 4);
    expect(controller.settings.height, 2);
    expect(find.text('photo.png'), findsOneWidget);
    expect(find.textContaining('300 DPI'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.textContaining('Prints at exactly 4 × 2 in'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Prints at exactly 4 × 2 in'), findsOneWidget);
    expect(find.text('Preview & print'), findsOneWidget);
  });

  testWidgets('typing a width updates the locked height', (tester) async {
    final controller = fakeController();
    await tester.pumpWidget(TrueSizePrintApp(controller: controller));
    await controller.openFile('photo.png', Uint8List(0));
    await tester.pump();

    await tester.enterText(
        find.widgetWithText(TextField, 'Width'), '6');
    await tester.pump();
    expect(controller.settings.height, 3);
    final height = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Height'));
    expect(height.controller!.text, '3');
  });

  testWidgets('size presets set an exact size', (tester) async {
    final controller = fakeController();
    await tester.pumpWidget(TrueSizePrintApp(controller: controller));
    await tester.tap(find.text('5 × 7 in'));
    await tester.pump();
    expect(controller.settings.width, 5);
    expect(controller.settings.height, 7);
  });
}
