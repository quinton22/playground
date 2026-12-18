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

/// A tall window so every settings section is on screen at once.
void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('shows the picker first', (tester) async {
    await tester.pumpWidget(TrueSizePrintApp(controller: fakeController()));
    expect(find.text('Choose image or PDF'), findsOneWidget);
    expect(find.text('Preview & print'), findsNothing);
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

  testWidgets('choosing custom paper shows editable width and height',
      (tester) async {
    tall(tester);
    final controller = fakeController();
    await tester.pumpWidget(TrueSizePrintApp(controller: controller));
    await tester.scrollUntilVisible(find.text('Paper size'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Paper size'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom size…').last);
    await tester.pumpAndSettle();
    expect(controller.settings.paper.isCustom, isTrue);

    await tester.enterText(find.widgetWithText(TextField, 'Paper width'), '5');
    await tester.enterText(find.widgetWithText(TextField, 'Paper height'), '9');
    await tester.pump();
    expect(controller.settings.paper.widthPt, 360);
    expect(controller.settings.paper.heightPt, 648);
  });

  testWidgets('add, edit and delete a text box', (tester) async {
    tall(tester);
    final controller = fakeController();
    await tester.pumpWidget(TrueSizePrintApp(controller: controller));
    await tester.scrollUntilVisible(find.text('Add text box'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Add text box'));
    await tester.pumpAndSettle();
    expect(controller.settings.textBoxes, hasLength(1));

    await tester.enterText(find.widgetWithText(TextField, 'Text'), 'Sale');
    await tester.pump();
    expect(controller.settings.textBoxes.single.text, 'Sale');

    await tester.ensureVisible(find.byTooltip('Larger text'));
    await tester.tap(find.byTooltip('Larger text'));
    await tester.pump();
    expect(controller.settings.textBoxes.single.fontSize, 19);

    await tester.ensureVisible(find.text('90°').first);
    await tester.tap(find.text('90°').first);
    await tester.pump();
    expect(controller.settings.textBoxes.single.rotationDeg, 90);

    await tester.enterText(find.byKey(const ValueKey('hex1')), 'FF0000');
    await tester.pump();
    expect(controller.settings.textBoxes.single.colorValue, 0xFFFF0000);

    await tester.ensureVisible(find.byTooltip('Delete text box'));
    await tester.tap(find.byTooltip('Delete text box'));
    await tester.pump();
    expect(controller.settings.textBoxes, isEmpty);
  });
}
