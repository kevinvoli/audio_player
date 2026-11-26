import 'dart:async';

import 'package:audio_player/services/audio_service.dart';
import 'package:audio_player/widget/nav_bar_widget.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

final themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.dark);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('theme_dark') ?? true;
  themeModeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;

  final audioService = AudioService();
  await audioService.initSession();
  runApp(const MyApp());
  unawaited(audioService.restoreSession());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'v-lecteur',
          themeMode: themeMode,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.teal,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          home: const NavBarWidget(),
        );
      },
    );
  }
}

Future<void> toggleTheme() async {
  final isDark = themeModeNotifier.value == ThemeMode.dark;
  themeModeNotifier.value = isDark ? ThemeMode.light : ThemeMode.dark;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('theme_dark', !isDark);
}
