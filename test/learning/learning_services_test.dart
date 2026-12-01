import 'dart:async';
import 'dart:io';

import 'package:audio_player/learning/bridge/learning_player_bridge.dart';
import 'package:audio_player/learning/learning_services.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:audio_player/learning/models/pronunciation_result.dart';
import 'package:audio_player/learning/services/learning_unavailable.dart';
import 'package:audio_player/learning/services/pronunciation_scorer.dart';
import 'package:audio_player/learning/services/speech_recognizer.dart';
import 'package:audio_player/learning/services/translator.dart';
import 'package:audio_player/learning/services/tts_service.dart';
import 'package:audio_player/learning/services/tutor.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _FakeBridge extends Mock implements LearningPlayerBridge {}

class _FakePlayerService extends Mock implements PlayerService {}

class _FakeTranslator implements Translator {
  @override
  Future<String> translate(String text, String from, String to) async =>
      '$text:$from>$to';

  @override
  Future<List<String>> translateAll(
    List<String> texts,
    String from,
    String to,
  ) async => [for (final t in texts) '$t:$from>$to'];
}

Future<void> expectUnavailable(Future<Object?> Function() call) async {
  final future = call();
  await expectLater(future, throwsA(isA<LearningUnavailable>()));
  try {
    await future;
  } on LearningUnavailable catch (e) {
    expect(e.message, isNotEmpty);
    expect(e.toString(), e.message);
    expect(e.reason, LearningUnavailableReason.notConfigured);
  }
}

