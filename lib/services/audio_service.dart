import 'dart:async';
import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/ab_loop_controller.dart';
import 'package:audio_player/services/persistence_service.dart';
import 'package:audio_player/services/sleep_timer_controller.dart';
import 'package:audio_player/utils/playback_logic.dart';
import 'package:audio_player/utils/session_helper.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  final AudioPlayer player = AudioPlayer();
  List<Song> musics = [];
  int currentIndex = 0;

  final ValueNotifier<bool> isRestoring = ValueNotifier(false);
  late final SleepTimerController sleepTimer = SleepTimerController(
    onExpire: player.pause,
  );
  late final AbLoopController abLoop = AbLoopController(
    positionStream: player.positionStream,
    currentSourceStream: skipSequenceTransitions<SequenceState, Object?>(
      player.sequenceStateStream,
      sequenceOf: (s) => s.sequence,
      select: (s) => s.currentSource,
    ),
    seek: player.seek,
  );
  final ValueNotifier<int> queueRevision = ValueNotifier(0);

  bool _watching = false;
  int? _lastSavedIndex;
  String? _lastSavedPath;

  int? get androidSessionId =>
      Platform.isAndroid ? player.androidAudioSessionId : null;

  Song? get currentSong {
    if (currentIndex < 0 || currentIndex >= musics.length) return null;
    return musics[currentIndex];
  }

  // ------------------------
  // Lecture
  // ------------------------

  Future<void> togglePlayPause() async {
    if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero, index: player.effectiveIndices.first);
      player.play();
    } else if (player.playing) {
      await player.pause();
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
    } else if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero, index: index);
      player.play();
    } else {
      togglePlayPause();
    }
  }

  // ------------------------
  // File d'attente
  // ------------------------

  Future<void> removeAt(int index) async {
    if (index < 0 || index >= musics.length) return;
    final wasCurrent = index == currentIndex;
    if (wasCurrent) abLoop.clear();
    // Retrait local avant l'await : le Dismissible exige une liste déjà à jour.
    musics.removeAt(index);
    currentIndex = musics.isEmpty
        ? 0
        : indexAfterRemoval(
            currentIndex: currentIndex,
            removedIndex: index,
          ).clamp(0, musics.length - 1);

    await player.removeAudioSourceAt(index);
    if (musics.isEmpty) {
      queueRevision.value++;
      await player.stop();
      await _clearPersisted();
      return;
    }
    await persistQueue();
    if (wasCurrent) await PersistenceService.savePosition(Duration.zero);
  }

  Future<bool> insertAt(int index, Song song) async {
    final source = _toSource(song);
    final position = index.clamp(0, musics.length);
    final previousIndex = currentIndex;
    final wasEmpty = musics.isEmpty;

    musics.insert(position, song);
    currentIndex = wasEmpty
        ? 0
        : indexAfterInsertion(
            currentIndex: currentIndex,
            insertedIndex: position,
          );
    try {
      if (wasEmpty) {
        await player.setAudioSources([source]);
      } else {
        await player.insertAudioSource(position, source);
      }
    } on Object catch (e) {
      // En file vide, le player porte déjà la source : on garde l'état local aligné.
      if (!(wasEmpty && e is PlayerException)) {
        // insertAudioSource insère côté Dart avant l'appel plateforme.
        try {
          await player.removeAudioSourceAt(position);
        } on Object {
          // best effort
        }
        musics.removeAt(position);
        currentIndex = previousIndex;
        return false;
      }
    }
    if (wasEmpty) {
      queueRevision.value++;
      await PersistenceService.savePosition(Duration.zero);
    }
    await persistQueue();
    return true;
  }

  Future<void> replaceQueue(List<Song> songs, {int initialIndex = 0}) async {
    if (songs.isEmpty) return;
    final queue = List<Song>.of(songs);
    final index = initialIndex.clamp(0, queue.length - 1);
    try {
      await player.setAudioSources(
        queue.map(_toSource).toList(),
        initialIndex: index,
        initialPosition: Duration.zero,
      );
    } on PlayerInterruptedException {
      return;
    } on PlayerException {
      // Le player porte déjà la nouvelle file : l'état local doit la refléter.
      await _applyQueue(queue, index);
      rethrow;
    }
    await _applyQueue(queue, index);
  }

  Future<void> _applyQueue(List<Song> queue, int index) async {
    musics = queue;
    currentIndex = index;
    abLoop.clear();
    queueRevision.value++;
    await persistQueue();
    await PersistenceService.savePosition(Duration.zero);
  }

  AudioSource _toSource(Song song) => AudioSource.uri(Uri.file(song.path));

  Future<void> persistQueue() async {
    await PersistenceService.savePlaylist(musics.map((s) => s.path).toList());
    await PersistenceService.saveCurrentIndex(currentIndex);
    final song = currentSong;
    if (song != null) await PersistenceService.saveCurrentPath(song.path);
    _lastSavedIndex = currentIndex;
    _lastSavedPath = song?.path;
  }

  // ------------------------
  // Session
  // ------------------------

  Future<void> initSession() async {
    try {
      await initAudioSession(player);
    } on Object catch (e) {
      debugPrint('Session audio indisponible : $e');
    }
  }

  Future<void> restoreSession() async {
    isRestoring.value = true;
    try {
      await _restoreQueue();
    } finally {
      _watchPlayback();
      isRestoring.value = false;
    }
  }

  Future<void> _restoreQueue() async {
    final paths = await PersistenceService.loadPlaylist();
    if (paths.isEmpty) return;

    final songs = <Song>[];
    for (final path in paths) {
      try {
        final file = File(path);
        if (!await file.exists()) continue;
        songs.add(
          Song.fromMetadata(readMetadata(file, getImage: true), path: path),
        );
      } on Object {
        continue;
      }
    }
    if (songs.isEmpty) {
      await _clearPersisted();
      return;
    }

    final restoredPaths = songs.map((s) => s.path).toList();
    final savedPath = await PersistenceService.loadCurrentPath();
    final index = resolveRestoreIndex(
      restoredPaths: restoredPaths,
      savedPath: savedPath,
      savedIndex: await PersistenceService.loadCurrentIndex(),
    );
    final savedPathLost =
        savedPath != null && !restoredPaths.contains(savedPath);
    final position = savedPathLost
        ? Duration.zero
        : await PersistenceService.loadPosition();

    try {
      await player.setAudioSources(
        songs.map(_toSource).toList(),
        initialIndex: index,
        initialPosition: position,
      );
    } on PlayerInterruptedException {
      return;
    } on PlayerException {
      musics = [];
      currentIndex = 0;
      try {
        await player.clearAudioSources();
      } on Object {
        await player.stop();
      }
      await _clearPersisted();
      return;
    }
    musics = songs;
    currentIndex = index;
    queueRevision.value++;

    if (songs.length != paths.length || savedPathLost) {
      await persistQueue();
      await PersistenceService.savePosition(position);
    }
  }

  Future<void> _clearPersisted() {
    _lastSavedIndex = null;
    _lastSavedPath = null;
    return PersistenceService.clear();
  }

  void _watchPlayback() {
    if (_watching) return;
    _watching = true;

    skipSequenceTransitions<SequenceState, int?>(
      player.sequenceStateStream,
      sequenceOf: (s) => s.sequence,
      select: (s) => s.currentIndex,
    ).distinct().listen((index) {
      if (index == null || index < 0 || index >= musics.length) return;
      currentIndex = index;
      final path = musics[index].path;
      if (index == _lastSavedIndex && path == _lastSavedPath) return;
      _lastSavedIndex = index;
      _lastSavedPath = path;
      PersistenceService.saveCurrentIndex(index);
      PersistenceService.saveCurrentPath(path);
      PersistenceService.savePosition(player.position);
    });

    Timer.periodic(const Duration(seconds: 5), (_) {
      if (player.playing) _savePosition();
    });
    AppLifecycleListener(onPause: _savePosition, onDetach: _savePosition);
  }

  void _savePosition() {
    if (musics.isEmpty) return;
    PersistenceService.savePosition(player.position);
  }
}
