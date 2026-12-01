import 'package:audio_player/model/song.dart';

enum SortMode { byDefault, byTitle, byArtist, byAlbum }

List<Song> filterAndSortSongs(
  List<Song> songs, {
  String query = '',
  bool favoritesOnly = false,
  Set<String> favorites = const {},
  SortMode sortMode = SortMode.byDefault,
}) {
  var list = List<Song>.of(songs);
  if (favoritesOnly) {
    list = list.where((s) => favorites.contains(s.path)).toList();
  }
  if (query.isNotEmpty) {
    final q = query.toLowerCase();
    list = list
        .where(
          (s) =>
              s.displayTitle.toLowerCase().contains(q) ||
              (s.artist ?? '').toLowerCase().contains(q),
        )
        .toList();
  }
  return switch (sortMode) {
    SortMode.byTitle => _stableSorted(
      list,
      (a, b) => a.displayTitle.compareTo(b.displayTitle),
    ),
    SortMode.byArtist => _stableSorted(
      list,
      (a, b) => (a.artist ?? '').compareTo(b.artist ?? ''),
    ),
    SortMode.byAlbum => _stableSorted(list, _compareByAlbum),
    SortMode.byDefault => list,
  };
}

/// Albums par ordre alphabétique (casse ignorée), morceaux sans album en
/// dernier. Dans un album : numéro de piste (piste inconnue en dernier), puis
/// titre. Les morceaux sans album n'ont pas d'ordre de pistes commun : ils ne
/// sont triés que par titre.
int _compareByAlbum(Song a, Song b) {
  final albumA = a.album?.trim() ?? '';
  final albumB = b.album?.trim() ?? '';
  if (albumA.isEmpty != albumB.isEmpty) return albumA.isEmpty ? 1 : -1;
  if (albumA.isNotEmpty) {
    final byAlbum = albumA.toLowerCase().compareTo(albumB.toLowerCase());
    if (byAlbum != 0) return byAlbum;
    final trackA = a.trackNumber;
    final trackB = b.trackNumber;
    if ((trackA == null) != (trackB == null)) return trackA == null ? 1 : -1;
    if (trackA != null && trackA != trackB) return trackA.compareTo(trackB!);
  }
  return a.displayTitle.toLowerCase().compareTo(b.displayTitle.toLowerCase());
}

// `List.sort` n'est pas stable : les ex-aequo sont départagés par l'index d'origine.
List<Song> _stableSorted(
  List<Song> songs,
  int Function(Song a, Song b) compare,
) {
  final indexed = [for (var i = 0; i < songs.length; i++) (i, songs[i])];
  indexed.sort((a, b) {
    final result = compare(a.$2, b.$2);
    return result != 0 ? result : a.$1.compareTo(b.$1);
  });
  return [for (final entry in indexed) entry.$2];
}

/// Vrai si [displayed] contient exactement les mêmes morceaux que [queue], dans
/// le même ordre : un appui peut alors piloter directement la file.
bool sameSongOrder(List<Song> displayed, List<Song> queue) {
  if (displayed.length != queue.length) return false;
  for (var i = 0; i < queue.length; i++) {
    if (!identical(displayed[i], queue[i])) return false;
  }
  return true;
}

/// Chemin vers le premier index de [queue] : une file peut porter deux fois le
/// même chemin (session restaurée), seule la première occurrence est indexée.
Map<String, int> queueIndexByPath(List<Song> queue) {
  final table = <String, int>{};
  for (var i = 0; i < queue.length; i++) {
    table.putIfAbsent(queue[i].path, () => i);
  }
  return table;
}

/// Index de l'instance [song] dans [queue], -1 si absente. Lecture directe dans
/// [table] ; le parcours linéaire ne sert que si le chemin est dupliqué et que
/// [song] n'en est pas la première occurrence.
int indexInQueue(List<Song> queue, Map<String, int> table, Song song) {
  final index = table[song.path];
  if (index == null) return -1;
  return identical(queue[index], song) ? index : queue.indexOf(song);
}

/// Index de [song] dans [songs] : son instance d'abord, sinon la première
/// occurrence du même chemin, -1 si absent. Une file peut porter deux fois le
/// même chemin (session restaurée), et un morceau rechargé depuis le disque est
/// une autre instance que celui de la file.
int indexOfSongOrPath(List<Song> songs, Song song) {
  final byInstance = songs.indexWhere((s) => identical(s, song));
  if (byInstance >= 0) return byInstance;
  return songs.indexWhere((s) => s.path == song.path);
}

/// Mémoïse [queueIndexByPath] par identité : la file du service est une liste
/// non modifiable neuve à chaque changement.
class QueueIndexCache {
  List<Song>? _queue;
  Map<String, int> _table = const {};

  Map<String, int> of(List<Song> queue) {
    if (!identical(queue, _queue)) {
      _table = queueIndexByPath(queue);
      _queue = queue;
    }
    return _table;
  }
}

sealed class PlayAction {
  const PlayAction();
}

/// Aller au morceau [queueIndex] de la file courante.
class SeekTo extends PlayAction {
  final int queueIndex;
  const SeekTo(this.queueIndex);
}

/// Remplacer la file par [songs] (jamais réduite par un filtre).
class LoadOrdered extends PlayAction {
  final List<Song> songs;
  final int initialIndex;
  const LoadOrdered(this.songs, this.initialIndex);
}

/// Décide l'action d'un appui sur [tapped] : la file complète est conservée,
/// seul le tri est répercuté. Les filtres (favoris, recherche) n'agissent que
/// sur l'affichage. [queueIndex] (voir [QueueIndexCache]) évite de recalculer
/// la table de [queue].
PlayAction resolvePlayAction({
  required List<Song> queue,
  required Song tapped,
  required SortMode sortMode,
  Map<String, int>? queueIndex,
}) {
  final ordered = filterAndSortSongs(queue, sortMode: sortMode);
  if (sameSongOrder(ordered, queue)) {
    return SeekTo(
      indexInQueue(queue, queueIndex ?? queueIndexByPath(queue), tapped),
    );
  }
  return LoadOrdered(ordered, ordered.indexOf(tapped));
}
