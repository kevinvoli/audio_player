class LrcLine {
  final Duration timestamp;
  final String text;
  const LrcLine({required this.timestamp, required this.text});
}

class LrcParser {
  static final _tagRegex = RegExp(r'\[(\d+):(\d{2})(?:[.:](\d{1,3}))?\]');

  static List<LrcLine> parse(String content) {
    final lines = <LrcLine>[];
    for (final raw in content.split('\n')) {
      final line = raw.trim();
      final tags = <Match>[];
      var offset = 0;
      for (
        var m = _tagRegex.matchAsPrefix(line, offset);
        m != null;
        m = _tagRegex.matchAsPrefix(line, offset)
      ) {
        tags.add(m);
        offset = m.end;
      }
      if (tags.isEmpty) continue;
      final text = line.substring(offset).trim();
      if (text.isEmpty) continue;
      for (final tag in tags) {
        lines.add(
          LrcLine(
            timestamp: Duration(
              minutes: int.parse(tag.group(1)!),
              seconds: int.parse(tag.group(2)!),
              milliseconds: int.parse((tag.group(3) ?? '').padRight(3, '0')),
            ),
            text: text,
          ),
        );
      }
    }
    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return lines;
  }
}
