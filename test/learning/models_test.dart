import 'dart:convert';

import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/models/attempt.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:audio_player/learning/models/pronunciation_result.dart';
import 'package:audio_player/learning/models/segment.dart';
import 'package:audio_player/learning/models/vocab_card.dart';
import 'package:audio_player/learning/services/tutor.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> roundTrip(Map<String, Object?> json) =>
    (jsonDecode(jsonEncode(json)) as Map<String, Object?>);

PronunciationResult buildResult({bool withPhonemes = true}) =>
    PronunciationResult(
      overall: 82.5,
      accuracy: 80,
      fluency: 90.25,
      words: [
        WordScore(
          word: 'hello',
          score: 91,
          status: WordStatus.ok,
          phonemes: withPhonemes
              ? const [
                  PhonemeScore(phoneme: 'h', score: 95),
                  PhonemeScore(phoneme: 'ə', score: 70.5),
                ]
              : null,
        ),
        WordScore(word: 'world', score: 40, status: WordStatus.weak),
      ],
    );

typedef Parser = Object? Function(Map<String, Object?> json);

/// Vérifie qu'un JSON valide est accepté, que chaque clé obligatoire absente
/// ou nulle et chaque valeur mal typée lèvent une [FormatException], et que
/// les clés optionnelles acceptent `null`.
void expectJsonContract(
  Parser parse,
  Map<String, Object?> valid, {
  required List<String> required,
  required List<(String, Object?)> invalid,
  List<String> nullable = const [],
}) {
  expect(() => parse(valid), returnsNormally);
  for (final key in required) {
    expect(
      () => parse({...valid}..remove(key)),
      throwsFormatException,
      reason: 'clé "$key" absente',
    );
    expect(
      () => parse({...valid, key: null}),
      throwsFormatException,
      reason: 'clé "$key" nulle',
    );
  }
  for (final (key, value) in invalid) {
    expect(
      () => parse({...valid, key: value}),
      throwsFormatException,
      reason: '$key = $value',
    );
  }
  for (final key in nullable) {
    expect(
      () => parse({...valid, key: null}),
      returnsNormally,
      reason: 'clé "$key" nulle',
    );
  }
}

