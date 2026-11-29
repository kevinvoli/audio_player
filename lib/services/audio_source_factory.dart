import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

/// Renvoie l'URI de la pochette d'un morceau, ou `null` s'il n'en a pas.
typedef ArtworkResolver = Future<Uri?> Function(Song song);

/// Résolveur sans pochette, pour les tests et les contextes sans cache disque.
Future<Uri?> noArtwork(Song song) async => null;

/// Seul point de création des sources audio : le [MediaItem] en `tag`
/// alimente la notification et l'écran de verrouillage
/// (just_audio_background).
Future<AudioSource> toAudioSource(
  Song song, {
  ArtworkResolver resolveArtwork = artworkFileUri,
}) async => AudioSource.uri(
  Uri.file(song.path),
  tag: MediaItem(
    id: song.path,
    title: song.displayTitle,
    artist: song.artist,
    album: song.album,
    artUri: await resolveArtwork(song),
  ),
);
