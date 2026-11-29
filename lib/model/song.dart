import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:path/path.dart' as p;

class Song {
  final String? title;
  final String? artist;
  final String? album;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final int? durationMs;
  final Picture? picture;
  final String path;
  final List<LrcLine>? lyrics;

  Song({
    required this.path,
    this.title,
    this.artist,
    this.album,
    this.genre,
    this.year,
    this.trackNumber,
    this.durationMs,
    this.picture,
    this.lyrics,
  });

  factory Song.fromMetadata(
    AudioMetadata meta, {
    required String path,
    List<LrcLine>? lyrics,
  }) {
    return Song(
      path: path,
      title: meta.title,
      artist: meta.artist,
      album: meta.album,
      genre: meta.genres.isNotEmpty ? meta.genres.first : null,
      year: meta.year?.year,
      trackNumber: meta.trackNumber,
      durationMs: meta.duration?.inMilliseconds,
      picture: meta.pictures.isNotEmpty ? meta.pictures.first : null,
      lyrics: lyrics,
    );
  }

  /// Titre à afficher : le titre des métadonnées, ou à défaut le nom du fichier
  /// sans sa dernière extension (titre absent ou blanc).
  String get displayTitle {
    final value = title;
    if (value == null || value.trim().isEmpty) {
      return p.basenameWithoutExtension(path);
    }
    return value;
  }

  @override
  String toString() {
    return 'Song(title: $title, artist: $artist, album: $album, durationMs: $durationMs)';
  }
}
