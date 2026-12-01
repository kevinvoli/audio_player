import 'dart:convert';

import 'package:audio_player/learning/models/json_helpers.dart';
import 'package:audio_player/learning/models/pronunciation_result.dart';

PronunciationResult _decodeResult(String source) {
  final Object? decoded = jsonDecode(source);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('Champ "result_json" : objet attendu');
  }
  return PronunciationResult.fromJson(decoded);
}

class Attempt {
  const Attempt({
    this.id,
    required this.songPath,
    this.segmentIndex,
    required this.start,
    required this.end,
    required this.recordingPath,
    required this.createdAt,
    this.result,
  });

  factory Attempt.fromJson(Map<String, Object?> json) {
    final resultJson = readStringOrNull(json, 'result_json');
    return Attempt(
      id: readIntOrNull(json, 'id'),
      songPath: readString(json, 'song_path'),
      segmentIndex: readIntOrNull(json, 'segment_index'),
      start: readMs(json, 'start_ms'),
      end: readMs(json, 'end_ms'),
      recordingPath: readString(json, 'recording_path'),
      createdAt: readDateMs(json, 'created_at'),
      result: resultJson == null ? null : _decodeResult(resultJson),
    );
  }

  final int? id;
  final String songPath;
  final int? segmentIndex;
  final Duration start;
  final Duration end;
  final String recordingPath;
  final DateTime createdAt;
  final PronunciationResult? result;

  Attempt copyWith({
    int? id,
    String? songPath,
    int? segmentIndex,
    Duration? start,
    Duration? end,
    String? recordingPath,
    DateTime? createdAt,
    PronunciationResult? result,
    bool clearResult = false,
  }) => Attempt(
    id: id ?? this.id,
    songPath: songPath ?? this.songPath,
    segmentIndex: segmentIndex ?? this.segmentIndex,
    start: start ?? this.start,
    end: end ?? this.end,
    recordingPath: recordingPath ?? this.recordingPath,
    createdAt: createdAt ?? this.createdAt,
    result: clearResult ? null : (result ?? this.result),
  );

  Map<String, Object?> toJson() => {
    if (id != null) 'id': id,
    'song_path': songPath,
    'segment_index': segmentIndex,
    'start_ms': start.inMilliseconds,
    'end_ms': end.inMilliseconds,
    'recording_path': recordingPath,
    'created_at': createdAt.millisecondsSinceEpoch,
    'result_json': result == null ? null : jsonEncode(result!.toJson()),
  };

  @override
  bool operator ==(Object other) =>
      other is Attempt &&
      other.id == id &&
      other.songPath == songPath &&
      other.segmentIndex == segmentIndex &&
      other.start == start &&
      other.end == end &&
      other.recordingPath == recordingPath &&
      other.createdAt == createdAt &&
      other.result == result;

  @override
  int get hashCode => Object.hash(
    id,
    songPath,
    segmentIndex,
    start,
    end,
    recordingPath,
    createdAt,
    result,
  );

  @override
  String toString() => 'Attempt($id, $songPath #$segmentIndex)';
}
