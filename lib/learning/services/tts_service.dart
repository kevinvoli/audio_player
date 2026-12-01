import 'dart:io';

import 'package:audio_player/learning/services/learning_unavailable.dart';

abstract interface class TtsService {
  Future<File> synthesize(String text, String voice, {double speed = 1.0});
}

class UnavailableTtsService implements TtsService {
  const UnavailableTtsService();

  @override
  Future<File> synthesize(
    String text,
    String voice, {
    double speed = 1.0,
  }) async => throw const LearningUnavailable(
    "Synthèse vocale indisponible : aucun serveur n'est configuré.",
  );
}
