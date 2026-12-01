import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:audio_player/learning/services/learning_unavailable.dart';

enum TutorRole { learner, tutor }

enum TutorMode { conversation, explanation }

class TutorMessage {
  const TutorMessage({required this.role, required this.text});

  final TutorRole role;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is TutorMessage && other.role == role && other.text == text;

  @override
  int get hashCode => Object.hash(role, text);

  @override
  String toString() => 'TutorMessage($role, $text)';
}

class TutorContext {
  const TutorContext({
    required this.mode,
    this.language = defaultTargetLanguage,
    this.level,
    this.topic,
    this.sentence,
    this.selection,
  });

  final TutorMode mode;
  final String language;
  final CefrLevel? level;
  final String? topic;
  final String? sentence;
  final String? selection;

  @override
  bool operator ==(Object other) =>
      other is TutorContext &&
      other.mode == mode &&
      other.language == language &&
      other.level == level &&
      other.topic == topic &&
      other.sentence == sentence &&
      other.selection == selection;

  @override
  int get hashCode =>
      Object.hash(mode, language, level, topic, sentence, selection);

  @override
  String toString() => 'TutorContext($mode, $language, $level)';
}

class TutorReply {
  const TutorReply({required this.text, this.correction, this.explanation});

  final String text;
  final String? correction;
  final String? explanation;

  @override
  bool operator ==(Object other) =>
      other is TutorReply &&
      other.text == text &&
      other.correction == correction &&
      other.explanation == explanation;

  @override
  int get hashCode => Object.hash(text, correction, explanation);

  @override
  String toString() => 'TutorReply($text)';
}

abstract interface class Tutor {
  Future<TutorReply> reply(List<TutorMessage> messages, TutorContext context);
}

class UnavailableTutor implements Tutor {
  const UnavailableTutor();

  @override
  Future<TutorReply> reply(
    List<TutorMessage> messages,
    TutorContext context,
  ) async => throw const LearningUnavailable(
    "Tuteur indisponible : aucun serveur n'est configuré.",
  );
}
