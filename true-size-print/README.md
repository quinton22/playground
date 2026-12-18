# True Size Print

A Flutter app for printing an image or PDF at an exact real-world size. For
example, pick a PNG, type **4 × 4 in**, and the printed result measures exactly
4 × 4 inches on paper.

## Features

- **Any image or a PDF page.** Supports PNG, JPEG, GIF, WebP, BMP, and HEIC
  (where the platform can decode it). Multi-page PDFs let you pick a page, and
  each page starts at its original size.
- **Exact sizes in in, cm, or mm.** Fractions such as `4 1/4` work. The aspect
  ratio can be locked, and there are presets for common sizes (2×2, 4×6, 5×7,
  10×15 cm, passport 35×45 mm, and more).
- **Shape mismatch handling.** If the size you type has a different shape than
  the image, choose *Stretch*, *Fit* (letterbox), or *Fill & crop*.
- **Resolution check.** Shows the effective DPI at the chosen size and warns
  below 150 DPI.
- **Paper and copies.** Choose from Letter, Legal, Tabloid, A3/A4/A5, and
  4×6 / 5×7 photo paper, or pick *Custom size…* and type any width and height
  (0.5 in to 200 in), in portrait or landscape. The custom size is remembered. You can set the margin,
  print any number of copies, or *fill the page*. Items are rotated 90° only
  when that fits them or saves sheets.
- **Text boxes.** Add any number of text boxes to the sheet. Each has its own
  text, font size, bold/italic, alignment, color (swatches or hex), rotation
  (any angle, around the box's center), position, and box size. They print on
  every sheet but not on poster tiles. Text uses built-in Helvetica (Latin-1
  only; other characters print as `?`).
- **Posters.** An item larger than the sheet is split into tiles. Each tile
  carries a label and an adjustable overlap so you can tape the sheets together.
- **Cut guides and scale check bar.** A hairline outline around each copy, and
  a 1 in / 2 cm bar in the margin so you can check the print with a ruler.
- **Printer calibration.** Print a sheet with rulers of known length, enter
  what they actually measure, and every later print is corrected. The
  calibration is saved between launches.
- **Live preview.** Print through the system dialog, or share/save the PDF.
- **Share to the app.** On Android and iOS, share an image or PDF from any
  app (Photos, Files, a browser, mail) to *True Size Print*, or open it with
  the app. It opens ready to size.
- **Virtual printer (Android).** Turn on *True Size Print* under Settings ›
  Connected devices › Connection preferences › Printing. Then pick it as the
  printer in any app's print dialog: instead of printing, the document opens
  in the app so you can print it at an exact size on a real printer.

## Getting files from other apps

| | Android | iOS |
|---|---|---|
| Share sheet | `ACTION_SEND` filter for `image/*` and `application/pdf` | Share Extension (`ios/ShareExtension`) |
| Open with / Open in | `ACTION_VIEW` filter | `CFBundleDocumentTypes` for `public.image` and `com.adobe.pdf` |
| Print to the app | `TrueSizePrintService` (an Android `PrintService`) | Not possible: iOS has no API for third-party printers. Instead, tap the share button in the iOS print options and choose *True Size Print*. |

The native code copies each file into the app's storage and hands its path to
Dart on the `true_size_print/incoming` method channel
(`lib/src/incoming_files.dart`, `MainActivity.kt`, `ios/Runner/IncomingFiles.swift`).

The virtual printer advertises common paper sizes with no margins, saves the
PDF the printing app produces, and opens it in the app. Android may not let a
background service start an app, so it also posts a notification that opens
the document. The app asks for notification permission once, on first launch
(Android 13+).

On iOS, the Share Extension saves the file to the App Group
`group.dev.playground.trueSizePrint`, then opens the app with
`truesizeprint://shared`. The app also checks that folder whenever it comes to
the foreground. **To run on a device, enable the App Groups capability for both
the Runner and ShareExtension targets with that group** (Xcode's automatic
signing does this once you pick your team in Signing & Capabilities). If you
change the group or bundle ID, update both `.entitlements` files,
`IncomingFiles.swift` and `ShareViewController.swift`.

## How the size stays exact

Everything is laid out in PDF points (1 in = 72 pt), so a 4 in square is drawn
as exactly 288 × 288 pt. That size survives printing as long as the print
dialog doesn't rescale the page. **Choose "Actual size" / 100% and turn off
"Fit to page".** The app shows this reminder above the preview.

If you choose different paper in the system print dialog, the layout is
recomputed for that paper, so the printed size is unchanged.

## Project layout

```
lib/
  main.dart                 App entry, theme
  src/units.dart            in/cm/mm ↔ points, parsing ("4 1/4"), formatting
  src/paper.dart            Paper size presets
  src/layout.dart           Layout engine: grid of copies, rotation, poster tiles, fit modes
  src/print_settings.dart   Immutable settings (aspect lock, calibration, DPI)
  src/text_box.dart         Text box model
  src/pdf_builder.dart      Builds the print-ready PDF
  src/calibration.dart      Calibration sheet
  src/print_source.dart     Picked file model
  src/source_loader.dart    Image decoding / PDF rasterizing (platform)
  src/print_controller.dart App state + saved preferences
  src/incoming_files.dart   Files shared, opened, or printed to the app
  ui/                       Screens and widgets (text_box_section.dart: text box editor)
test/                       Unit, PDF output, and widget tests
android/app/src/main/kotlin/…/
  MainActivity.kt           Receives shares and "Open with"
  TrueSizePrintService.kt   Virtual printer
ios/Runner/IncomingFiles.swift   Receives "Open in" and Share Extension files
ios/ShareExtension/              Share sheet extension
```

## Development

```sh
flutter pub get
flutter test
flutter run            # pick a device: android, ios, macos, windows, linux, chrome
```

Dependencies: [`pdf`](https://pub.dev/packages/pdf) and
[`printing`](https://pub.dev/packages/printing) to create, preview, and print
the PDF; [`file_picker`](https://pub.dev/packages/file_picker) to choose files;
and [`shared_preferences`](https://pub.dev/packages/shared_preferences) to save
the unit, paper, margin, and calibration.

Notes:
- On the web, the `printing` plugin loads pdf.js from a CDN to show the preview
  and rasterize PDFs, so the browser needs internet access.
- The macOS sandbox entitlements already allow printing and reading files the
  user picks.
