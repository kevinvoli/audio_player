import 'dart:io';

import 'package:audio_player/learning/models/pronunciation_result.dart';
import 'package:audio_player/learning/services/learning_unavailable.dart';

abstract interface class PronunciationScorer {
  Future<PronunciationResult> score(
    File audioFile,
    String referenceText,
    String language,
  );
}

class UnavailablePronunciationScorer implements PronunciationScorer {
  const UnavailablePronunciationScorer();

  @override
  Future<PronunciationResult> score(
    File audioFile,
    String referenceText,
    String language,
  ) async => throw const LearningUnavailable(
    "Évaluation de la prononciation indisponible : aucun serveur n'est configuré.",
  );
}
