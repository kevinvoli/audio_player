import 'package:audio_player/learning/models/segment.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/utils/timeline_search.dart';

/// Index du segment en cours à [position], ou -1 avant le premier segment.
int segmentIndexAt(Duration position, List<Segment> segments) =>
    lastIndexAtOrBefore(segments, position, (segment) => segment.start);

class SegmentBuildResult {
  SegmentBuildResult({
    required List<Segment> segments,
    required List<int> overlongIndexes,
  }) : segments = List.unmodifiable(segments),
       overlongIndexes = List.unmodifiable(overlongIndexes);

  final List<Segment> segments;

  /// Index des segments restés plus longs que [SegmentBuilder.maxDuration]
  /// faute de ponctuation exploitable.
  final List<int> overlongIndexes;
}

class SegmentBuilder {
  const SegmentBuilder._();

  static const Duration minDuration = Duration(milliseconds: 800);
  static const Duration maxDuration = Duration(seconds: 15);
  static const Duration defaultLastDuration = Duration(seconds: 5);

  static final RegExp _strongBreak = RegExp(
    r'(?<=[.!?;:…])\s+|(?<=[。！？])(?![。！？])\s*',
  );
  static final RegExp _weakBreak = RegExp(r'(?<=,)\s+');

  static SegmentBuildResult fromLrc(List<LrcLine> lines, {Duration? total}) {
    final limit = total != null && total > Duration.zero ? total : null;
    final grouped = _groupByTimestamp(_sortedLines(lines, limit));
    final timed = _withEnds(grouped, limit);
    final merged = _mergeShort(timed);
    final split = merged.expand(_splitLong).toList();
    return _toResult(split);
  }

  static List<LrcLine> _sortedLines(List<LrcLine> lines, Duration? limit) {
    final indexed = <MapEntry<int, LrcLine>>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.text.trim().isEmpty) continue;
      if (limit != null && line.timestamp >= limit) continue;
      indexed.add(MapEntry(i, line));
    }
    indexed.sort((a, b) {
      final byTime = a.value.timestamp.compareTo(b.value.timestamp);
      return byTime != 0 ? byTime : a.key.compareTo(b.key);
    });
    return [for (final entry in indexed) entry.value];
  }

  static List<_Draft> _groupByTimestamp(List<LrcLine> sorted) {
    final groups = <Duration, List<String>>{};
    for (final line in sorted) {
      final texts = groups.putIfAbsent(line.timestamp, () => []);
      final text = line.text.trim();
      if (!texts.contains(text)) texts.add(text);
    }
    return [
      for (final entry in groups.entries)
        _Draft(entry.key, entry.key, entry.value.join(' ')),
    ];
  }

  static List<_Draft> _withEnds(List<_Draft> drafts, Duration? limit) {
    final result = <_Draft>[];
    for (var i = 0; i < drafts.length; i++) {
      final draft = drafts[i];
      final end = i + 1 < drafts.length
          ? drafts[i + 1].start
          : _lastEnd(draft.start, limit);
      result.add(_Draft(draft.start, end, draft.text));
    }
    return result;
  }

  static Duration _lastEnd(Duration start, Duration? limit) =>
      limit != null && limit > start ? limit : start + defaultLastDuration;

  static List<_Draft> _mergeShort(List<_Draft> drafts) {
    final merged = <_Draft>[];
    var i = 0;
    while (i < drafts.length) {
      var current = drafts[i++];
      while (current.duration < minDuration && i < drafts.length) {
        current = current.joinedWith(drafts[i++]);
      }
      merged.add(current);
    }
    if (merged.length > 1 && merged.last.duration < minDuration) {
      final last = merged.removeLast();
      merged.add(merged.removeLast().joinedWith(last));
    }
    return merged;
  }

  static List<_Draft> _splitLong(_Draft draft) {
    if (draft.duration <= maxDuration) return [draft];
    final parts = _splitOnPunctuation(draft.text);
    if (parts.length < 2) return [draft];
    return _mergeShort(_distribute(draft, parts));
  }

  static List<String> _splitOnPunctuation(String text) {
    final strong = text.split(_strongBreak);
    return strong.length > 1 ? strong : text.split(_weakBreak);
  }

  static List<_Draft> _distribute(_Draft draft, List<String> parts) {
    final totalChars = parts.fold<int>(0, (sum, part) => sum + part.length);
    final totalMs = draft.duration.inMilliseconds;
    final result = <_Draft>[];
    var start = draft.start;
    var chars = 0;
    for (var i = 0; i < parts.length; i++) {
      chars += parts[i].length;
      final end = i == parts.length - 1
          ? draft.end
          : draft.start + Duration(milliseconds: totalMs * chars ~/ totalChars);
      result.add(_Draft(start, end, parts[i]));
      start = end;
    }
    return result;
  }

  static SegmentBuildResult _toResult(List<_Draft> drafts) {
    final segments = <Segment>[];
    final overlong = <int>[];
    for (var i = 0; i < drafts.length; i++) {
      final draft = drafts[i];
      segments.add(
        Segment(
          index: i,
          start: draft.start,
          end: draft.end,
          text: draft.text,
          source: SegmentSource.lrc,
        ),
      );
      if (draft.duration > maxDuration) overlong.add(i);
    }
    return SegmentBuildResult(segments: segments, overlongIndexes: overlong);
  }
}

class _Draft {
  const _Draft(this.start, this.end, this.text);

  final Duration start;
  final Duration end;
  final String text;

  Duration get duration => end - start;

  _Draft joinedWith(_Draft next) =>
      _Draft(start, next.end, '$text ${next.text}');
}
