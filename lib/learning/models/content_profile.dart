import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/models/json_helpers.dart';

enum ContentKind { speech, music }

enum CefrLevel {
  a1,
  a2,
  b1,
  b2,
  c1,
  c2;

  String get label => name.toUpperCase();
}

class ContentProfile {
  const ContentProfile({
    required this.songPath,
    this.language = defaultTargetLanguage,
    this.level,
    required this.kind,
  });

  factory ContentProfile.fromJson(Map<String, Object?> json) => ContentProfile(
    songPath: readString(json, 'song_path'),
    language: readStringOrNull(json, 'language') ?? defaultTargetLanguage,
    level: readEnumOrNull(json, 'level', CefrLevel.values),
    kind: readEnum(json, 'kind', ContentKind.values),
  );

  final String songPath;
  final String language;
  final CefrLevel? level;
  final ContentKind kind;

  Map<String, Object?> toJson() => {
    'song_path': songPath,
    'language': language,
    'level': level?.name,
    'kind': kind.name,
  };

  @override
  bool operator ==(Object other) =>
      other is ContentProfile &&
      other.songPath == songPath &&
      other.language == language &&
      other.level == level &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(songPath, language, level, kind);

  @override
  String toString() => 'ContentProfile($songPath, $language, $level, $kind)';
}
