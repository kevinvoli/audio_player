import 'package:audio_player/learning/models/json_helpers.dart';

enum SegmentSource { lrc, manual, auto }

class Segment {
  const Segment({
    required this.index,
    required this.start,
    required this.end,
    required this.text,
    this.translation,
    required this.source,
  });

  factory Segment.fromJson(Map<String, Object?> json) => Segment(
    index: readInt(json, 'idx'),
    start: readMs(json, 'start_ms'),
    end: readMs(json, 'end_ms'),
    text: readString(json, 'text'),
    translation: readStringOrNull(json, 'translation'),
    source: readEnum(json, 'source', SegmentSource.values),
  );

  final int index;
  final Duration start;
  final Duration end;
  final String text;
  final String? translation;
  final SegmentSource source;

  Map<String, Object?> toJson() => {
    'idx': index,
    'start_ms': start.inMilliseconds,
    'end_ms': end.inMilliseconds,
    'text': text,
    'translation': translation,
    'source': source.name,
  };

  @override
  bool operator ==(Object other) =>
      other is Segment &&
      other.index == index &&
      other.start == start &&
      other.end == end &&
      other.text == text &&
      other.translation == translation &&
      other.source == source;

  @override
  int get hashCode => Object.hash(index, start, end, text, translation, source);

  @override
  String toString() => 'Segment($index, $start-$end, $text)';
}
