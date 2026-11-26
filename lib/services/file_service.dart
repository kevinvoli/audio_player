import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/model/import_result.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/utils/permission.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/material.dart';

import '../model/song.dart';
import 'audio_service.dart';

class FileService {
  static Future<ImportResult?> pickMultipleFiles(BuildContext context) async {
    final audioService = AudioService();
    if (!await requestStoragePermission(context)) return null;

    String? selectedDirectory = await FilePicker.getDirectoryPath();
    if (selectedDirectory == null) return null;

    final directory = Directory(selectedDirectory);
    const _supported = {
      '.mp3',
      '.wav',
      '.m4a',
      '.flac',
      '.ogg',
      '.opus',
      '.aac',
    };
    final audioFiles = directory
        .listSync()
        .whereType<File>()
        .where(
          (f) => _supported.any((ext) => f.path.toLowerCase().endsWith(ext)),
        )
        .toList();

    final songs = <Song>[];
    var skipped = 0;
    for (final file in audioFiles) {
      try {
        songs.add(await _readSong(file));
      } on Object {
        skipped++;
      }
    }

    if (songs.isEmpty) return ImportResult(loaded: 0, skipped: skipped);

    await audioService.player.stop();
    try {
      await audioService.replaceQueue(songs);
    } on PlayerException {
      // La file est posée même si le premier morceau est illisible.
    }
    return ImportResult(loaded: songs.length, skipped: skipped);
  }

  static Future<Song> _readSong(File file) async {
    final meta = readMetadata(file, getImage: true);

    List<LrcLine>? lyrics;
    final lrcFile = File(file.path.replaceAll(RegExp(r'\.[^.]+$'), '.lrc'));
    if (await lrcFile.exists()) {
      try {
        final parsed = LrcParser.parse(await lrcFile.readAsString());
        if (parsed.isNotEmpty) lyrics = parsed;
      } catch (_) {}
    }

    return Song.fromMetadata(meta, path: file.path, lyrics: lyrics);
  }
}
