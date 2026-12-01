import 'package:audio_player/learning/models/json_helpers.dart';

const defaultEase = 2.5;

enum VocabKind { word, phrase }

class VocabCard {
  const VocabCard({
    this.id,
    required this.text,
    required this.kind,
    this.translation,
    this.note,
    required this.songPath,
    required this.startMs,
    required this.endMs,
    required this.createdAt,
    required this.dueAt,
    this.intervalDays = 0,
    this.ease = defaultEase,
    this.reps = 0,
    this.lapses = 0,
  });

  factory VocabCard.fromJson(Map<String, Object?> json) => VocabCard(
    id: readIntOrNull(json, 'id'),
    text: readString(json, 'text'),
    kind: readEnum(json, 'kind', VocabKind.values),
    translation: readStringOrNull(json, 'translation'),
    note: readStringOrNull(json, 'note'),
    songPath: readString(json, 'song_path'),
    startMs: readInt(json, 'start_ms'),
    endMs: readInt(json, 'end_ms'),
    createdAt: readDateMs(json, 'created_at'),
    dueAt: readDateMs(json, 'due_at'),
    intervalDays: readIntOrNull(json, 'interval_days') ?? 0,
    ease: json['ease'] == null ? defaultEase : readDouble(json, 'ease'),
    reps: readIntOrNull(json, 'reps') ?? 0,
    lapses: readIntOrNull(json, 'lapses') ?? 0,
  );

  final int? id;
  final String text;
  final VocabKind kind;
  final String? translation;
  final String? note;
  final String songPath;
  final int startMs;
  final int endMs;
  final DateTime createdAt;
  final DateTime dueAt;
  final int intervalDays;
  final double ease;
  final int reps;
  final int lapses;

  VocabCard copyWith({
    int? id,
    String? text,
    VocabKind? kind,
    String? translation,
    String? note,
    String? songPath,
    int? startMs,
    int? endMs,
    DateTime? createdAt,
    DateTime? dueAt,
    int? intervalDays,
    double? ease,
    int? reps,
    int? lapses,
    bool clearTranslation = false,
    bool clearNote = false,
  }) => VocabCard(
    id: id ?? this.id,
    text: text ?? this.text,
    kind: kind ?? this.kind,
    translation: clearTranslation ? null : (translation ?? this.translation),
    note: clearNote ? null : (note ?? this.note),
    songPath: songPath ?? this.songPath,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    createdAt: createdAt ?? this.createdAt,
    dueAt: dueAt ?? this.dueAt,
    intervalDays: intervalDays ?? this.intervalDays,
    ease: ease ?? this.ease,
    reps: reps ?? this.reps,
    lapses: lapses ?? this.lapses,
  );

  Map<String, Object?> toJson() => {
    if (id != null) 'id': id,
    'text': text,
    'kind': kind.name,
    'translation': translation,
    'note': note,
    'song_path': songPath,
    'start_ms': startMs,
    'end_ms': endMs,
    'created_at': createdAt.millisecondsSinceEpoch,
    'due_at': dueAt.millisecondsSinceEpoch,
    'interval_days': intervalDays,
    'ease': ease,
    'reps': reps,
    'lapses': lapses,
  };

  @override
  bool operator ==(Object other) =>
      other is VocabCard &&
      other.id == id &&
      other.text == text &&
      other.kind == kind &&
      other.translation == translation &&
      other.note == note &&
      other.songPath == songPath &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.createdAt == createdAt &&
      other.dueAt == dueAt &&
      other.intervalDays == intervalDays &&
      other.ease == ease &&
      other.reps == reps &&
      other.lapses == lapses;

  @override
  int get hashCode => Object.hash(
    id,
    text,
    kind,
    translation,
    note,
    songPath,
    startMs,
    endMs,
    createdAt,
    dueAt,
    intervalDays,
    ease,
    reps,
    lapses,
  );

  @override
  String toString() => 'VocabCard($id, $text)';
}