void main() {
  final file = File('audio.m4a');

  tearDown(() => LearningServices.debugOverride = null);

  group('défauts Unavailable', () {
    test('SpeechRecognizer', () async {
      final services = LearningServices.withDefaults();
      expect(services.speechRecognizer, isA<UnavailableSpeechRecognizer>());
      await expectUnavailable(
        () => services.speechRecognizer.transcribe(file, 'en'),
      );
    });

    test('PronunciationScorer', () async {
      final services = LearningServices.withDefaults();
      expect(
        services.pronunciationScorer,
        isA<UnavailablePronunciationScorer>(),
      );
      await expectUnavailable(
        () => services.pronunciationScorer.score(file, 'hello', 'en'),
      );
    });

    test('TtsService', () async {
      final services = LearningServices.withDefaults();
      expect(services.ttsService, isA<UnavailableTtsService>());
      await expectUnavailable(() => services.ttsService.synthesize('hi', 'v'));
    });

    test('Translator', () async {
      final services = LearningServices.withDefaults();
      expect(services.translator, isA<UnavailableTranslator>());
      await expectUnavailable(
        () => services.translator.translate('hi', 'en', 'fr'),
      );
    });

    test('Translator.translateAll', () async {
      await expectUnavailable(
        () => const UnavailableTranslator().translateAll(['a'], 'en', 'fr'),
      );
    });

    test('TtsService avec vitesse', () async {
      await expectUnavailable(
        () => const UnavailableTtsService().synthesize('a', 'v', speed: 0.8),
      );
    });

    test('Tutor', () async {
      final services = LearningServices.withDefaults();
      expect(services.tutor, isA<UnavailableTutor>());
      await expectUnavailable(
        () => services.tutor.reply(const [
          TutorMessage(role: TutorRole.learner, text: 'hi'),
        ], const TutorContext(mode: TutorMode.conversation)),
      );
    });

    test('un message propre à chaque service', () async {
      final messages = <String>{};
      final calls = <Future<Object?> Function()>[
        () => const UnavailableSpeechRecognizer().transcribe(file, 'en'),
        () => const UnavailablePronunciationScorer().score(file, 'a', 'en'),
        () => const UnavailableTtsService().synthesize('a', 'v'),
        () => const UnavailableTranslator().translate('a', 'en', 'fr'),
        () => const UnavailableTutor().reply(
          const [],
          const TutorContext(mode: TutorMode.explanation),
        ),
      ];
      for (final call in calls) {
        try {
          await call();
        } on LearningUnavailable catch (e) {
          messages.add(e.message);
        }
      }
      expect(messages, hasLength(5));
    });
  });

  group('LearningServices', () {
    test('remplacement de champ', () async {
      final services = LearningServices.withDefaults();
      services.translator = _FakeTranslator();
      expect(await services.translator.translate('a', 'en', 'fr'), 'a:en>fr');
    });

    test('translateAll remplaçable', () async {
      final services = LearningServices.withDefaults(
        translator: _FakeTranslator(),
      );
      expect(await services.translator.translateAll(['a', 'b'], 'en', 'fr'), [
        'a:en>fr',
        'b:en>fr',
      ]);
    });

    test('implémentations fournies au constructeur', () {
      final translator = _FakeTranslator();
      final services = LearningServices.withDefaults(translator: translator);
      expect(services.translator, same(translator));
      expect(services.tutor, isA<UnavailableTutor>());
    });

    test('debugOverride remplace le registre', () {
      final custom = LearningServices.withDefaults();
      LearningServices.debugOverride = custom;
      expect(LearningServices(), same(custom));
      LearningServices.debugOverride = null;
      expect(LearningServices(), isNot(same(custom)));
      expect(LearningServices(), same(LearningServices()));
    });

    test('bridge fourni respecté', () {
      final bridge = _FakeBridge();
      final services = LearningServices.withDefaults(playerBridge: bridge);
      expect(services.playerBridge, same(bridge));
    });

    test('pont par défaut paresseux : PlayerService lu au premier accès', () {
      // Si le pont était créé à la construction, il capturerait le singleton
      // réel (ou échouerait faute de plugin audio) au lieu de la surcharge.
      PlayerService.debugOverride = null;
      final services = LearningServices.withDefaults();
      final fake = _FakePlayerService();
      PlayerService.debugOverride = fake;
      addTearDown(() => PlayerService.debugOverride = null);
      when(() => fake.currentSong).thenReturn(null);

      final bridge = services.playerBridge;
      expect(bridge, isA<PlayerServiceBridge>());
      expect(bridge.currentSong, isNull);
      verify(() => fake.currentSong).called(1);
      expect(services.playerBridge, same(bridge));
    });

    test('pont fourni : PlayerService jamais consulté', () {
      PlayerService.debugOverride = null;
      final bridge = _FakeBridge();
      final services = LearningServices.withDefaults(playerBridge: bridge);
      expect(services.playerBridge, same(bridge));
    });

    test('bridge remplaçable après construction', () {
      final bridge = _FakeBridge();
      final services = LearningServices.withDefaults();
      services.playerBridge = bridge;
      expect(services.playerBridge, same(bridge));
    });
  });

  group('types immuables', () {
    test('Transcript : égalité profonde et liste non modifiable', () {
      const word = TranscriptWord(
        text: 'hi',
        start: Duration.zero,
        end: Duration(seconds: 1),
      );
      final source = [word];
      final a = Transcript(text: 'hi', language: 'en', words: source);
      final b = Transcript(text: 'hi', language: 'en', words: [word]);
      source.clear();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.words, hasLength(1));
      expect(() => a.words.add(word), throwsUnsupportedError);
      expect(a, isNot(Transcript(text: 'hi', language: 'fr', words: [word])));
    });

    test("TranscriptWord : la confiance participe à l'égalité", () {
      const a = TranscriptWord(
        text: 'hi',
        start: Duration.zero,
        end: Duration(seconds: 1),
        confidence: 0.9,
      );
      const same = TranscriptWord(
        text: 'hi',
        start: Duration.zero,
        end: Duration(seconds: 1),
        confidence: 0.9,
      );
      const noConfidence = TranscriptWord(
        text: 'hi',
        start: Duration.zero,
        end: Duration(seconds: 1),
      );
      expect(a, same);
      expect(a.hashCode, same.hashCode);
      expect(a, isNot(noConfidence));
      expect(noConfidence.confidence, isNull);
    });

    test('Tutor : égalité des messages, contexte et réponse', () {
      expect(
        const TutorMessage(role: TutorRole.tutor, text: 'a'),
        const TutorMessage(role: TutorRole.tutor, text: 'a'),
      );
      expect(
        const TutorMessage(role: TutorRole.tutor, text: 'a'),
        isNot(const TutorMessage(role: TutorRole.learner, text: 'a')),
      );
      const context = TutorContext(
        mode: TutorMode.explanation,
        level: CefrLevel.b1,
        sentence: 's',
        selection: 'x',
      );
      expect(
        context,
        const TutorContext(
          mode: TutorMode.explanation,
          level: CefrLevel.b1,
          sentence: 's',
          selection: 'x',
        ),
      );
      expect(context.language, 'en');
      expect(
        const TutorReply(text: 'a', correction: 'b', explanation: 'c'),
        const TutorReply(text: 'a', correction: 'b', explanation: 'c'),
      );
      expect(
        const TutorReply(text: 'a'),
        isNot(const TutorReply(text: 'a', correction: 'b')),
      );
      expect(
        const TutorReply(text: 'a').hashCode,
        const TutorReply(text: 'a').hashCode,
      );
    });

    test('Unavailable lève de façon asynchrone', () {
      Future<PronunciationResult>? future;
      expect(
        () => future = const UnavailablePronunciationScorer().score(
          file,
          'a',
          'en',
        ),
        returnsNormally,
      );
      expect(future, isNotNull);
      unawaited(future!.then<void>((_) {}, onError: (Object _) {}));
    });
  });
}
