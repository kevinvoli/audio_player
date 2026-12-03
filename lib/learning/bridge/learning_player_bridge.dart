import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/ab_loop_controller.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

abstract interface class LearningPlayerBridge {
  Stream<Duration> get positionStream;
  Duration? get duration;
  Song? get currentSong;
  Stream<Song?> get currentSongStream;
  Future<void> seek(Duration position);
  Future<void> play();
  Future<void> pause();
  bool get playing;
  Stream<bool> get playingStream;
  Future<void> load(Song song, {Duration position = Duration.zero});
  double get speed;
  Future<void> setSpeed(double speed);
  ValueListenable<AbLoop?> get abLoop;
  void clearAbLoop();

  /// Émet quand la minuterie de sommeil expire.
  Stream<void> get sleepTimerExpired;
}

class PlayerServiceBridge implements LearningPlayerBridge {
  PlayerServiceBridge([this._explicit]);

  final PlayerService? _explicit;

  // Résolu à chaque accès : un PlayerService.debugOverride posé après la
  // construction du pont reste respecté.
  PlayerService get _service => _explicit ?? PlayerService();

  @override
  Stream<Duration> get positionStream => _service.player.positionStream;

  @override
  Duration? get duration => _service.player.duration;

  @override
  Song? get currentSong => _service.currentSong;

  @override
  late final Stream<Song?> currentSongStream = Stream<Song?>.multi((
    controller,
  ) {
    final service = _service;
    var emitted = false;
    String? lastPath;
    void emit() {
      final song = service.currentSong;
      if (emitted && song?.path == lastPath) return;
      emitted = true;
      lastPath = song?.path;
      controller.add(song);
    }

    if (service.currentSong != null) emit();
    final sub = service.stableIndexStream.listen(
      (_) => emit(),
      onError: controller.addError,
    );
    service.queue.addListener(emit);
    controller.onCancel = () {
      service.queue.removeListener(emit);
      return sub.cancel();
    };
  }, isBroadcast: true);

  @override
  Future<void> seek(Duration position) => _service.seek(position);

  @override
  Future<void> play() async {
    final service = _service;
    final player = service.player;
    if (player.processingState == ProcessingState.completed) {
      final position = player.position;
      final duration = player.duration;
      await service.seekToIndex(service.currentIndex);
      if (position > Duration.zero &&
          (duration == null || position < duration)) {
        await service.seek(position);
      }
    } else if (!player.playing) {
      await service.togglePlayPause();
    }
  }

  @override
  Future<void> pause() async {
    if (_service.player.playing) await _service.player.pause();
  }

  @override
  bool get playing => _service.player.playing;

  @override
  Stream<bool> get playingStream => _service.player.playingStream;

  @override
  Future<void> load(Song song, {Duration position = Duration.zero}) {
    if (currentSong?.path == song.path) return seek(position);
    return _service.loadQueue([song], initialPosition: position);
  }

  @override
  double get speed => _service.player.speed;

  @override
  Future<void> setSpeed(double speed) => _service.setSpeed(speed);

  @override
  ValueListenable<AbLoop?> get abLoop => _service.abLoop.loop;

  @override
  void clearAbLoop() => _service.abLoop.clear();

  @override
  Stream<void> get sleepTimerExpired => _service.sleepTimer.expired;
}
