import 'package:audio_player/database/playlist_dao.dart';
import 'package:audio_player/model/playlist.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/song_loader.dart';

class PlaylistService {
  static Future<List<Playlist>> getAll() => PlaylistDao.getAllPlaylists();

  static Future<List<PlaylistSummary>> getSummaries() =>
      PlaylistDao.getSummaries();

  static Future<Playlist?> getById(int id) => PlaylistDao.getPlaylist(id);

  static Future<void> create(String name) async {
    await PlaylistDao.createPlaylist(name);
  }

  static Future<void> rename(int id, String name) =>
      PlaylistDao.renamePlaylist(id, name);

  static Future<void> delete(int id) => PlaylistDao.deletePlaylist(id);

  static Future<void> addSong(int playlistId, Song song) =>
      PlaylistDao.addSong(playlistId, song.path);

  static Future<void> removeSong(int playlistId, String path) =>
      PlaylistDao.removeSong(playlistId, path);

  static Future<void> reorderSongs(int playlistId, List<String> orderedPaths) =>
      PlaylistDao.reorderSongs(playlistId, orderedPaths);

  /// Lit la playlist depuis son premier morceau lisible (les fichiers absents
  /// ou illisibles sont ignorés). Renvoie false si aucun morceau n'a pu être
  /// chargé. Relance la `PlayerException` de `loadQueue`.
  static Future<bool> play(Playlist p) async {
    final songs = await SongLoader.fromPaths(p.songPaths);
    if (songs.isEmpty) return false;
    await PlayerService().loadQueue(songs, autoplay: true);
    return true;
  }
}
