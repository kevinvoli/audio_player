import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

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
  /// illisibles sont ignorés. La lecture a lieu dans un isolate.
  static Future<List<Song>> fromPaths(List<String> paths) async {
    if (paths.isEmpty) return <Song>[];
    final results = await Isolate.run(
      () => [
        for (final path in paths)
          File(path).existsSync() ? _readOrNull(path) : null,
      ],
    );
    return [for (final song in results) ?song];
  }

  static Future<({List<Song> songs, int skipped})> fromDirectory(
    String dirPath,
  ) async {
    final List<String> paths;
    try {
      paths = await Directory(dirPath)
          .list()
          .where(
            (e) =>
                e is File &&
                supportedExtensions.contains(p.extension(e.path).toLowerCase()),
          )
          .map((e) => e.path)
          .toList();
    } on FileSystemException {
      return (songs: <Song>[], skipped: 0);
    }
    if (paths.isEmpty) return (songs: <Song>[], skipped: 0);

    final results = await Isolate.run(
      () => [for (final path in paths) _readOrNull(path)],
    );
    final songs = [for (final song in results) ?song];
    return (songs: songs, skipped: results.length - songs.length);
  }

  // Exécuté dans l'isolate de scan : pochettes non chargées (`getImage: false`),
  // elles sont lues à la demande par le cache de pochettes.
  static Song? _readOrNull(String path) {
    try {
      final meta = readMetadata(File(path), getImage: false);
      final lyrics = _readSidecarLyrics(path) ?? parseLrc(meta.lyrics);
      return Song.fromMetadata(meta, path: path, lyrics: lyrics);
    } on Object {
      return null;
    }
  }

  // Android 11+ : le `.lrc` voisin n'est pas lisible sans accès à tout le
  // stockage ; l'échec est silencieux et les paroles intégrées prennent le relais.
  static List<LrcLine>? _readSidecarLyrics(String path) {
    try {
      final lrcFile = File(p.setExtension(path, '.lrc'));
      if (!lrcFile.existsSync()) return null;
      return parseLrc(lrcFile.readAsStringSync());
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
