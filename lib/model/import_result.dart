import 'package:audio_player/utils/formatters.dart';

class ImportResult {
  final int loaded;
  final int skipped;

  const ImportResult({required this.loaded, required this.skipped});

  String get message {
    if (loaded == 0 && skipped == 0) {
      return 'Aucun fichier audio dans ce dossier';
    }
    final ignored = skipped == 0 ? '' : ', ${pluralize(skipped, 'ignoré')}';
    if (loaded == 0) return 'Aucun morceau lisible$ignored';
    return '${pluralize(loaded, 'morceau', 'morceaux')} ${pluralWord(loaded, 'chargé')}$ignored';
  }
}
