import 'dart:io';
import 'package:audio_player/database/playlist_dao.dart';
import 'package:audio_player/model/playlist.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class PlaylistDetailPage extends StatefulWidget {
  final int playlistId;
  const PlaylistDetailPage({super.key, required this.playlistId});

  @override
  State<PlaylistDetailPage> createState() => _PlaylistDetailPageState();
}

class _PlaylistDetailPageState extends State<PlaylistDetailPage> {
  Playlist? _playlist;
  List<Song> _songs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await PlaylistDao.getPlaylist(widget.playlistId);
    if (!mounted) return;
    if (p == null) {
      Navigator.pop(context);
      return;
    }

    final songs = <Song>[];
    for (final path in p.songPaths) {
      final file = File(path);
      if (!await file.exists()) continue;
      final meta = readMetadata(file, getImage: true);
      songs.add(Song.fromMetadata(meta, path: path));
    }
    if (mounted) {
      setState(() {
        _playlist = p;
        _songs = songs;
        _loading = false;
      });
    }
  }

  Future<void> _removeSong(String path) async {
    setState(() => _songs.removeWhere((s) => s.path == path));
    await PlaylistDao.removeSong(widget.playlistId, path);
  }

  Future<void> _playFrom(int index) async {
    final audioService = AudioService();
    if (_songs.isEmpty || audioService.isRestoring.value) return;
    try {
      await audioService.replaceQueue(_songs, initialIndex: index);
    } on PlayerException {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Lecture impossible")));
      }
      return;
    }
    await audioService.player.play();
  }

  Widget _artPlaceholder() => Container(
    width: 48,
    height: 48,
    color: Theme.of(context).colorScheme.primaryContainer,
    child: const Icon(Icons.music_note, size: 24),
  );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AudioService().isRestoring,
      builder: (context, restoring, _) => _buildScaffold(restoring),
    );
  }

  Widget _buildScaffold(bool restoring) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(_playlist?.name ?? "Playlist"),
        actions: [
          if (_songs.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.play_arrow),
              tooltip: "Lire tout",
              onPressed: restoring ? null : () => _playFrom(0),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _songs.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.music_off, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  const Text(
                    "Playlist vide",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Ajoutez des morceaux depuis\nMa Musique (appui long)",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          : ListView.separated(
              itemCount: _songs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final song = _songs[i];
                return Dismissible(
                  key: ValueKey(song.path),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: Colors.red.shade400,
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) => _removeSong(song.path),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: song.picture != null
                          ? Image.memory(
                              song.picture!.bytes,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _artPlaceholder(),
                            )
                          : _artPlaceholder(),
                    ),
                    title: Text(
                      song.title ?? "Sans titre",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      song.artist ?? "",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: restoring ? null : () => _playFrom(i),
                  ),
                );
              },
            ),
    );
  }
}
