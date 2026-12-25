import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app/lumenfold_app.dart';
import 'core/persistence/app_repository.dart';
import 'core/platform/native_bridge.dart';
import 'features/game/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemStatusBarContrastEnforced: false,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final bridge = NativePlatformBridge();
  final controller = AppController(
    repository: AppRepository(bridge),
    soundEngine: bridge,
    hapticService: bridge,
  );
  await controller.init();

  runApp(LumenfoldApp(controller: controller));
}
