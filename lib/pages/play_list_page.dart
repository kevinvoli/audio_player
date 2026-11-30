import 'package:audio_player/model/import_result.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/favorites_service.dart';
import 'package:audio_player/services/file_service.dart';
import 'package:audio_player/services/song_loader.dart';
import 'package:audio_player/utils/permission.dart';
import 'package:audio_player/utils/song_list_view.dart';
import 'package:audio_player/widget/common/empty_state.dart';
import 'package:audio_player/widget/common/playback_error.dart';
import 'package:audio_player/widget/common/storage_permission_dialog.dart';
import 'package:audio_player/widget/library/add_to_playlist_sheet.dart';
import 'package:audio_player/widget/library/library_app_bar.dart';
import 'package:audio_player/widget/library/library_song_list.dart';
import 'package:audio_player/widget/player_controls.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class PlayListPage extends StatefulWidget {
  const PlayListPage({super.key});

  @override
  State<StatefulWidget> createState() => PlayListPageState();
}

class PlayListPageState extends State<PlayListPage> {
  final audioService = PlayerService();
  final _searchController = TextEditingController();
  final _queueIndex = QueueIndexCache();
  bool _isLoading = false;
  bool _isSearching = false;
  bool _favoritesOnly = false;
  String _searchQuery = '';
  SortMode _sortMode = SortMode.byDefault;
  Set<String> _favorites = {};

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    final favs = await FavoritesService.getAll();
    if (mounted) setState(() => _favorites = favs);
  }

  Future<void> _toggleFavorite(String path) async {
    await FavoritesService.toggle(path);
    await _loadFavorites();
  }

  void _toast(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  void _toggleSearch() => setState(() {
    _isSearching = !_isSearching;
    if (!_isSearching) {
      _searchQuery = '';
      _searchController.clear();
    }
  });

  Future<void> _importFolder() async {
    setState(() => _isLoading = true);
    try {
      final StoragePermissionOutcome outcome;
      try {
        outcome = await requestAudioPermission();
      } on Object catch (e) {
        debugPrint('Vérification de la permission impossible : $e');
        if (mounted) {
          _toast("Impossible de vérifier l'autorisation d'accès aux fichiers");
        }
        return;
      }
      if (outcome != StoragePermissionOutcome.granted) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        await showStoragePermissionDialog(context, outcome);
        return;
      }
      final dir = await FileService.pickDirectory();
      if (dir == null) return;
      final (:songs, :skipped) = await SongLoader.fromDirectory(dir);
      if (songs.isNotEmpty) {
        try {
          await audioService.loadQueue(songs);
        } on PlayerException {
          // La file est posée même si le premier morceau est illisible.
        }
      }
      if (mounted) {
        _toast(ImportResult(loaded: songs.length, skipped: skipped).message);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _removeSong(Song song) async {
    final queue = audioService.queue.value;
    final index = indexInQueue(queue, _queueIndex.of(queue), song);
    if (index == -1) return;
    await audioService.removeAt(index);
    if (!mounted) return;
    _toast(
      "« ${song.displayTitle} » supprimé",
      action: SnackBarAction(
        label: "Annuler",
        onPressed: () => _undoRemove(index, song),
      ),
    );
  }

  Future<void> _undoRemove(int index, Song song) async {
    final restored = await audioService.insertAt(index, song);
    if (mounted && !restored) _toast("Impossible de rétablir le morceau");
  }

  Future<void> _play(List<Song> queue, Song song) async {
    try {
      switch (resolvePlayAction(
        queue: queue,
        tapped: song,
        sortMode: _sortMode,
        queueIndex: _queueIndex.of(queue),
      )) {
        case SeekTo(:final queueIndex):
          await audioService.seekToIndex(queueIndex);
        case LoadOrdered(:final songs, :final initialIndex):
          await audioService.loadQueue(
            songs,
            initialIndex: initialIndex,
            autoplay: true,
          );
      }
    } on PlayerException {
      if (mounted) showPlaybackError(context);
    }
  }

  Widget _buildBody(List<Song> songs) {
    final shown = filterAndSortSongs(
      songs,
      query: _searchQuery,
      favoritesOnly: _favoritesOnly,
      favorites: _favorites,
      sortMode: _sortMode,
    );
    return Column(
      children: [
        const PlayerControls(),
        Expanded(
          child: shown.isEmpty
              ? const Center(child: Text("Aucun résultat"))
              : LibrarySongList(
                  shown: shown,
                  favorites: _favorites,
                  onToggleFavorite: _toggleFavorite,
                  onTap: (i) => _play(songs, shown[i]),
                  onLongPress: (song) => showAddToPlaylistSheet(context, song),
                  onRemove: _removeSong,
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: audioService.queueState,
      builder: (context, _) {
        final songs = audioService.queue.value;
        final busy = _isLoading || audioService.isRestoring.value;
        return Scaffold(
          appBar: LibraryAppBar(
            count: songs.length,
            isSearching: _isSearching,
            searchController: _searchController,
            onQueryChanged: (v) => setState(() => _searchQuery = v),
            onToggleSearch: _toggleSearch,
            favoritesOnly: _favoritesOnly,
            onToggleFavorites: () =>
                setState(() => _favoritesOnly = !_favoritesOnly),
            sortMode: _sortMode,
            onSortSelected: (mode) => setState(() => _sortMode = mode),
          ),
          floatingActionButton: FloatingActionButton(
            heroTag: 'fab_import',
            onPressed: busy ? null : _importFolder,
            tooltip: "Charger un dossier",
            child: const Icon(Icons.folder_open),
          ),
          body: busy
              ? const Center(child: CircularProgressIndicator())
              : songs.isEmpty
              ? const EmptyState(
                  icon: Icons.folder_open,
                  title: "Aucun dossier chargé",
                  subtitle:
                      "Appuyez sur le bouton ci-dessous\npour sélectionner un dossier audio",
                )
              : _buildBody(songs),
        );
      },
    );
  }
}
