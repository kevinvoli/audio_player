import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/utils/permission.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/material.dart';

import '../model/song.dart';
import 'audio_service.dart';
import 'persistence_service.dart';

class FileService {
  static Future<void> pickMultipleFiles(BuildContext context) async {
    final audioService = AudioService();
    if (!await requestStoragePermission(context)) return;

    String? selectedDirectory = await FilePicker.platform.getDirectoryPath();
    if (selectedDirectory == null) return;

    final directory = Directory(selectedDirectory);
    const _supported = {'.mp3', '.wav', '.m4a', '.flac', '.ogg', '.opus', '.aac'};
    final audioFiles = directory
        .listSync()
        .whereType<File>()
        .where((f) => _supported.any((ext) => f.path.toLowerCase().endsWith(ext)))
        .toList();

    if (audioFiles.isEmpty) return;

    audioService.musics.clear();

    for (final file in audioFiles) {
      final meta = readMetadata(file, getImage: true);

      List<LrcLine>? lyrics;
      final lrcPath = file.path.replaceAll(RegExp(r'\.[^.]+$'), '.lrc');
      final lrcFile = File(lrcPath);
      if (await lrcFile.exists()) {
        try {
          final content = await lrcFile.readAsString();
          final parsed = LrcParser.parse(content);
          if (parsed.isNotEmpty) lyrics = parsed;
        } catch (_) {}
      }

      final song = Song.fromMetadata(meta, path: file.path, lyrics: lyrics);
      audioService.addSongs(song);
    }

    await audioService.player.stop();

    final playlist = audioService.musics
        .map((song) => AudioSource.uri(Uri.file(song.path)))
        .toList();

    await audioService.player.setAudioSources(playlist);
    await PersistenceService.savePlaylist(audioService.musics.map((s) => s.path).toList());
    await PersistenceService.saveCurrentIndex(0);
    await PersistenceService.savePosition(Duration.zero);
    debugPrint("✅ ${playlist.length} fichiers audio chargés !");
  }
}
