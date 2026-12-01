import 'dart:async';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/ab_loop_controller.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:audio_player/services/audio_source_factory.dart';
import 'package:audio_player/services/persistence_service.dart';
import 'package:audio_player/services/sleep_timer_controller.dart';
import 'package:audio_player/services/song_loader.dart';
import 'package:audio_player/utils/permission.dart';
import 'package:audio_player/utils/playback_logic.dart';
import 'package:audio_player/utils/session_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

class PlayerService {
  static final PlayerService _instance = PlayerService._(
    AudioPlayer(),
    SongLoader.fromPaths,
    artworkFileUri,
    requestNotificationPermissionOnce,
    autoSave: true,
  );

  /// Remplace le singleton dans les tests de widgets ; `_instance` n'est alors
  /// pas construit (champ statique initialisé à la première lecture).
  @visibleForTesting
  static PlayerService? debugOverride;

  factory PlayerService() => debugOverride ?? _instance;

  @visibleForTesting
  PlayerService.forTesting({
    required AudioPlayer player,
    Future<List<Song>> Function(List<String> paths)? loadSongs,
    ArtworkResolver resolveArtwork = noArtwork,
    Future<void> Function()? onFirstPlay,
  }) : this._(
         player,
         loadSongs ?? SongLoader.fromPaths,
         resolveArtwork,
         onFirstPlay ?? _noop,
         autoSave: false,
       );

  PlayerService._(
    this.player,
    this._loadSongs,
    this._resolveArtwork,
    this._onFirstPlay, {
    required bool autoSave,
  }) : _autoSave = autoSave;

  static Future<void> _noop() async {}

  static const _artworkBatchSize = 8;

  final AudioPlayer player;
  final Future<List<Song>> Function(List<String> paths) _loadSongs;
  final ArtworkResolver _resolveArtwork;
  final Future<void> Function() _onFirstPlay;
  final bool _autoSave;

  final ValueNotifier<List<Song>> _queue = ValueNotifier(const []);
  final ValueNotifier<bool> _isRestoring = ValueNotifier(false);

  /// File de lecture observable (listes non modifiables), en lecture seule :
  /// seul le service l'écrit.
  ValueListenable<List<Song>> get queue => _queue;
  ValueListenable<bool> get isRestoring => _isRestoring;

  late final Listenable queueState = Listenable.merge([_isRestoring, _queue]);

  late final SleepTimerController sleepTimer = SleepTimerController(
    onExpire: player.pause,
  );

  AbLoopController? _abLoop;
  AbLoopController get abLoop => _abLoop ??= AbLoopController(
    positionStream: player.positionStream,
    currentSourceStream: skipSequenceTransitions<SequenceState, Object?>(
      player.sequenceStateStream,
      sequenceOf: (s) => s.sequence,
      select: (s) => s.currentSource,
    ),
    seek: player.seek,
  );

  /// Index courant, sans les émissions transitoires d'un remove/insert, partagé
  /// entre tous les abonnés (le dernier index est rejoué à l'abonnement).
  ///
  /// La valeur rejouée aux abonnés tardifs peut précéder le dernier `loadQueue` :
  /// lire [currentSong]/[currentIndex] pour l'état courant.
  late final Stream<int?> stableIndexStream = _shareStableIndex();

  int _currentIndex = 0;
  // Nombre de loadQueue en attente du player : les index émis pendant ce temps
  // visent la nouvelle file, pas `_queue`.
  int _pendingLoads = 0;
  // Numéro du dernier loadQueue : un appel dépassé pendant la préparation des
  // sources (pochettes) s'abandonne, le dernier appelé gagne.
  int _loadGeneration = 0;
  bool _firstPlayHandled = false;
  bool _watching = false;
  int? _lastSavedIndex;
  String? _lastSavedPath;

  int get currentIndex => _currentIndex;

  Song? get currentSong {
    final songs = _queue.value;
    if (_currentIndex < 0 || _currentIndex >= songs.length) return null;
    return songs[_currentIndex];
  }

