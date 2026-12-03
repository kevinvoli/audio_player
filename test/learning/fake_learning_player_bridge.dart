import 'dart:async';

import 'package:audio_player/learning/bridge/learning_player_bridge.dart';
import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/model/song.dart';
import 'package:flutter/foundation.dart';

/// Pont de lecteur factice : les flux sont pilotés à la main par les tests et
/// chaque appel est consigné dans [calls] (`seek:4000`, `play`, `pause`,
/// `clearAbLoop`).
class FakeLearningPlayerBridge implements LearningPlayerBridge {
  FakeLearningPlayerBridge({Song? song}) : _song = song ?? Song(path: 'a.mp3');

  final StreamController<Duration> _position =
      StreamController<Duration>.broadcast();
  final StreamController<Song?> _songs = StreamController<Song?>.broadcast();
  final StreamController<bool> _playing = StreamController<bool>.broadcast();
  final ValueNotifier<AbLoop?> _abLoop = ValueNotifier<AbLoop?>(null);
  final StreamController<void> _sleepExpired = StreamController<void>.broadcast(
    sync: true,
  );

  final List<String> calls = <String>[];

  /// Vitesses passées à [setSpeed], dans l'ordre.
  final List<double> speedCalls = <double>[];

  /// Si renseigné, [seek] attend ce Completer avant de rendre la main.
  Completer<void>? seekGate;

  /// Si renseigné, [seek] lève cette erreur (après avoir été consigné).
  Object? seekError;

  Song? _song;
  Duration? _duration;
  bool _isPlaying = true;
  double _speed = 1;

  List<Duration> get seeks => [
    for (final call in calls)
      if (call.startsWith('seek:'))
        Duration(milliseconds: int.parse(call.substring(5))),
  ];

  void emitPosition(Duration position) => _position.add(position);

  void emitSong(Song? song) {
    _song = song;
    _songs.add(song);
  }

  /// Équivalent d'un appui de l'utilisateur sur lecture (ou pause).
  void userSetPlaying({required bool playing}) {
    _isPlaying = playing;
    _playing.add(playing);
  }

  void setAbLoop(AbLoop? loop) => _abLoop.value = loop;

  /// Équivalent de l'expiration de la minuterie de sommeil.
  void expireSleepTimer() => _sleepExpired.add(null);

  void setSpeedValue(double speed) => _speed = speed;

  void setDuration(Duration? value) => _duration = value;

  Future<void> close() async {
    await _position.close();
    await _songs.close();
    await _playing.close();
    await _sleepExpired.close();
    _abLoop.dispose();
  }

  @override
  Stream<Duration> get positionStream => _position.stream;

  @override
  Duration? get duration => _duration;

  @override
  Song? get currentSong => _song;

  @override
  Stream<Song?> get currentSongStream => _songs.stream;

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek:${position.inMilliseconds}');
    await seekGate?.future;
    final error = seekError;
    if (error != null) throw error;
  }

  @override
  Future<void> play() async {
    calls.add('play');
    userSetPlaying(playing: true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    userSetPlaying(playing: false);
  }

  @override
  bool get playing => _isPlaying;

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  Future<void> load(Song song, {Duration position = Duration.zero}) async {
    calls.add('load:${song.path}');
  }

  @override
  double get speed => _speed;

  @override
  Future<void> setSpeed(double speed) async {
    speedCalls.add(speed);
    _speed = speed;
  }

  @override
  ValueListenable<AbLoop?> get abLoop => _abLoop;

  @override
  void clearAbLoop() {
    calls.add('clearAbLoop');
    _abLoop.value = null;
  }

  @override
  Stream<void> get sleepTimerExpired => _sleepExpired.stream;
}
