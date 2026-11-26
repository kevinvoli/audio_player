import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/database/playlist_dao.dart';
import 'package:audio_player/model/playlist.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/pages/playlist_detail_page.dart';
import 'package:audio_player/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class PlaylistsPage extends StatefulWidget {
  const PlaylistsPage({super.key});

  @override
  State<PlaylistsPage> createState() => _PlaylistsPageState();
}

class _PlaylistsPageState extends State<PlaylistsPage> {
  List<Playlist> _playlists = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await PlaylistDao.getAllPlaylists();
    if (mounted) {
      setState(() {
        _playlists = list;
        _loading = false;
      });
    }
  }

  Future<void> _createPlaylist() async {
    final name = await _promptName(context, "Nouvelle playlist", "");
    if (name == null || name.trim().isEmpty) return;
    await PlaylistDao.createPlaylist(name.trim());
    await _load();
  }

  Future<void> _renamePlaylist(Playlist p) async {
    final name = await _promptName(context, "Renommer", p.name);
    if (name == null || name.trim().isEmpty) return;
    await PlaylistDao.renamePlaylist(p.id!, name.trim());
    await _load();
  }

  Future<void> _deletePlaylist(Playlist p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Supprimer"),
        content: Text("Supprimer « ${p.name} » ?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Annuler"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Supprimer", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await PlaylistDao.deletePlaylist(p.id!);
    await _load();
  }

  Future<void> _playPlaylist(Playlist p) async {
    if (AudioService().isRestoring.value) return;
    if (p.songPaths.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Cette playlist est vide")));
      return;
    }

    final audioService = AudioService();
    final songs = <Song>[];
    for (final path in p.songPaths) {
      final file = File(path);
      if (!await file.exists()) continue;
      final meta = readMetadata(file, getImage: true);
      songs.add(Song.fromMetadata(meta, path: path));
    }
    if (songs.isEmpty) return;

    try {
      await audioService.replaceQueue(songs);
    } on PlayerException {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Lecture impossible")));
      }
      return;
    }
    await audioService.player.play();

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Lecture de « ${p.name} »")));
    }
  }

  static Future<String?> _promptName(
    BuildContext context,
    String title,
    String initial,
  ) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: "Nom de la playlist"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Annuler"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(
          "${_playlists.length} playlist${_playlists.length != 1 ? 's' : ''}",
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_new_playlist',
        onPressed: _createPlaylist,
        tooltip: "Nouvelle playlist",
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _playlists.isEmpty
          ? _buildEmpty()
          : ListView.separated(
              itemCount: _playlists.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) => _tile(_playlists[i]),
            ),
    );
  }

  Widget _tile(Playlist p) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: const Icon(Icons.queue_music),
      ),
      title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        "${p.songPaths.length} morceau${p.songPaths.length != 1 ? 'x' : ''}",
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: AudioService().isRestoring,
            builder: (context, restoring, _) => IconButton(
              icon: const Icon(Icons.play_circle_outline),
              tooltip: "Lire tout",
              onPressed: restoring ? null : () => _playPlaylist(p),
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'rename') _renamePlaylist(p);
              if (v == 'delete') _deletePlaylist(p);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text("Renommer")),
              const PopupMenuItem(
                value: 'delete',
                child: Text("Supprimer", style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ],
      ),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PlaylistDetailPage(playlistId: p.id!),
          ),
        );
        await _load();
      },
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.playlist_add, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 20),
          const Text(
            "Aucune playlist",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            "Appuyez sur + pour créer votre première playlist",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
