class LrcLine {
  final Duration timestamp;
  final String text;
  const LrcLine({required this.timestamp, required this.text});
}

class LrcParser {
  static final _lineRegex = RegExp(r'\[(\d{2}):(\d{2})\.(\d{2,3})\](.*)');

  static List<LrcLine> parse(String content) {
    final lines = <LrcLine>[];
    for (final raw in content.split('\n')) {
      final match = _lineRegex.firstMatch(raw.trim());
      if (match == null) continue;
      final minutes = int.parse(match.group(1)!);
      final seconds = int.parse(match.group(2)!);
      final centis = int.parse(match.group(3)!.padRight(3, '0'));
      final text = match.group(4)!.trim();
      if (text.isEmpty) continue;
      lines.add(LrcLine(
        timestamp: Duration(minutes: minutes, seconds: seconds, milliseconds: centis),
        text: text,
      ));
    }
    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return lines;
  }
}
