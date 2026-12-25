import 'package:flutter/material.dart';
import '../features/game/app_controller.dart';
import '../features/game/screens/sanctuary_screen.dart';
import 'theme.dart';

/// Root Lumenfold application with lifecycle-safe audio pause/resume.
class LumenfoldApp extends StatefulWidget {
  const LumenfoldApp({
    super.key,
    required this.controller,
  });

  final AppController controller;

  @override
  State<LumenfoldApp> createState() => _LumenfoldAppState();
}

class _LumenfoldAppState extends State<LumenfoldApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      widget.controller.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      widget.controller.onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lumenfold',
      debugShowCheckedModeBanner: false,
      theme: LumenTheme.build(),
      home: SanctuaryScreen(app: widget.controller),
    );
  }
}
