import 'dart:convert';
import 'dart:io';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:flutter/foundation.dart';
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
    final lyrics = await _readSidecarLyrics(path) ?? parseLrc(meta.lyrics);
    return Song.fromMetadata(meta, path: path, lyrics: lyrics);
  }

  // Android 11+ : le `.lrc` voisin n'est pas lisible sans accès à tout le
  // stockage ; l'échec est silencieux et les paroles intégrées prennent le relais.
  static Future<List<LrcLine>?> _readSidecarLyrics(String path) async {
    try {
      final lrcFile = File(p.setExtension(path, '.lrc'));
      if (!await lrcFile.exists()) return null;
      return parseLrc(await lrcFile.readAsString());
    } on Object {
      return null;
    }
  }

  /// Paroles synchronisées d'un texte LRC ; `null` s'il est vide ou sans
  /// horodatage (paroles non synchronisées ignorées).
  @visibleForTesting
  static List<LrcLine>? parseLrc(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    final normalized = const LineSplitter().convert(text).join('\n');
    final parsed = LrcParser.parse(normalized);
    return parsed.isEmpty ? null : parsed;
  }
}
