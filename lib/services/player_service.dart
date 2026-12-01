import 'dart:async';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/ab_loop_controller.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:audio_player/services/audio_source_factory.dart';
import 'package:audio_player/services/persistence_service.dart';
import 'package:audio_player/services/queue_shuffle_order.dart';
import 'package:audio_player/services/sleep_timer_controller.dart';
import 'package:audio_player/services/song_loader.dart';
import 'package:audio_player/utils/permission.dart';
import 'package:audio_player/utils/playback_logic.dart';
import 'package:audio_player/utils/session_helper.dart';
import 'package:audio_player/utils/song_list_view.dart';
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
  final ValueNotifier<bool> _isLoadingQueue = ValueNotifier(false);
  final ValueNotifier<List<int>> _playOrder = ValueNotifier(const <int>[]);
  final QueueShuffleOrder _shuffleOrder = QueueShuffleOrder();

  /// File de lecture observable (listes non modifiables), en lecture seule :
  /// seul le service l'écrit.
  ValueListenable<List<Song>> get queue => _queue;

  /// Ordre de lecture : position de lecture vers index dans [queue]. Identité
  /// hors mode aléatoire ; toujours une permutation de la taille de [queue].
  ValueListenable<List<int>> get playOrder => _playOrder;
  ValueListenable<bool> get isRestoring => _isRestoring;

  /// Vrai pendant l'installation d'une nouvelle file dans le player : `queue`
  /// porte encore l'ancienne, et les retraits sont refusés (voir [removeAt]).
  ValueListenable<bool> get isLoadingQueue => _isLoadingQueue;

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
  Future<void>? _queueTail;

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

  /// À l'activation, l'ordre aléatoire est tiré ici (morceau courant en tête)
  /// puis poussé au player : voir [_pushOrder].
  Future<void> toggleShuffle() => _serialized(() async {
    final enable = !player.shuffleModeEnabled;
    await player.setShuffleModeEnabled(enable);
    final length = _queue.value.length;
    // Pendant un loadQueue, _installQueue lit l'ordre de la nouvelle file.
    if (_pendingLoads == 0 && length > 0) {
      if (enable) {
        _playOrder.value = List<int>.unmodifiable(
          shuffledOrder(length, first: _currentIndex),
        );
        await _pushOrder();
      } else {
        _playOrder.value = List<int>.unmodifiable(identityOrder(length));
      }
    }
    await _saveSession(player.position);
  });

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
    _isLoadingQueue.value = true;
    try {
      await player.setAudioSources(
        sources,
        initialIndex: index,
        initialPosition: initialPosition,
        shuffleOrder: _shuffleOrder,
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
      _isLoadingQueue.value = _pendingLoads > 0;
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
    _playOrder.value = _readPlayOrder(newQueue.length);
    _queue.value = newQueue;
  }

  // Hors mode aléatoire, ou si le player ne porte pas une file de cette taille
  // (chargement interrompu), l'ordre naturel.
  List<int> _readPlayOrder(int length) {
    if (player.shuffleModeEnabled) {
      final indices = player.shuffleIndices;
      if (isPermutationOf(indices, length)) {
        return List<int>.unmodifiable(indices);
      }
    }
    return List<int>.unmodifiable(identityOrder(length));
  }

  // Exécute les opérations de file une à une : chacune lit la file et l'ordre
  // à son tour, et une demande d'ordre n'est jamais écrasée par une autre.
  // Sans opération en cours, l'action démarre aussitôt.
  Future<T> _serialized<T>(Future<T> Function() action) {
    final previous = _queueTail;
    final result = previous == null ? action() : previous.then((_) => action());
    late final Future<void> tail;
    tail = result.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_queueTail, tail)) _queueTail = null;
    });
    _queueTail = tail;
    return result;
  }

  // `player.shuffle()` n'atteint pas ExoPlayer : l'ordre ne part au natif qu'avec
  // une insertion, un retrait ou un déplacement. `moveAudioSource(i, i)` ne
  // change pas les sources, mais retire puis réinsère l'entrée de l'ordre
  // aléatoire : `insert` applique alors l'ordre demandé (voir
  // [QueueShuffleOrder]).
  Future<void> _pushOrder() async {
    final songs = _queue.value;
    if (songs.isEmpty) return;
    final anchor = _currentIndex.clamp(0, songs.length - 1);
    _shuffleOrder.request(_playOrder.value);
    try {
      await player.moveAudioSource(anchor, anchor);
    } on Object catch (e) {
      debugPrint('Ordre de lecture impossible à appliquer : $e');
    } finally {
      _shuffleOrder.cancelRequest();
    }
  }

  /// Place [song] juste après le morceau courant dans l'ordre de lecture. Un
  /// morceau déjà dans la file y est déplacé. `false` si c'est le morceau
  /// courant ou si l'insertion échoue.
  Future<bool> playNext(Song song) =>
      _serialized(() => _enqueue(song, next: true));

  /// Place [song] en fin d'ordre de lecture (déplacé s'il est déjà dans la
  /// file). `false` si c'est le morceau courant ou si l'insertion échoue.
  Future<bool> addToQueue(Song song) =>
      _serialized(() => _enqueue(song, next: false));

  /// Déplace l'entrée de la position [from] à la position [to] de l'ordre de
  /// lecture (positions finales). Mode aléatoire : seul l'ordre de lecture
  /// change, [queue] reste en ordre naturel.
  Future<void> moveInQueue(int from, int to) =>
      _serialized(() => _move(from, to));

  Future<bool> _enqueue(Song song, {required bool next}) async {
    // La source (pochette sur disque) se prépare avant de lire la file : le
    // morceau courant peut changer pendant l'attente.
    final source = indexOfSongOrPath(_queue.value, song) < 0
        ? await toAudioSource(song, resolveArtwork: _resolveArtwork)
        : null;
    if (_pendingLoads > 0) return false;
    final songs = _queue.value;
    final existing = indexOfSongOrPath(songs, song);
    if (songs.isEmpty) return _insertSource(0, song, source!);
    if (existing == _currentIndex) return false;
    final order = _playOrder.value;
    final currentPosition = order.indexOf(_currentIndex);
    if (existing >= 0) {
      final from = order.indexOf(existing);
      final to = !next
          ? order.length - 1
          : from < currentPosition
          ? currentPosition
          : currentPosition + 1;
      await _move(from, to);
      return true;
    }
    return _insertSource(
      next ? _currentIndex + 1 : songs.length,
      song,
      source!,
      orderPosition: next ? currentPosition + 1 : order.length,
    );
  }

  Future<void> _move(int from, int to) async {
    // Pendant un loadQueue, le player porte déjà la nouvelle file : les
    // positions de l'ancienne ne s'y appliquent pas.
    if (_pendingLoads > 0) return;
    final songs = _queue.value;
    if (from == to ||
        from < 0 ||
        to < 0 ||
        from >= songs.length ||
        to >= songs.length) {
      return;
    }
    if (player.shuffleModeEnabled) {
      _playOrder.value = List<int>.unmodifiable(
        moveInOrder(_playOrder.value, from, to),
      );
      await _pushOrder();
    } else {
      final moved = List<Song>.of(songs);
      moved.insert(to, moved.removeAt(from));
      _currentIndex = indexAfterMove(
        currentIndex: _currentIndex,
        from: from,
        to: to,
      );
      _queue.value = List<Song>.unmodifiable(moved);
      // just_audio déplace la source côté Dart avant l'appel plateforme : pas
      // de rollback.
      try {
        await player.moveAudioSource(from, to);
      } on Object catch (e) {
        debugPrint('Déplacement de la source impossible : $e');
      }
    }
    await _saveSession(player.position);
  }

  /// Retire le morceau [index] de la file. `false` si rien n'a été retiré du
  /// player : index invalide, ou chargement d'une autre file en cours (la file
  /// locale est alors tout de même mise à jour pour le `Dismissible`, puis
  /// remplacée par la file chargée).
  Future<bool> removeAt(int index) async {
    final songs = _queue.value;
    if (index < 0 || index >= songs.length) return false;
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
    _playOrder.value = List<int>.unmodifiable(
      orderAfterRemoval(_playOrder.value, index),
    );
    _queue.value = List<Song>.unmodifiable(remaining);
    // Le player porte déjà les nouvelles sources : l'index n'y a aucun sens.
    if (_pendingLoads > 0) return false;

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
      return true;
    }
    await _saveSession(wasCurrent ? Duration.zero : player.position);
    return true;
  }

  /// Insère [song] à l'index [index] de la file. En mode aléatoire, le morceau
  /// prend la position [orderPosition] de l'ordre de lecture (fin d'ordre par
  /// défaut) ; hors mode aléatoire, l'ordre de lecture suit la file.
  Future<bool> insertAt(int index, Song song, {int? orderPosition}) {
    return _serialized(
      () async => _insertSource(
        index,
        song,
        await toAudioSource(song, resolveArtwork: _resolveArtwork),
        orderPosition: orderPosition,
      ),
    );
  }

  Future<bool> _insertSource(
    int index,
    Song song,
    AudioSource source, {
    int? orderPosition,
  }) async {
    if (_pendingLoads > 0) return false;
    final before = _queue.value;
    final orderBefore = _playOrder.value;
    final shuffled = player.shuffleModeEnabled;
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
    _playOrder.value = List<int>.unmodifiable(
      orderAfterInsertion(
        orderBefore,
        insertedIndex: position,
        position: shuffled ? orderPosition ?? orderBefore.length : position,
      ),
    );
    _queue.value = inserted;
    try {
      if (wasEmpty) {
        await player.setAudioSources([source], shuffleOrder: _shuffleOrder);
      } else {
        // L'insertion transmet l'ordre au natif : elle porte l'ordre voulu.
        if (shuffled) _shuffleOrder.request(_playOrder.value);
        await player.insertAudioSource(position, source);
      }
    } on PlayerInterruptedException {
      // Un loadQueue concurrent a remplacé les sources : rien à retirer côté
      // player, et son état local ne doit pas être écrasé.
      if (identical(_queue.value, inserted)) {
        _currentIndex = previousIndex;
        _playOrder.value = orderBefore;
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
        _playOrder.value = orderBefore;
        _queue.value = before;
        return false;
      }
    } finally {
      _shuffleOrder.cancelRequest();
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
    final shuffle = player.shuffleModeEnabled;
    final order = _playOrder.value;
    _lastSavedIndex = _currentIndex;
    _lastSavedPath = path;
    return PersistenceService.saveSession(
      SessionSnapshot(
        paths: songs.map((s) => s.path).toList(),
        currentPath: path,
        currentIndex: _currentIndex,
        positionMs: position.inMilliseconds,
        shuffle: shuffle,
        loopMode: player.loopMode.name,
        speed: player.speed,
        shuffleOrder: shuffle && isPermutationOf(order, songs.length)
            ? order
            : null,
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
    final savedOrder = session.shuffleOrder;
    if (session.shuffle &&
        savedOrder != null &&
        listEquals(restoredPaths, session.paths)) {
      _playOrder.value = List<int>.unmodifiable(savedOrder);
      await _pushOrder();
    } else {
      _playOrder.value = _readPlayOrder(songs.length);
    }
    await player.setLoopMode(
      LoopMode.values.asNameMap()[session.loopMode] ?? LoopMode.off,
    );
    await player.setSpeed(session.speed);
    await _saveSession(position);
  }

  Future<void> _discardQueue() async {
    _currentIndex = 0;
    _playOrder.value = const <int>[];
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
