import 'dart:io';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:path/path.dart' as p;

class SongLoader {
  static const supportedExtensions = {
    '.mp3',
    '.wav',
    '.m4a',
    '.flac',
    '.ogg',
    '.opus',
    '.aac',
  };

  /// Charge les morceaux dans l'ordre des chemins ; les fichiers absents ou
  /// illisibles sont ignorés.
  static Future<List<Song>> fromPaths(List<String> paths) async {
    final songs = <Song>[];
    for (final path in paths) {
      try {
        if (!await File(path).exists()) continue;
        songs.add(await _read(path));
      } on Object {
        continue;
      }
    }
    return songs;
  }

  static Future<({List<Song> songs, int skipped})> fromDirectory(
    String dirPath,
  ) async {
    final List<File> files;
    try {
      files = Directory(dirPath)
          .listSync()
          .whereType<File>()
          .where(
            (f) =>
                supportedExtensions.contains(p.extension(f.path).toLowerCase()),
          )
          .toList();
    } on FileSystemException {
      return (songs: <Song>[], skipped: 0);
    }

    final songs = <Song>[];
    var skipped = 0;
    for (final file in files) {
      try {
        songs.add(await _read(file.path));
      } on Object {
        skipped++;
      }
    }
    return (songs: songs, skipped: skipped);
  }

  static Future<Song> _read(String path) async {
    final meta = readMetadata(File(path), getImage: true);

    List<LrcLine>? lyrics;
    final lrcFile = File(p.setExtension(path, '.lrc'));
    if (await lrcFile.exists()) {
      try {
        final parsed = LrcParser.parse(await lrcFile.readAsString());
        if (parsed.isNotEmpty) lyrics = parsed;
      } on Object {
        lyrics = null;
      }
    }

    return Song.fromMetadata(meta, path: path, lyrics: lyrics);
  }
}
