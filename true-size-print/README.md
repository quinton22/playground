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
  4×6 / 5×7 photo paper, in portrait or landscape. You can set the margin,
  print any number of copies, or *fill the page*. Items are rotated 90° only
  when that fits them or saves sheets.
- **Posters.** An item larger than the sheet is split into tiles. Each tile
  carries a label and an adjustable overlap so you can tape the sheets together.
- **Cut guides and scale check bar.** A hairline outline around each copy, and
  a 1 in / 2 cm bar in the margin so you can check the print with a ruler.
- **Printer calibration.** Print a sheet with rulers of known length, enter
  what they actually measure, and every later print is corrected. The
  calibration is saved between launches.
- **Live preview.** Print through the system dialog, or share/save the PDF.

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
  src/pdf_builder.dart      Builds the print-ready PDF
  src/calibration.dart      Calibration sheet
  src/print_source.dart     Picked file model
  src/source_loader.dart    Image decoding / PDF rasterizing (platform)
  src/print_controller.dart App state + saved preferences
  ui/                       Screens and widgets
test/                       Unit, PDF output, and widget tests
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