  Stream<int?> _shareStableIndex() {
    final hub = StreamController<int?>.broadcast();
    var hasValue = false;
    int? latest;
    skipSequenceTransitions<SequenceState, int?>(
      player.sequenceStateStream,
      sequenceOf: (s) => s.sequence,
      select: (s) => s.currentIndex,
    ).distinct().listen(
      (index) {
        final length = _queue.value.length;
        if (_pendingLoads == 0 &&
            index != null &&
            index >= 0 &&
            index < length) {
          _currentIndex = index;
        }
        hasValue = true;
        latest = index;
        hub.add(index);
      },
      onError: hub.addError,
      onDone: hub.close,
    );

    return Stream<int?>.multi((controller) {
      if (hasValue) controller.add(latest);
      final sub = hub.stream.listen(
        controller.add,
        onError: controller.addError,
      );
      controller.onCancel = sub.cancel;
    }, isBroadcast: true);
  }

  // ------------------------
  // Lecture
  // ------------------------

  Future<void> togglePlayPause() async {
    if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero, index: player.effectiveIndices.first);
      _play();
    } else if (player.playing) {
      await player.pause();
    } else {
      _play();
    }
  }

  Future<void> seekToNext() async {
    if (!player.hasNext) return;
    await player.seekToNext();
    _play();
  }

  Future<void> seekToPrevious() async {
    if (shouldRestartTrack(player.position, hasPrevious: player.hasPrevious)) {
      await player.seek(Duration.zero);
      return;
    }
    await player.seekToPrevious();
    _play();
  }

  Future<void> seekToIndex(int index) async {
    if (index < 0 || index >= _queue.value.length) return;
    if (index != _currentIndex) {
      await player.seek(Duration.zero, index: index);
      _play();
    } else if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero, index: index);
      _play();
    } else {
      await togglePlayPause();
    }
  }

  Future<void> seek(Duration position) => player.seek(position);

  Future<void> toggleShuffle() async {
    final enable = !player.shuffleModeEnabled;
    await player.setShuffleModeEnabled(enable);
    if (enable) await player.shuffle();
    await _saveSession(player.position);
  }

  Future<void> cycleLoopMode() async {
    await player.setLoopMode(switch (player.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    });
    await _saveSession(player.position);
  }

  Future<void> setSpeed(double speed) async {
    await player.setSpeed(speed);
    await _saveSession(player.position);
  }

  // `play()` ne se termine qu'à la pause : on ne l'attend jamais.
  void _play() {
    if (!_firstPlayHandled) {
      _firstPlayHandled = true;
      unawaited(
        Future<void>.sync(_onFirstPlay).catchError((Object e) {
          debugPrint('Permission de notification impossible : $e');
        }),
      );
    }
    unawaited(
      player.play().catchError((Object e) {
        debugPrint('Lecture impossible : $e');
      }),
    );
  }

  // ------------------------
  // File d'attente
  // ------------------------

  /// Remplace la file. Sans [autoplay], la lecture en cours est mise en pause.
  /// Relance la [PlayerException] du premier morceau illisible, après avoir
  /// aligné l'état local sur la file déjà portée par le player.
  Future<void> loadQueue(
    List<Song> songs, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool autoplay = false,
  }) async {
    await _loadQueue(
      songs,
      initialIndex: initialIndex,
      initialPosition: initialPosition,
      autoplay: autoplay,
      persist: true,
    );
  }

  // [persist] à false : l'appelant sauvegarde lui-même, une fois ses réglages
  // appliqués (voir _restoreQueue). Renvoie `false` si la file n'a pas été
  // installée (appel dépassé ou interrompu par un autre loadQueue).
  Future<bool> _loadQueue(
    List<Song> songs, {
    required int initialIndex,
    required Duration initialPosition,
    required bool autoplay,
    required bool persist,
  }) async {
    if (songs.isEmpty) return false;
    final newQueue = List<Song>.unmodifiable(songs);
    final index = initialIndex.clamp(0, newQueue.length - 1);
    final generation = ++_loadGeneration;
    if (!autoplay) await player.pause();
    final sources = await _toSources(newQueue, generation);
    if (sources == null) return false;
    PlayerException? failure;
    StackTrace? failureTrace;
    _pendingLoads++;
    try {
      await player.setAudioSources(
        sources,
        initialIndex: index,
        initialPosition: initialPosition,
      );
      _installQueue(newQueue, index);
    } on PlayerInterruptedException {
      return false;
    } on PlayerException catch (e, trace) {
      _installQueue(newQueue, index);
      failure = e;
      failureTrace = trace;
    } finally {
      _pendingLoads--;
    }
    if (persist) await _saveSession(initialPosition);
    if (failure != null) Error.throwWithStackTrace(failure, failureTrace!);
    if (autoplay) _play();
    return true;
  }

  /// Sources dans l'ordre de [songs], résolues par lots de
  /// [_artworkBatchSize] (chaque pochette est écrite sur disque). Renvoie `null`
  /// si un autre `loadQueue` a pris la main ([generation] dépassé) entre deux
  /// lots.
  Future<List<AudioSource>?> _toSources(
    List<Song> songs,
    int generation,
  ) async {
    final sources = <AudioSource>[];
    for (var i = 0; i < songs.length; i += _artworkBatchSize) {
      final batch = songs.skip(i).take(_artworkBatchSize);
      sources.addAll(
        await Future.wait(
          batch.map((s) => toAudioSource(s, resolveArtwork: _resolveArtwork)),
        ),
      );
      if (generation != _loadGeneration) return null;
    }
    return sources;
  }

  void _installQueue(List<Song> newQueue, int index) {
    _currentIndex = index;
    _abLoop?.clear();
    _queue.value = newQueue;
  }

  Future<void> removeAt(int index) async {
    final songs = _queue.value;
    if (index < 0 || index >= songs.length) return;
    final wasCurrent = index == _currentIndex;
    if (wasCurrent) _abLoop?.clear();
    // Retrait local avant l'await : le Dismissible exige une liste déjà à jour.
    final remaining = List<Song>.of(songs)..removeAt(index);
    _currentIndex = remaining.isEmpty
        ? 0
        : indexAfterRemoval(
            currentIndex: _currentIndex,
            removedIndex: index,
          ).clamp(0, remaining.length - 1);
    _queue.value = List<Song>.unmodifiable(remaining);

    // just_audio retire la source côté Dart avant l'appel plateforme : en cas
    // d'échec, la file du player est déjà à jour, pas de rollback.
    try {
      await player.removeAudioSourceAt(index);
    } on Object catch (e) {
      debugPrint('Retrait de la source impossible : $e');
    }
    if (remaining.isEmpty) {
      await player.stop();
      await _clearPersisted();
      return;
    }
    await _saveSession(wasCurrent ? Duration.zero : player.position);
  }

  Future<bool> insertAt(int index, Song song) async {
    final source = await toAudioSource(song, resolveArtwork: _resolveArtwork);
    final before = _queue.value;
    final position = index.clamp(0, before.length);
    final previousIndex = _currentIndex;
    final wasEmpty = before.isEmpty;

    _currentIndex = wasEmpty
        ? 0
        : indexAfterInsertion(
            currentIndex: _currentIndex,
            insertedIndex: position,
          );
    final inserted = List<Song>.unmodifiable(
      List<Song>.of(before)..insert(position, song),
    );
    _queue.value = inserted;
    try {
      if (wasEmpty) {
        await player.setAudioSources([source]);
      } else {
        await player.insertAudioSource(position, source);
      }
    } on PlayerInterruptedException {
      // Un loadQueue concurrent a remplacé les sources : rien à retirer côté
      // player, et son état local ne doit pas être écrasé.
      if (identical(_queue.value, inserted)) {
        _currentIndex = previousIndex;
        _queue.value = before;
      }
      return false;
    } on Object catch (e) {
      // En file vide, le player porte déjà la source : on garde l'état local aligné.
      if (!(wasEmpty && e is PlayerException)) {
        // insertAudioSource insère côté Dart avant l'appel plateforme.
        try {
          await player.removeAudioSourceAt(position);
        } on Object {
          // best effort
        }
        _currentIndex = previousIndex;
        _queue.value = before;
        return false;
      }
    }
    await _saveSession(wasEmpty ? Duration.zero : player.position);
    return true;
  }

  /// Écrit l'instantané de la session depuis l'état réel ; une file vide n'est
  /// jamais sauvegardée (voir [_clearPersisted]).
  Future<void> _saveSession(Duration position) {
    final songs = _queue.value;
    if (songs.isEmpty) return Future<void>.value();
    final path = currentSong?.path;
    _lastSavedIndex = _currentIndex;
    _lastSavedPath = path;
    return PersistenceService.saveSession(
      SessionSnapshot(
        paths: songs.map((s) => s.path).toList(),
        currentPath: path,
        currentIndex: _currentIndex,
        positionMs: position.inMilliseconds,
        shuffle: player.shuffleModeEnabled,
        loopMode: player.loopMode.name,
        speed: player.speed,
      ),
    );
  }

  // ------------------------
  // Session
  // ------------------------

  Future<void> initSession() async {
    try {
      await initAudioSession();
    } on Object catch (e) {
      debugPrint('Session audio indisponible : $e');
    }
  }

  Future<void> restoreSession() async {
    _isRestoring.value = true;
    try {
      await _restoreQueue();
    } on Object catch (e) {
      debugPrint('Restauration de la session impossible : $e');
    } finally {
      _watchPlayback();
      _isRestoring.value = false;
    }
  }

  Future<void> _restoreQueue() async {
    final session = await PersistenceService.loadSession();
    if (session == null || session.paths.isEmpty) return;

    final songs = await _loadSongs(session.paths);
    if (songs.isEmpty) {
      await _clearPersisted();
      return;
    }

    final restoredPaths = songs.map((s) => s.path).toList();
    final savedPath = session.currentPath;
    final index = resolveRestoreIndex(
      restoredPaths: restoredPaths,
      savedPath: savedPath,
      savedIndex: session.currentIndex,
    );
    final savedPathLost =
        savedPath != null && !restoredPaths.contains(savedPath);
    final position = savedPathLost
        ? Duration.zero
        : Duration(milliseconds: session.positionMs);

    final bool installed;
    try {
      installed = await _loadQueue(
        songs,
        initialIndex: index,
        initialPosition: position,
        autoplay: false,
        persist: false,
      );
    } on PlayerException {
      await _discardQueue();
      return;
    }
    if (!installed) return;
    // Après setAudioSources : les modes s'appliquent à la file déjà chargée.
    await player.setShuffleModeEnabled(session.shuffle);
    await player.setLoopMode(
      LoopMode.values.asNameMap()[session.loopMode] ?? LoopMode.off,
    );
    await player.setSpeed(session.speed);
    await _saveSession(position);
  }

  Future<void> _discardQueue() async {
    _currentIndex = 0;
    _queue.value = const [];
    try {
      await player.clearAudioSources();
    } on Object {
      await player.stop();
    }
    await _clearPersisted();
  }

  Future<void> _clearPersisted() {
    _lastSavedIndex = null;
    _lastSavedPath = null;
    return PersistenceService.clear();
  }

  void _watchPlayback() {
    if (_watching) return;
    _watching = true;

    stableIndexStream.listen((index) {
      if (_pendingLoads > 0) return;
      final songs = _queue.value;
      if (index == null || index < 0 || index >= songs.length) return;
      final path = songs[index].path;
      if (index == _lastSavedIndex && path == _lastSavedPath) return;
      _lastSavedIndex = index;
      _lastSavedPath = path;
      unawaited(_saveSession(player.position));
    });

    if (!_autoSave) return;
    Timer.periodic(const Duration(seconds: 5), (_) {
      if (player.playing) _savePosition();
    });
    AppLifecycleListener(onPause: _savePosition, onDetach: _savePosition);
  }

  void _savePosition() => unawaited(_saveSession(player.position));
}
