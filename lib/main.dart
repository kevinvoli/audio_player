import 'dart:async';

import 'package:audio_player/services/equalizer_service.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/theme_controller.dart';
import 'package:audio_player/widget/nav_bar_widget.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadThemeMode();

  // Doit précéder tout accès à PlayerService() : le singleton crée son
  // AudioPlayer à la construction, qui doit passer par la plateforme de fond.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'audio_playback',
    androidNotificationChannelName: 'Lecture audio',
    // Le service reste au premier plan en pause : Android 12+ interdit de le
    // relancer depuis l'arrière-plan (reprise après un appel). `ongoing: true`
    // exige `stopForegroundOnPause: true` (assertion d'audio_service).
    androidStopForegroundOnPause: false,
    androidNotificationIcon: 'drawable/ic_stat_music',
  );

  final audioService = PlayerService();
  await audioService.initSession();
  runApp(const MyApp());
  unawaited(
    audioService
        .restoreSession()
        .then((_) => EqualizerService.instance.start())
        .catchError((Object e) {
          debugPrint('Démarrage différé échoué : $e');
        }),
  );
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
