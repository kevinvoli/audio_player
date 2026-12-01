import 'package:audio_player/learning/bridge/learning_player_bridge.dart';
import 'package:audio_player/learning/services/pronunciation_scorer.dart';
import 'package:audio_player/learning/services/speech_recognizer.dart';
import 'package:audio_player/learning/services/translator.dart';
import 'package:audio_player/learning/services/tts_service.dart';
import 'package:audio_player/learning/services/tutor.dart';
import 'package:flutter/foundation.dart';

class LearningServices {
  static final LearningServices _instance = LearningServices.withDefaults();

  /// Remplace le registre dans les tests ; `_instance` n'est alors pas
  /// construit (champ statique initialisé à la première lecture).
  @visibleForTesting
  static LearningServices? debugOverride;

  factory LearningServices() => debugOverride ?? _instance;

  LearningServices.withDefaults({
    SpeechRecognizer? speechRecognizer,
    PronunciationScorer? pronunciationScorer,
    TtsService? ttsService,
    Translator? translator,
    Tutor? tutor,
    LearningPlayerBridge? playerBridge,
  }) : speechRecognizer =
           speechRecognizer ?? const UnavailableSpeechRecognizer(),
       pronunciationScorer =
           pronunciationScorer ?? const UnavailablePronunciationScorer(),
       ttsService = ttsService ?? const UnavailableTtsService(),
       translator = translator ?? const UnavailableTranslator(),
       tutor = tutor ?? const UnavailableTutor() {
    if (playerBridge != null) this.playerBridge = playerBridge;
  }

  SpeechRecognizer speechRecognizer;
  PronunciationScorer pronunciationScorer;
  TtsService ttsService;
  Translator translator;
  Tutor tutor;

  // Paresseux : ne crée le singleton PlayerService réel qu'au premier accès.
  late LearningPlayerBridge playerBridge = PlayerServiceBridge();
}
