import 'package:audio_player/model/ab_loop.dart';

String _clock(Duration duration, {required bool padMinutes}) {
  final d = duration.isNegative ? Duration.zero : duration;
  String twoDigits(int n) => n.toString().padLeft(2, '0');
  final seconds = twoDigits(d.inSeconds.remainder(60));
  if (d.inHours > 0) {
    return '${d.inHours}:${twoDigits(d.inMinutes.remainder(60))}:$seconds';
  }
  final minutes = padMinutes ? twoDigits(d.inMinutes) : '${d.inMinutes}';
  return '$minutes:$seconds';
}

String formatDuration(Duration duration) => _clock(duration, padMinutes: true);

/// Annonce vocale de la position : « 1:23 sur 3:45 » (minutes sans zéro de
/// tête, « 1:02:05 » au-delà d'une heure).
String durationSemantics(Duration position, Duration total) =>
    '${_clock(position, padMinutes: false)} sur '
    '${_clock(total, padMinutes: false)}';

/// Mot accordé en nombre (pluriel dès 2) ; [plural] vaut `singular + 's'` par
/// défaut.
String pluralWord(int count, String singular, [String? plural]) =>
    count > 1 ? (plural ?? '${singular}s') : singular;

/// « 1 morceau », « 3 morceaux ».
String pluralize(int count, String singular, [String? plural]) =>
    '$count ${pluralWord(count, singular, plural)}';

/// « 0,5× », « 1× », « 1,25× ».
String formatSpeed(double speed) {
  final text = speed == speed.roundToDouble()
      ? '${speed.round()}'
      : '$speed'.replaceAll('.', ',');
  return '$text×';
}

/// « A 01:23 – B 02:10 » ; « B non posé » tant que la fin manque.
String formatAbLoop(AbLoop? loop) {
  if (loop == null) return 'Aucune boucle';
  final end = loop.end;
  return 'A ${formatDuration(loop.start)} – B '
      '${end == null ? 'non posé' : formatDuration(end)}';
}
