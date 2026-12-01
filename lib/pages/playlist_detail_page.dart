import 'dart:async';

import 'package:audio_player/model/playlist.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/playlist_service.dart';
import 'package:audio_player/services/song_loader.dart';
import 'package:audio_player/widget/common/empty_state.dart';
import 'package:audio_player/widget/common/menu_icon_button.dart';
import 'package:audio_player/widget/common/playback_error.dart';
import 'package:audio_player/widget/common/queue_actions.dart';
import 'package:audio_player/widget/common/song_tile.dart';
import 'package:audio_player/widget/common/swipe_to_delete.dart';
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
    unawaited(_load());
  }

  Future<void> _load() async {
    final p = await PlaylistService.getById(widget.playlistId);
    if (!mounted) return;
    if (p == null) {
      Navigator.pop(context);
      return;
    }
    final songs = await SongLoader.fromPaths(p.songPaths);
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
    await PlaylistService.removeSong(widget.playlistId, path);
  }

  Future<void> _playFrom(int index) async {
    try {
      await PlayerService().loadQueue(
        _songs,
        initialIndex: index,
        autoplay: true,
      );
    } on PlayerException {
      if (mounted) showPlaybackError(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: PlayerService().isRestoring,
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
          ? const EmptyState(
              icon: Icons.music_off,
              title: "Playlist vide",
              subtitle:
                  "Ajoutez des morceaux depuis la\nBibliothèque (appui long)",
            )
          : ListView.separated(
              itemCount: _songs.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final song = _songs[i];
                return SwipeToDelete(
                  itemKey: song.path,
                  onDismissed: () => _removeSong(song.path),
                  child: SongTile(
                    song: song,
                    onTap: restoring ? null : () => _playFrom(i),
                    trailing: MenuIconButton<QueueAction>(
                      tooltip: "Options de « ${song.displayTitle} »",
                      enabled: !restoring,
                      onSelected: (action) => unawaited(
                        applyQueueAction(
                          context,
                          PlayerService(),
                          action,
                          song,
                        ),
                      ),
                      itemBuilder: (_) => queueActionMenuItems(),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
