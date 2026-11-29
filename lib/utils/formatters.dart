String formatDuration(Duration duration) {
  final d = duration.isNegative ? Duration.zero : duration;
  String twoDigits(int n) => n.toString().padLeft(2, '0');
  final minutes = twoDigits(d.inMinutes.remainder(60));
  final seconds = twoDigits(d.inSeconds.remainder(60));
  return d.inHours > 0 ? '${d.inHours}:$minutes:$seconds' : '$minutes:$seconds';
}

/// Mot accordé en nombre (pluriel dès 2) ; [plural] vaut `singular + 's'` par
/// défaut.
String pluralWord(int count, String singular, [String? plural]) =>
    count > 1 ? (plural ?? '${singular}s') : singular;

/// « 1 morceau », « 3 morceaux ».
String pluralize(int count, String singular, [String? plural]) =>
    '$count ${pluralWord(count, singular, plural)}';
