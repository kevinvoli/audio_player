import 'dart:async';
import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/persistence_service.dart';
import 'package:audio_player/utils/session_helper.dart';
import 'package:just_audio/just_audio.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  final AudioPlayer player = AudioPlayer();
  List<Song> musics = [];
  int currentIndex = 0;

  int? get androidSessionId => Platform.isAndroid ? player.androidAudioSessionId : null;

  // Méthode itile

  void setMusics(List<Song> songs) {
    musics = songs;
    // _loadCurrentSong();
  }

  void addSongs(Song song) {
    musics.add(song);
    // if (musics.length == 1) _loadCurrentSong();
  }

  Song? get currentSong {
    if (musics.isEmpty) return null;
    return musics[currentIndex];
  }

  void setCurrentIndex(int index) {
    if (index < 0 || index >= musics.length) return;
    currentIndex = index;
  }

  // ------------------------
  // Lecture
  // ------------------------

  void togglePlayPause() async {
    if (player.playing) {
      player.pause();
    } else {
      player.play();
    }
  }

  Future<void> seekToNext() async {
    if (player.hasNext) {
      await player.seekToNext();
      await player.play();
    } else {}
  }

  void seekToPrevious() async {
    if (player.hasPrevious) {
      await player.seekToPrevious();
      await player.play();
    } else {
      // si tu veux revenir au début
      await player.seek(Duration.zero, index: 0);
    }
  }

  void seekToIndex(int index) async {
    if (index != currentIndex) {
      await player.seek(Duration.zero, index: index);
      await player.play();
    } else {
      togglePlayPause();
    }
  }

  Timer? _positionSaveTimer;

  Future<void> initialize() async {
    await initAudioSession(player);

    player.currentIndexStream.listen((index) {
      if (index != null && index >= 0 && index < musics.length) {
        currentIndex = index;
        PersistenceService.saveCurrentIndex(index);
      }
    });

    player.positionStream.listen((position) {
      _positionSaveTimer?.cancel();
      _positionSaveTimer = Timer(const Duration(seconds: 5), () {
        PersistenceService.savePosition(position);
      });
    });

    await _restoreSession();
  }

  Future<void> _restoreSession() async {
    final paths = await PersistenceService.loadPlaylist();
    if (paths.isEmpty) return;

    final songs = <Song>[];
    for (final path in paths) {
      final file = File(path);
      if (!await file.exists()) continue;
      final meta = readMetadata(file, getImage: true);
      songs.add(Song.fromMetadata(meta, path: path));
    }
    if (songs.isEmpty) return;

    musics = songs;
    final playlist = songs
        .map((song) => AudioSource.uri(Uri.file(song.path)))
        .toList();

    await player.setAudioSources(playlist);

    final savedIndex = await PersistenceService.loadCurrentIndex();
    final savedPosition = await PersistenceService.loadPosition();
    final safeIndex = savedIndex.clamp(0, songs.length - 1);
    await player.seek(savedPosition, index: safeIndex);
  }

  // ------------------------
  // Chargement du morceau courant
  // ------------------------
}