void main() {
  group('Segment', () {
    const full = Segment(
      index: 3,
      start: Duration(milliseconds: 1500),
      end: Duration(milliseconds: 4200),
      text: 'Hello world',
      translation: 'Bonjour le monde',
      source: SegmentSource.lrc,
    );
    const minimal = Segment(
      index: 0,
      start: Duration.zero,
      end: Duration(seconds: 2),
      text: 'Hi',
      source: SegmentSource.auto,
    );

    test('aller-retour JSON avec et sans traduction', () {
      expect(Segment.fromJson(roundTrip(full.toJson())), full);
      expect(Segment.fromJson(roundTrip(minimal.toJson())), minimal);
    });

    test('durées en millisecondes entières, énumération par nom', () {
      final json = full.toJson();
      expect(json['start_ms'], 1500);
      expect(json['end_ms'], 4200);
      expect(json['source'], 'lrc');
      expect(minimal.toJson(), containsPair('translation', null));
    });

    test('lecture tolérante aux num', () {
      final json = full.toJson()
        ..['start_ms'] = 1500.0
        ..['idx'] = 3.0;
      expect(Segment.fromJson(json), full);
    });

    test('égalité et hashCode', () {
      const same = Segment(
        index: 0,
        start: Duration.zero,
        end: Duration(seconds: 2),
        text: 'Hi',
        source: SegmentSource.auto,
      );
      expect(same, minimal);
      expect(same.hashCode, minimal.hashCode);
      expect(full, isNot(minimal));
    });

    test('champ invalide : FormatException', () {
      expect(
        () => Segment.fromJson(full.toJson()..['source'] = 'inconnu'),
        throwsFormatException,
      );
      expect(
        () => Segment.fromJson(full.toJson()..['text'] = 5),
        throwsFormatException,
      );
    });
  });

  group('ContentProfile', () {
    test('valeurs par défaut', () {
      const profile = ContentProfile(
        songPath: '/a.mp3',
        kind: ContentKind.music,
      );
      expect(profile.language, 'en');
      expect(profile.level, isNull);
    });

    test('aller-retour JSON avec et sans niveau', () {
      const withLevel = ContentProfile(
        songPath: '/a.mp3',
        language: 'es',
        level: CefrLevel.b2,
        kind: ContentKind.speech,
      );
      const without = ContentProfile(
        songPath: '/b.mp3',
        kind: ContentKind.music,
      );
      expect(ContentProfile.fromJson(roundTrip(withLevel.toJson())), withLevel);
      expect(ContentProfile.fromJson(roundTrip(without.toJson())), without);
      expect(withLevel.toJson()['level'], 'b2');
      expect(without.toJson(), containsPair('level', null));
    });

    test('langue absente du JSON : en', () {
      final profile = ContentProfile.fromJson({
        'song_path': '/a.mp3',
        'kind': 'music',
      });
      expect(profile.language, 'en');
    });

    test('égalité et hashCode', () {
      const a = ContentProfile(songPath: '/a.mp3', kind: ContentKind.music);
      const b = ContentProfile(songPath: '/a.mp3', kind: ContentKind.music);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a,
        isNot(
          const ContentProfile(songPath: '/a.mp3', kind: ContentKind.speech),
        ),
      );
    });

    test('CefrLevel.label', () {
      expect(CefrLevel.values.map((l) => l.label), [
        'A1',
        'A2',
        'B1',
        'B2',
        'C1',
        'C2',
      ]);
    });
  });

  group('PronunciationResult', () {
    test('aller-retour JSON avec phonèmes', () {
      final result = buildResult();
      expect(PronunciationResult.fromJson(roundTrip(result.toJson())), result);
    });

    test('aller-retour JSON sans phonèmes', () {
      final result = buildResult(withPhonemes: false);
      final json = roundTrip(result.toJson());
      final decoded = PronunciationResult.fromJson(json);
      expect(decoded, result);
      expect(decoded.words.first.phonemes, isNull);
    });

    test('entiers JSON lus comme double', () {
      final decoded = PronunciationResult.fromJson({
        'overall': 80,
        'accuracy': 70,
        'fluency': 90,
        'words': <Object?>[],
      });
      expect(decoded.overall, 80.0);
      expect(decoded.words, isEmpty);
    });

    test('égalité profonde et hashCode', () {
      expect(buildResult(), buildResult());
      expect(buildResult().hashCode, buildResult().hashCode);
      expect(buildResult(), isNot(buildResult(withPhonemes: false)));
      expect(
        WordScore(word: 'a', score: 1, status: WordStatus.ok),
        isNot(WordScore(word: 'a', score: 1, status: WordStatus.extra)),
      );
      expect(
        const PhonemeScore(phoneme: 'a', score: 1),
        isNot(const PhonemeScore(phoneme: 'a', score: 2)),
      );
    });

    test('listes non modifiables et copiées', () {
      final source = [WordScore(word: 'a', score: 1, status: WordStatus.ok)];
      final result = PronunciationResult(
        overall: 1,
        accuracy: 1,
        fluency: 1,
        words: source,
      );
      source.clear();
      expect(result.words, hasLength(1));
      expect(
        () => result.words.add(
          WordScore(word: 'b', score: 1, status: WordStatus.ok),
        ),
        throwsUnsupportedError,
      );
      final phonemes = [const PhonemeScore(phoneme: 'a', score: 1)];
      final word = WordScore(
        word: 'a',
        score: 1,
        status: WordStatus.ok,
        phonemes: phonemes,
      );
      phonemes.clear();
      expect(word.phonemes, hasLength(1));
      expect(
        () => word.phonemes!.add(const PhonemeScore(phoneme: 'b', score: 1)),
        throwsUnsupportedError,
      );
    });
  });

  group('Attempt', () {
    final createdAt = DateTime(2026, 5, 4, 12, 30, 15);
    final base = Attempt(
      songPath: '/a.mp3',
      segmentIndex: 2,
      start: const Duration(seconds: 10),
      end: const Duration(seconds: 14),
      recordingPath: '/rec/1.m4a',
      createdAt: createdAt,
    );

    test('aller-retour JSON sans id ni résultat', () {
      final json = roundTrip(base.toJson());
      expect(json.containsKey('id'), isFalse);
      expect(json, containsPair('result_json', null));
      expect(Attempt.fromJson(json), base);
    });

    test('aller-retour JSON complet', () {
      final full = base.copyWith(id: 7, result: buildResult());
      final json = roundTrip(full.toJson());
      expect(json['created_at'], createdAt.millisecondsSinceEpoch);
      expect(json['start_ms'], 10000);
      expect(Attempt.fromJson(json), full);
    });

    test('copyWith : champs nuls conservent la valeur', () {
      final withResult = base.copyWith(id: 1, result: buildResult());
      final copy = withResult.copyWith(segmentIndex: 5);
      expect(copy.segmentIndex, 5);
      expect(copy.id, 1);
      expect(copy.result, buildResult());
      expect(copy.songPath, base.songPath);
      expect(withResult.copyWith(), withResult);
    });

    test('égalité et hashCode', () {
      final a = base.copyWith(result: buildResult());
      final b = base.copyWith(result: buildResult());
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(base));
      expect(base.copyWith(id: 1), isNot(base));
    });
  });

  group('VocabCard', () {
    final createdAt = DateTime(2026, 1, 2, 3, 4, 5);
    final dueAt = DateTime(2026, 1, 3);
    final base = VocabCard(
      text: 'thread',
      kind: VocabKind.word,
      songPath: '/a.mp3',
      startMs: 1000,
      endMs: 2000,
      createdAt: createdAt,
      dueAt: dueAt,
    );

    test('valeurs par défaut', () {
      expect(base.intervalDays, 0);
      expect(base.ease, 2.5);
      expect(base.reps, 0);
      expect(base.lapses, 0);
      expect(base.id, isNull);
    });

    test('aller-retour JSON minimal', () {
      final json = roundTrip(base.toJson());
      expect(json.containsKey('id'), isFalse);
      expect(json, containsPair('translation', null));
      expect(json, containsPair('note', null));
      expect(VocabCard.fromJson(json), base);
    });

    test('aller-retour JSON complet', () {
      final full = base.copyWith(
        id: 4,
        translation: 'fil',
        note: 'sens figuré possible',
        kind: VocabKind.phrase,
        intervalDays: 6,
        ease: 2.1,
        reps: 3,
        lapses: 1,
      );
      expect(VocabCard.fromJson(roundTrip(full.toJson())), full);
    });

    test('lecture tolérante aux num et champs SRS absents', () {
      final json = roundTrip(base.toJson())
        ..['start_ms'] = 1000.0
        ..['ease'] = 3
        ..remove('interval_days')
        ..remove('reps')
        ..remove('lapses');
      final card = VocabCard.fromJson(json);
      expect(card.startMs, 1000);
      expect(card.ease, 3.0);
      expect(card.intervalDays, 0);
      expect(card.reps, 0);
    });

    test('copyWith conserve les valeurs et remplace celles données', () {
      final copy = base.copyWith(reps: 2, dueAt: DateTime(2026, 2, 1));
      expect(copy.reps, 2);
      expect(copy.dueAt, DateTime(2026, 2, 1));
      expect(copy.text, 'thread');
      expect(base.copyWith(), base);
    });

    test('égalité et hashCode', () {
      final same = base.copyWith();
      expect(same, base);
      expect(same.hashCode, base.hashCode);
      expect(base.copyWith(lapses: 1), isNot(base));
      expect(base.copyWith(ease: 2.6), isNot(base));
    });
  });

  group('nombres non finis : FormatException', () {
    final json = const Segment(
      index: 0,
      start: Duration.zero,
      end: Duration(seconds: 1),
      text: 'a',
      source: SegmentSource.lrc,
    ).toJson();

    test('entier : infini et NaN refusés', () {
      for (final value in [
        double.infinity,
        double.negativeInfinity,
        double.nan,
      ]) {
        expect(
          () => Segment.fromJson({...json, 'start_ms': value}),
          throwsFormatException,
          reason: '$value',
        );
        expect(
          () => Segment.fromJson({...json, 'idx': value}),
          throwsFormatException,
          reason: '$value',
        );
      }
    });

    test('entier facultatif : infini refusé', () {
      final card = VocabCard(
        text: 'a',
        kind: VocabKind.word,
        songPath: '/a.mp3',
        startMs: 0,
        endMs: 1,
        createdAt: DateTime(2026),
        dueAt: DateTime(2026),
      ).toJson();
      expect(
        () => VocabCard.fromJson({...card, 'id': double.infinity}),
        throwsFormatException,
      );
      expect(
        () => VocabCard.fromJson({...card, 'reps': double.nan}),
        throwsFormatException,
      );
    });

    test('double : infini et NaN refusés', () {
      for (final value in [double.infinity, double.nan]) {
        expect(
          () => PhonemeScore.fromJson({'phoneme': 'a', 'score': value}),
          throwsFormatException,
          reason: '$value',
        );
      }
    });
  });

  group('JSON invalide : FormatException', () {
    final result = buildResult().toJson();
    final word =
        (result['words']! as List<Object?>).first! as Map<String, Object?>;
    final date = DateTime(2026, 5, 4).millisecondsSinceEpoch;
    final validCard = <String, Object?>{
      'text': 'a',
      'kind': 'word',
      'song_path': '/a.mp3',
      'start_ms': 0,
      'end_ms': 1,
      'created_at': date,
      'due_at': date,
    };

    test('Segment', () {
      expectJsonContract(
        Segment.fromJson,
        const Segment(
          index: 1,
          start: Duration.zero,
          end: Duration(seconds: 1),
          text: 'a',
          source: SegmentSource.manual,
        ).toJson(),
        required: ['idx', 'start_ms', 'end_ms', 'text', 'source'],
        invalid: [
          ('idx', '1'),
          ('start_ms', '0'),
          ('end_ms', true),
          ('text', 5),
          ('translation', 5),
          ('source', 'inconnu'),
          ('source', 3),
        ],
        nullable: ['translation'],
      );
    });

    test('ContentProfile', () {
      expectJsonContract(
        ContentProfile.fromJson,
        const ContentProfile(
          songPath: '/a.mp3',
          level: CefrLevel.a1,
          kind: ContentKind.music,
        ).toJson(),
        required: ['song_path', 'kind'],
        invalid: [
          ('song_path', 1),
          ('language', 1),
          ('level', 'c3'),
          ('level', 1),
          ('kind', 'inconnu'),
        ],
        nullable: ['language', 'level'],
      );
    });

    test('PronunciationResult, mots et phonèmes imbriqués', () {
      Object? phonemes(Object? raw) => <Object?>[
        {...word, 'phonemes': raw},
      ];
      expectJsonContract(
        PronunciationResult.fromJson,
        result,
        required: ['overall', 'accuracy', 'fluency', 'words'],
        invalid: [
          ('overall', '1'),
          ('accuracy', 'x'),
          ('fluency', const <Object?>[]),
          ('words', 'x'),
          ('words', const <Object?>[1]),
          (
            'words',
            <Object?>[
              {...word}..remove('word'),
            ],
          ),
          (
            'words',
            <Object?>[
              {...word, 'score': 'x'},
            ],
          ),
          (
            'words',
            <Object?>[
              {...word, 'status': 'inconnu'},
            ],
          ),
          ('words', phonemes('x')),
          ('words', phonemes(const <Object?>[1])),
          (
            'words',
            phonemes(<Object?>[
              {'phoneme': 1, 'score': 1},
            ]),
          ),
          (
            'words',
            phonemes(<Object?>[
              {'phoneme': 'a'},
            ]),
          ),
        ],
      );
    });

    test('Attempt', () {
      expectJsonContract(
        Attempt.fromJson,
        {
          'song_path': '/a.mp3',
          'segment_index': 0,
          'start_ms': 0,
          'end_ms': 1000,
          'recording_path': '/r.m4a',
          'created_at': date,
        },
        required: [
          'song_path',
          'start_ms',
          'end_ms',
          'recording_path',
          'created_at',
        ],
        invalid: [
          ('id', 'x'),
          ('created_at', 'pas une date'),
          ('created_at', 1.5),
          ('result_json', 'x'),
          ('result_json', 5),
          ('result_json', '[]'),
          ('result_json', '{}'),
          ('result_json', '"texte"'),
        ],
        nullable: ['id', 'segment_index', 'result_json'],
      );
    });

    test('VocabCard', () {
      expectJsonContract(
        VocabCard.fromJson,
        validCard,
        required: [
          'text',
          'kind',
          'song_path',
          'start_ms',
          'end_ms',
          'created_at',
          'due_at',
        ],
        invalid: [
          ('id', 'a'),
          ('kind', 'inconnu'),
          ('translation', 1),
          ('note', 2),
          ('created_at', 'zz'),
          ('due_at', '12'),
          ('interval_days', '1'),
          ('ease', 'x'),
          ('reps', 'x'),
          ('lapses', const <Object?>[]),
        ],
        nullable: [
          'id',
          'translation',
          'note',
          'interval_days',
          'ease',
          'reps',
          'lapses',
        ],
      );
    });

    test('valeurs optionnelles nulles : défauts appliqués', () {
      final card = VocabCard.fromJson({
        ...validCard,
        'ease': null,
        'reps': null,
      });
      expect(card.ease, 2.5);
      expect(card.reps, 0);
      expect(
        ContentProfile.fromJson({
          'song_path': '/a.mp3',
          'kind': 'speech',
          'language': null,
        }).language,
        'en',
      );
    });
  });

  group('égalité profonde : cas limites', () {
    test('ordre des mots et des phonèmes significatif', () {
      final a = WordScore(word: 'a', score: 1, status: WordStatus.ok);
      final b = WordScore(word: 'b', score: 2, status: WordStatus.weak);
      PronunciationResult of(List<WordScore> words) => PronunciationResult(
        overall: 1,
        accuracy: 1,
        fluency: 1,
        words: words,
      );
      expect(of([a, b]), of([a, b]));
      expect(of([a, b]).hashCode, of([a, b]).hashCode);
      expect(of([a, b]), isNot(of([b, a])));
      expect(of([a, b]), isNot(of([a])));

      const p1 = PhonemeScore(phoneme: 'a', score: 1);
      const p2 = PhonemeScore(phoneme: 'b', score: 2);
      WordScore withPhonemes(List<PhonemeScore>? p) =>
          WordScore(word: 'w', score: 1, status: WordStatus.ok, phonemes: p);
      expect(withPhonemes([p1, p2]), withPhonemes([p1, p2]));
      expect(withPhonemes([p1, p2]).hashCode, withPhonemes([p1, p2]).hashCode);
      expect(withPhonemes([p1, p2]), isNot(withPhonemes([p2, p1])));
      expect(withPhonemes(const []), isNot(withPhonemes(null)));
    });

    test("chaque champ de Segment participe à l'égalité", () {
      Segment build({
        int index = 0,
        int start = 0,
        int end = 1000,
        String text = 't',
        String? translation,
        SegmentSource source = SegmentSource.lrc,
      }) => Segment(
        index: index,
        start: Duration(milliseconds: start),
        end: Duration(milliseconds: end),
        text: text,
        translation: translation,
        source: source,
      );
      final base = build();
      expect(build(), base);
      expect(build().hashCode, base.hashCode);
      for (final other in [
        build(index: 1),
        build(start: 1),
        build(end: 1001),
        build(text: 'u'),
        build(translation: 'x'),
        build(source: SegmentSource.auto),
      ]) {
        expect(other, isNot(base));
      }
    });

    test('Attempt : un résultat différent rend les tentatives différentes', () {
      final base = Attempt(
        songPath: '/a.mp3',
        segmentIndex: 0,
        start: Duration.zero,
        end: const Duration(seconds: 1),
        recordingPath: '/r.m4a',
        createdAt: DateTime(2026),
      );
      expect(
        base.copyWith(result: buildResult()),
        isNot(base.copyWith(result: buildResult(withPhonemes: false))),
      );
    });

    test("date locale : l'aller-retour JSON conserve l'égalité", () {
      final card = VocabCard(
        text: 'a',
        kind: VocabKind.word,
        songPath: '/a.mp3',
        startMs: 0,
        endMs: 1,
        createdAt: DateTime(2026, 3, 4, 5, 6, 7),
        dueAt: DateTime(2026, 3, 5),
      );
      expect(VocabCard.fromJson(roundTrip(card.toJson())), card);
    });
  });

  group('JSON aligné sur SQLite', () {
    test('Segment : clés snake_case et idx', () {
      final json = const Segment(
        index: 4,
        start: Duration(milliseconds: 10),
        end: Duration(milliseconds: 20),
        text: 'a',
        source: SegmentSource.manual,
      ).toJson();
      expect(json.keys, containsAll(['idx', 'start_ms', 'end_ms', 'source']));
      expect(json.containsKey('index'), isFalse);
    });

    test('ContentProfile : song_path', () {
      final json = const ContentProfile(
        songPath: '/a.mp3',
        kind: ContentKind.music,
      ).toJson();
      expect(json['song_path'], '/a.mp3');
    });

    test('Attempt : dates en millisecondes, clés snake_case', () {
      final createdAt = DateTime.fromMillisecondsSinceEpoch(1700000000123);
      final json = Attempt(
        songPath: '/a.mp3',
        segmentIndex: 1,
        start: Duration.zero,
        end: const Duration(seconds: 1),
        recordingPath: '/r.m4a',
        createdAt: createdAt,
      ).toJson();
      expect(json['created_at'], 1700000000123);
      expect(
        json.keys,
        containsAll(['song_path', 'segment_index', 'recording_path']),
      );
      expect(Attempt.fromJson(json).createdAt, createdAt);
    });

    test('VocabCard : clés et dates en millisecondes', () {
      final json = VocabCard(
        text: 'a',
        kind: VocabKind.word,
        songPath: '/a.mp3',
        startMs: 0,
        endMs: 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
        dueAt: DateTime.fromMillisecondsSinceEpoch(2000),
      ).toJson();
      expect(json['created_at'], 1000);
      expect(json['due_at'], 2000);
      expect(json['interval_days'], 0);
      expect(json.keys, containsAll(['song_path', 'start_ms', 'end_ms']));
    });
  });

  group('Attempt sans segment', () {
    final base = Attempt(
      songPath: '/a.mp3',
      start: Duration.zero,
      end: const Duration(seconds: 3),
      recordingPath: '/r.m4a',
      createdAt: DateTime(2026, 1, 1),
    );

    test('segmentIndex nul : omis du JSON, aller-retour', () {
      expect(base.segmentIndex, isNull);
      final json = roundTrip(base.toJson());
      expect(json, containsPair('segment_index', null));
      expect(Attempt.fromJson(json), base);
    });

    test('égalité distingue segment nul et segment 0', () {
      expect(base.copyWith(segmentIndex: 0), isNot(base));
    });
  });

  group("copyWith : drapeaux d'effacement", () {
    test('Attempt.clearResult', () {
      final withResult = Attempt(
        songPath: '/a.mp3',
        segmentIndex: 0,
        start: Duration.zero,
        end: const Duration(seconds: 1),
        recordingPath: '/r.m4a',
        createdAt: DateTime(2026),
        result: buildResult(),
      );
      expect(withResult.copyWith(clearResult: true).result, isNull);
      expect(withResult.copyWith().result, buildResult());
      expect(withResult.copyWith(clearResult: true).songPath, '/a.mp3');
    });

    test('VocabCard.clearTranslation et clearNote', () {
      final card = VocabCard(
        text: 'a',
        kind: VocabKind.word,
        translation: 't',
        note: 'n',
        songPath: '/a.mp3',
        startMs: 0,
        endMs: 1,
        createdAt: DateTime(2026),
        dueAt: DateTime(2026),
      );
      expect(card.copyWith(clearTranslation: true).translation, isNull);
      expect(card.copyWith(clearTranslation: true).note, 'n');
      expect(card.copyWith(clearNote: true).note, isNull);
      expect(card.copyWith(clearNote: true).translation, 't');
      expect(card.copyWith().translation, 't');
    });
  });

  group('lecture JSON stricte', () {
    final segment = const Segment(
      index: 0,
      start: Duration.zero,
      end: Duration(seconds: 1),
      text: 'a',
      source: SegmentSource.lrc,
    ).toJson();

    test('entier : non-entier refusé, flottant entier accepté', () {
      expect(
        () => Segment.fromJson({...segment, 'start_ms': 1.7}),
        throwsFormatException,
      );
      expect(
        () => Segment.fromJson({...segment, 'idx': 0.5}),
        throwsFormatException,
      );
      expect(
        Segment.fromJson({...segment, 'start_ms': 5.0}).start.inMilliseconds,
        5,
      );
    });

    test('entier facultatif : non-entier refusé', () {
      final json = Attempt(
        songPath: '/a.mp3',
        start: Duration.zero,
        end: const Duration(seconds: 1),
        recordingPath: '/r.m4a',
        createdAt: DateTime(2026),
      ).toJson();
      expect(
        () => Attempt.fromJson({...json, 'segment_index': 1.5}),
        throwsFormatException,
      );
      expect(
        () => Attempt.fromJson({...json, 'id': 2.5}),
        throwsFormatException,
      );
    });

    test('objets imbriqués : clés non String refusées, result_json décodé', () {
      final result = buildResult().toJson();
      final json = Attempt(
        songPath: '/a.mp3',
        start: Duration.zero,
        end: const Duration(seconds: 1),
        recordingPath: '/r.m4a',
        createdAt: DateTime(2026),
      ).toJson();
      expect(
        () => PronunciationResult.fromJson({
          ...result,
          'words': <Object?>[
            <Object?, Object?>{2: 'x'},
          ],
        }),
        throwsFormatException,
      );
      expect(
        Attempt.fromJson({...json, 'result_json': jsonEncode(result)}).result,
        buildResult(),
      );
    });
  });

  group('toJson : colonnes nullables explicites', () {
    Attempt buildAttempt({PronunciationResult? result}) => Attempt(
      songPath: '/a',
      start: Duration.zero,
      end: const Duration(seconds: 1),
      recordingPath: '/r',
      createdAt: DateTime(2026),
      result: result,
    );
    VocabCard buildCard({String? translation, String? note}) => VocabCard(
      text: 'a',
      kind: VocabKind.word,
      translation: translation,
      note: note,
      songPath: '/a',
      startMs: 0,
      endMs: 1,
      createdAt: DateTime(2026),
      dueAt: DateTime(2026),
    );

    test('Segment, ContentProfile, Attempt, VocabCard', () {
      const segment = Segment(
        index: 0,
        start: Duration.zero,
        end: Duration(seconds: 1),
        text: 'a',
        source: SegmentSource.auto,
      );
      expect(segment.toJson(), containsPair('translation', null));
      expect(
        const ContentProfile(songPath: '/a', kind: ContentKind.music).toJson(),
        containsPair('level', null),
      );
      final attempt = buildAttempt().toJson();
      expect(attempt.containsKey('id'), isFalse);
      expect(attempt, containsPair('segment_index', null));
      expect(attempt, containsPair('result_json', null));
      final card = buildCard().toJson();
      expect(card.containsKey('id'), isFalse);
      expect(card, containsPair('translation', null));
      expect(card, containsPair('note', null));
    });

    test('un champ vidé par clear* ressort à null dans le JSON', () {
      final card = buildCard(
        translation: 't',
        note: 'n',
      ).copyWith(clearTranslation: true, clearNote: true).toJson();
      expect(card, containsPair('translation', null));
      expect(card, containsPair('note', null));
      final attempt = buildAttempt(
        result: buildResult(),
      ).copyWith(clearResult: true).toJson();
      expect(attempt, containsPair('result_json', null));
    });

    test('Attempt.result_json : chaîne JSON du résultat', () {
      final attempt = buildAttempt(result: buildResult());
      final json = attempt.toJson();
      expect(json['result_json'], isA<String>());
      expect(
        jsonDecode(json['result_json']! as String),
        buildResult().toJson(),
      );
      expect(json.containsKey('result'), isFalse);
      expect(Attempt.fromJson(json), attempt);
    });
  });

  test('defaultEase', () {
    expect(defaultEase, 2.5);
    final card = VocabCard(
      text: 'a',
      kind: VocabKind.word,
      songPath: '/a',
      startMs: 0,
      endMs: 1,
      createdAt: DateTime(2026),
      dueAt: DateTime(2026),
    );
    expect(card.ease, defaultEase);
    final json = card.toJson()..remove('ease');
    expect(VocabCard.fromJson(json).ease, defaultEase);
  });

  test('langue par défaut commune', () {
    expect(defaultTargetLanguage, 'en');
    expect(
      const ContentProfile(songPath: '/a', kind: ContentKind.music).language,
      defaultTargetLanguage,
    );
    expect(
      const TutorContext(mode: TutorMode.conversation).language,
      defaultTargetLanguage,
    );
    expect(learningTargetLang.value, defaultTargetLanguage);
  });
}
