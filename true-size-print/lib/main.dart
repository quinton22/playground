import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/incoming_files.dart';
import 'src/print_controller.dart';
import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = PrintController(preferences: SharedPreferencesAsync())
    ..restore();
  runApp(TrueSizePrintApp(controller: controller));
  // Files shared, opened, or (on Android) printed to the app from elsewhere.
  IncomingFiles(
    onFile: controller.openFile,
    onError: controller.reportError,
  ).start();
}

class TrueSizePrintApp extends StatelessWidget {
  const TrueSizePrintApp({super.key, required this.controller});

  final PrintController controller;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF2E6B5E);
    return MaterialApp(
      title: 'True Size Print',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
      ),
      darkTheme: ThemeData(
        colorScheme:
            ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
      ),
      home: HomePage(controller: controller),
    );
  }
}
