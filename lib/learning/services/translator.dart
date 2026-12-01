import 'package:audio_player/learning/services/learning_unavailable.dart';

abstract interface class Translator {
  Future<String> translate(String text, String from, String to);
  Future<List<String>> translateAll(List<String> texts, String from, String to);
}

const _unavailable = LearningUnavailable(
  "Traduction indisponible : aucun serveur n'est configuré.",
);

class UnavailableTranslator implements Translator {
  const UnavailableTranslator();

  @override
  Future<String> translate(String text, String from, String to) async =>
      throw _unavailable;

  @override
  Future<List<String>> translateAll(
    List<String> texts,
    String from,
    String to,
  ) async => throw _unavailable;
}
