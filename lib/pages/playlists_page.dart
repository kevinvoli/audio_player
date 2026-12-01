import 'dart:async';

import 'package:audio_player/model/playlist.dart';
import 'package:audio_player/pages/playlist_detail_page.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/playlist_service.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:audio_player/widget/common/empty_state.dart';
import 'package:audio_player/widget/common/name_prompt_dialog.dart';
import 'package:audio_player/widget/common/playback_error.dart';
import 'package:audio_player/widget/common/theme_menu_button.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class PlaylistsPage extends StatefulWidget {
  const PlaylistsPage({super.key});

  @override
  State<PlaylistsPage> createState() => _PlaylistsPageState();
}

class _PlaylistsPageState extends State<PlaylistsPage> {
  List<PlaylistSummary> _playlists = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final list = await PlaylistService.getSummaries();
    if (mounted) {
      setState(() {
        _playlists = list;
        _loading = false;
      });
    }
  }

  Future<void> _createPlaylist() async {
    final name = await showNamePrompt(context, title: "Nouvelle playlist");
    if (name == null || name.trim().isEmpty) return;
    await PlaylistService.create(name.trim());
    await _load();
  }

  Future<void> _renamePlaylist(PlaylistSummary p) async {
    final name = await showNamePrompt(
      context,
      title: "Renommer",
      initial: p.name,
    );
    if (name == null || name.trim().isEmpty) return;
    await PlaylistService.rename(p.id, name.trim());
    await _load();
  }

  Future<void> _deletePlaylist(PlaylistSummary p) async {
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
            child: Text(
              "Supprimer",
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await PlaylistService.delete(p.id);
    await _load();
  }

  Future<void> _playPlaylist(PlaylistSummary p) async {
    final messenger = ScaffoldMessenger.of(context);
    if (p.songCount == 0) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Cette playlist est vide")),
      );
      return;
    }
    final bool played;
    try {
      final playlist = await PlaylistService.getById(p.id);
      if (playlist == null) return;
      played = await PlaylistService.play(playlist);
    } on PlayerException {
      if (mounted) showPlaybackError(context);
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          played ? "Lecture de « ${p.name} »" : "Aucun morceau disponible",
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(pluralize(_playlists.length, 'playlist')),
        actions: const [ThemeMenuButton()],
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
          ? const EmptyState(
              icon: Icons.playlist_add,
              title: "Aucune playlist",
              subtitle: "Appuyez sur + pour créer votre première playlist",
            )
          : ListView.separated(
              itemCount: _playlists.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) => _tile(_playlists[i]),
            ),
    );
  }

  Widget _tile(PlaylistSummary p) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: const Icon(Icons.queue_music),
      ),
      title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        pluralize(p.songCount, 'morceau', 'morceaux'),
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: PlayerService().isRestoring,
            builder: (context, restoring, _) => IconButton(
              icon: const Icon(Icons.play_circle_outline),
              tooltip: "Lire tout",
              onPressed: restoring ? null : () => _playPlaylist(p),
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'rename') unawaited(_renamePlaylist(p));
              if (v == 'delete') unawaited(_deletePlaylist(p));
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text("Renommer")),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  "Supprimer",
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
          ),
        ],
      ),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PlaylistDetailPage(playlistId: p.id),
          ),
        );
        await _load();
      },
    );
  }
}
