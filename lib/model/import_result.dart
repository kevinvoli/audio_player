class ImportResult {
  final int loaded;
  final int skipped;

  const ImportResult({required this.loaded, required this.skipped});

  String get message {
    if (loaded == 0 && skipped == 0) {
      return 'Aucun fichier audio dans ce dossier';
    }
    final ignored = skipped == 0
        ? ''
        : ', $skipped ignoré${skipped > 1 ? 's' : ''}';
    if (loaded == 0) return 'Aucun morceau lisible$ignored';
    return '$loaded morceau${loaded > 1 ? 'x' : ''} chargé${loaded > 1 ? 's' : ''}$ignored';
  }
}
