import 'package:audio_player/model/song.dart';

enum SortMode { byDefault, byTitle, byArtist }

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
              (s.title ?? '').toLowerCase().contains(q) ||
              (s.artist ?? '').toLowerCase().contains(q),
        )
        .toList();
  }
  return switch (sortMode) {
    SortMode.byTitle => _stableSorted(
      list,
      (a, b) => (a.title ?? '').compareTo(b.title ?? ''),
    ),
    SortMode.byArtist => _stableSorted(
      list,
      (a, b) => (a.artist ?? '').compareTo(b.artist ?? ''),
    ),
    SortMode.byDefault => list,
  };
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
/// sur l'affichage.
PlayAction resolvePlayAction({
  required List<Song> queue,
  required Song tapped,
  required SortMode sortMode,
}) {
  final ordered = filterAndSortSongs(queue, sortMode: sortMode);
  if (sameSongOrder(ordered, queue)) return SeekTo(queue.indexOf(tapped));
  return LoadOrdered(ordered, ordered.indexOf(tapped));
}
