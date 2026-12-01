import 'dart:io';

import 'package:audio_player/learning/services/learning_unavailable.dart';
import 'package:flutter/foundation.dart';

class TranscriptWord {
  const TranscriptWord({
    required this.text,
    required this.start,
    required this.end,
    this.confidence,
  });

  final String text;
  final Duration start;
  final Duration end;
  final double? confidence;

  @override
  bool operator ==(Object other) =>
      other is TranscriptWord &&
      other.text == text &&
      other.start == start &&
      other.end == end &&
      other.confidence == confidence;

  @override
  int get hashCode => Object.hash(text, start, end, confidence);

  @override
  String toString() => 'TranscriptWord($text, $start-$end)';
}

class Transcript {
  Transcript({
    required this.text,
    required this.language,
    required List<TranscriptWord> words,
  }) : words = List<TranscriptWord>.unmodifiable(words);

  final String text;
  final String language;
  final List<TranscriptWord> words;

  @override
  bool operator ==(Object other) =>
      other is Transcript &&
      other.text == text &&
      other.language == language &&
      listEquals(other.words, words);

  @override
  int get hashCode => Object.hash(text, language, Object.hashAll(words));

  @override
  String toString() => 'Transcript($language, ${words.length} mots)';
}

abstract interface class SpeechRecognizer {
  Future<Transcript> transcribe(File audioFile, String language);
}

class UnavailableSpeechRecognizer implements SpeechRecognizer {
  const UnavailableSpeechRecognizer();

  @override
  Future<Transcript> transcribe(File audioFile, String language) async =>
      throw const LearningUnavailable(
        "Transcription indisponible : aucun serveur n'est configuré.",
      );
}
