import 'package:audio_player/learning/models/json_helpers.dart';
import 'package:flutter/foundation.dart';

enum WordStatus { ok, weak, missing, extra }

class PhonemeScore {
  const PhonemeScore({required this.phoneme, required this.score});

  factory PhonemeScore.fromJson(Map<String, Object?> json) => PhonemeScore(
    phoneme: readString(json, 'phoneme'),
    score: readDouble(json, 'score'),
  );

  final String phoneme;
  final double score;

  Map<String, Object?> toJson() => {'phoneme': phoneme, 'score': score};

  @override
  bool operator ==(Object other) =>
      other is PhonemeScore && other.phoneme == phoneme && other.score == score;

  @override
  int get hashCode => Object.hash(phoneme, score);

  @override
  String toString() => 'PhonemeScore($phoneme, $score)';
}

class WordScore {
  WordScore({
    required this.word,
    required this.score,
    required this.status,
    List<PhonemeScore>? phonemes,
  }) : phonemes = unmodifiableOrNull(phonemes);

  factory WordScore.fromJson(Map<String, Object?> json) => WordScore(
    word: readString(json, 'word'),
    score: readDouble(json, 'score'),
    status: readEnum(json, 'status', WordStatus.values),
    phonemes: readObjectListOrNull(
      json,
      'phonemes',
    )?.map(PhonemeScore.fromJson).toList(),
  );

  final String word;
  final double score;
  final WordStatus status;
  final List<PhonemeScore>? phonemes;

  Map<String, Object?> toJson() => {
    'word': word,
    'score': score,
    'status': status.name,
    if (phonemes != null) 'phonemes': [for (final p in phonemes!) p.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is WordScore &&
      other.word == word &&
      other.score == score &&
      other.status == status &&
      nullableListEquals(other.phonemes, phonemes);

  @override
  int get hashCode =>
      Object.hash(word, score, status, Object.hashAll(phonemes ?? const []));

  @override
  String toString() => 'WordScore($word, $score, $status)';
}

/// Notes sur 0 à 100.
class PronunciationResult {
  PronunciationResult({
    required this.overall,
    required this.accuracy,
    required this.fluency,
    required List<WordScore> words,
  }) : words = List<WordScore>.unmodifiable(words);

  factory PronunciationResult.fromJson(Map<String, Object?> json) =>
      PronunciationResult(
        overall: readDouble(json, 'overall'),
        accuracy: readDouble(json, 'accuracy'),
        fluency: readDouble(json, 'fluency'),
        words: readObjectList(json, 'words').map(WordScore.fromJson).toList(),
      );

  final double overall;
  final double accuracy;
  final double fluency;
  final List<WordScore> words;

  Map<String, Object?> toJson() => {
    'overall': overall,
    'accuracy': accuracy,
    'fluency': fluency,
    'words': [for (final w in words) w.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is PronunciationResult &&
      other.overall == overall &&
      other.accuracy == accuracy &&
      other.fluency == fluency &&
      listEquals(other.words, words);

  @override
  int get hashCode =>
      Object.hash(overall, accuracy, fluency, Object.hashAll(words));

  @override
  String toString() => 'PronunciationResult($overall, ${words.length} mots)';
}
