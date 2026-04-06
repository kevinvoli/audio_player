import 'package:audio_metadata_reader/audio_metadata_reader.dart';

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
  });

  factory Song.fromMetadata(AudioMetadata meta, {required String path}) {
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
    );
  }

  @override
  String toString() {
    return 'Song(title: $title, artist: $artist, album: $album, durationMs: $durationMs)';
  }
}
