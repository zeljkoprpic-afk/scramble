import 'dart:async';

import 'package:flutter/material.dart';

import 'core/audio/audio_service.dart';
import 'core/settings/settings_controller.dart';
import 'core/storage/app_storage.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';

class ScrambleApp extends StatefulWidget {
  const ScrambleApp({super.key, required this.storage, required this.settings});

  final AppStorage storage;
  final SettingsController settings;

  @override
  State<ScrambleApp> createState() => _ScrambleAppState();
}

class _ScrambleAppState extends State<ScrambleApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android otpusti native playere kad aplikacija ode u pozadinu ili
    // izgubi audio focus; obnovi ih pri povratku da zvuk ne ostane utišan.
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(AudioService.instance.revive());
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        AudioService.instance.stopAll();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Prvi dodir otključava audio u preglednicima (autoplay policy).
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => AudioService.instance.unlock(),
      child: MaterialApp(
        title: 'Scramble',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: HomeScreen(storage: widget.storage, settings: widget.settings),
      ),
    );
  }
}
