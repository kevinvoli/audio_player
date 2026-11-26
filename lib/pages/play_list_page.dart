import 'package:audio_player/database/playlist_dao.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/audio_service.dart';
import 'package:audio_player/services/favorites_service.dart';
import 'package:audio_player/services/file_service.dart';
import 'package:audio_player/widget/payer_controls.dart';
import 'package:audio_player/widget/pulsing_bars_widget.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

enum SortMode { byDefault, byTitle, byArtist }

class PlayListPage extends StatefulWidget {
  const PlayListPage({super.key});

  @override
  State<StatefulWidget> createState() => PlayListPageState();
}

class PlayListPageState extends State<PlayListPage> {
  final audioService = AudioService();
  bool _isLoading = false;
  String _searchQuery = '';
  SortMode _sortMode = SortMode.byDefault;
  bool _isSearching = false;
  bool _favoritesOnly = false;
  Set<String> _favorites = {};
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final favs = await FavoritesService.getAll();
    if (mounted) setState(() => _favorites = favs);
  }

  Future<void> _toggleFavorite(String path) async {
    await FavoritesService.toggle(path);
    await _loadFavorites();
  }

  Future<void> _addToPlaylist(Song song) async {
    final playlists = await PlaylistDao.getAllPlaylists();
    if (!mounted) return;

    if (playlists.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Créez d'abord une playlist dans l'onglet Playlists"),
        ),
      );
      return;
    }

    await showModalBottomSheet(
      context: context,
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              "Ajouter à une playlist",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          const Divider(height: 1),
          ...playlists.map(
            (p) => ListTile(
              leading: const Icon(Icons.playlist_add),
              title: Text(p.name),
              subtitle: Text(
                "${p.songPaths.length} morceau${p.songPaths.length != 1 ? 'x' : ''}",
              ),
              onTap: () async {
                await PlaylistDao.addSong(p.id!, song.path);
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Ajouté à « ${p.name} »")),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _loadSongs() async {
    setState(() => _isLoading = true);
    try {
      final result = await FileService.pickMultipleFiles(context);
      if (!mounted || result == null) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Song> get _filteredMusics {
    var list = List<Song>.from(audioService.musics);

    if (_favoritesOnly) {
      list = list.where((s) => _favorites.contains(s.path)).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list
          .where(
            (s) =>
                (s.title ?? '').toLowerCase().contains(q) ||
                (s.artist ?? '').toLowerCase().contains(q),
          )
          .toList();
    }

    switch (_sortMode) {
      case SortMode.byTitle:
        list.sort((a, b) => (a.title ?? '').compareTo(b.title ?? ''));
      case SortMode.byArtist:
        list.sort((a, b) => (a.artist ?? '').compareTo(b.artist ?? ''));
      case SortMode.byDefault:
        break;
    }

    return list;
  }

  Future<void> _removeSong(Song song) async {
    final realIndex = audioService.musics.indexOf(song);
    if (realIndex == -1) return;

    final removal = audioService.removeAt(realIndex);
    setState(() {});
    await removal;
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text("« ${song.title ?? 'Sans titre'} » supprimé"),
          action: SnackBarAction(
            label: "Annuler",
            onPressed: () => _undoRemove(realIndex, song),
          ),
        ),
      );
  }

  Future<void> _undoRemove(int index, Song song) async {
    final restored = await audioService.insertAt(index, song);
    if (!mounted) return;
    setState(() {});
    if (!restored) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible de rétablir le morceau")),
      );
    }
  }

  Widget _artPlaceholder(BuildContext context) => Container(
    width: 48,
    height: 48,
    color: Theme.of(context).colorScheme.primaryContainer,
    child: const Icon(Icons.music_note, size: 24),
  );

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 20),
          const Text(
            "Aucun dossier chargé",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            "Appuyez sur le bouton ci-dessous\npour sélectionner un dossier audio",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        audioService.isRestoring,
        audioService.queueRevision,
      ]),
      builder: (context, _) => _buildScaffold(audioService.isRestoring.value),
    );
  }

  Widget _buildScaffold(bool restoring) {
    final musics = audioService.musics;
    final filtered = _filteredMusics;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Rechercher...',
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              )
            : Text(
                musics.isEmpty
                    ? "Ma Playlist"
                    : "${musics.length} morceau${musics.length > 1 ? 's' : ''}",
              ),
        actions: [
          if (musics.isNotEmpty) ...[
            IconButton(
              icon: Icon(
                _favoritesOnly ? Icons.favorite : Icons.favorite_border,
                color: _favoritesOnly ? Colors.red : null,
              ),
              tooltip: _favoritesOnly
                  ? "Tous les morceaux"
                  : "Favoris uniquement",
              onPressed: () => setState(() => _favoritesOnly = !_favoritesOnly),
            ),
            IconButton(
              icon: Icon(_isSearching ? Icons.close : Icons.search),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchQuery = '';
                    _searchController.clear();
                  }
                });
              },
            ),
            PopupMenuButton<SortMode>(
              icon: const Icon(Icons.sort),
              tooltip: "Trier",
              onSelected: (mode) => setState(() => _sortMode = mode),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: SortMode.byDefault,
                  child: Row(
                    children: [
                      if (_sortMode == SortMode.byDefault)
                        const Icon(Icons.check, size: 18),
                      const SizedBox(width: 8),
                      const Text("Ordre de chargement"),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: SortMode.byTitle,
                  child: Row(
                    children: [
                      if (_sortMode == SortMode.byTitle)
                        const Icon(Icons.check, size: 18),
                      const SizedBox(width: 8),
                      const Text("Par titre"),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: SortMode.byArtist,
                  child: Row(
                    children: [
                      if (_sortMode == SortMode.byArtist)
                        const Icon(Icons.check, size: 18),
                      const SizedBox(width: 8),
                      const Text("Par artiste"),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),

      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_import',
        onPressed: _isLoading || restoring ? null : _loadSongs,
        tooltip: "Charger un dossier",
        child: _isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.folder_open),
      ),

      body: _isLoading || restoring
          ? const Center(child: CircularProgressIndicator())
          : musics.isEmpty
          ? _buildEmptyState()
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                children: [
                  PlayerControls(),
                  if (filtered.isEmpty)
                    const Expanded(child: Center(child: Text("Aucun résultat")))
                  else
                    Expanded(
                      child: ListView.separated(
                        itemCount: filtered.length,
                        itemBuilder: (_, index) => _tile(index, filtered),
                        separatorBuilder: (_, __) => const Divider(height: 1),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _tile(int filteredIndex, List<Song> filtered) {
    final song = filtered[filteredIndex];
    final realIndex = audioService.musics.indexOf(song);
    final player = audioService.player;

    return Dismissible(
      key: ValueKey(song.path),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red.shade400,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => _removeSong(song),
      child: StreamBuilder<PlayerState>(
        stream: player.playerStateStream,
        builder: (context, _) {
          return StreamBuilder<int?>(
            stream: player.currentIndexStream,
            builder: (context, indexSnapshot) {
              final currentIndex =
                  indexSnapshot.data ?? audioService.currentIndex;
              final isCurrent = currentIndex == realIndex;
              final playing = player.playing;

              return ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: (song.picture != null)
                      ? Image.memory(
                          song.picture!.bytes,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              _artPlaceholder(context),
                        )
                      : _artPlaceholder(context),
                ),
                title: Text(
                  song.title ?? "Sans titre",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                    color: isCurrent
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                ),
                subtitle: Text(
                  song.artist ?? "",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      icon: Icon(
                        _favorites.contains(song.path)
                            ? Icons.favorite
                            : Icons.favorite_border,
                        size: 20,
                        color: _favorites.contains(song.path)
                            ? Colors.red
                            : Colors.grey,
                      ),
                      onPressed: () => _toggleFavorite(song.path),
                    ),
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: isCurrent && playing
                          ? Center(
                              child: PulsingBarsWidget(
                                color: Theme.of(context).colorScheme.primary,
                                size: 28,
                              ),
                            )
                          : Icon(
                              isCurrent
                                  ? Icons.play_circle
                                  : Icons.play_arrow_rounded,
                              size: 36,
                              color: isCurrent
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                            ),
                    ),
                  ],
                ),
                onTap: () => audioService.seekToIndex(realIndex),
                onLongPress: () => _addToPlaylist(song),
              );
            },
          );
        },
      ),
    );
  }
}
