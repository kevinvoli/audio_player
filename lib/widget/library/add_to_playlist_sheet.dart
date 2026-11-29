import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/playlist_service.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:flutter/material.dart';

Future<void> showAddToPlaylistSheet(BuildContext context, Song song) async {
  final playlists = await PlaylistService.getAll();
  if (!context.mounted) return;

  if (playlists.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Créez d'abord une playlist dans l'onglet Playlists"),
      ),
    );
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Ajouter à une playlist',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
        const Divider(height: 1),
        ...playlists.map(
          (p) => ListTile(
            leading: const Icon(Icons.playlist_add),
            title: Text(p.name),
            subtitle: Text(
              pluralize(p.songPaths.length, 'morceau', 'morceaux'),
            ),
            onTap: () async {
              await PlaylistService.addSong(p.id!, song);
              if (!sheetContext.mounted) return;
              Navigator.pop(sheetContext);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('Ajouté à « ${p.name} »')));
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    ),
  );
}
