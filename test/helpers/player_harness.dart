import 'dart:async';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/audio_source_factory.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

class MockAudioPlayer extends Mock implements AudioPlayer {}

class FakeAudioSource extends Fake implements AudioSource {}

void registerAudioFallbacks() {
  registerFallbackValue(FakeAudioSource());
  registerFallbackValue(Duration.zero);
  registerFallbackValue(LoopMode.off);
  registerFallbackValue(DefaultShuffleOrder());
}

/// Banc d'essai : `AudioPlayer` mocké avec des stubs minimaux, plus un flux
/// `sequenceStateStream` pilotable via [emitSequence].
class PlayerHarness {
  PlayerHarness({
    Future<List<Song>> Function(List<String> paths)? loadSongs,
    ArtworkResolver resolveArtwork = noArtwork,
    Future<void> Function()? onFirstPlay,
  }) {
    _stubDefaults();
    service = PlayerService.forTesting(
      player: player,
      loadSongs: loadSongs,
      resolveArtwork: resolveArtwork,
      onFirstPlay: onFirstPlay,
    );
  }

  final MockAudioPlayer player = MockAudioPlayer();
  final StreamController<SequenceState> _sequence =
      StreamController<SequenceState>.broadcast();
  late final PlayerService service;

  void _stubDefaults() {
    when(() => player.sequenceStateStream).thenAnswer((_) => _sequence.stream);
    when(() => player.positionStream).thenAnswer((_) => const Stream.empty());
    when(
      () => player.setAudioSources(
        any(),
        initialIndex: any(named: 'initialIndex'),
        initialPosition: any(named: 'initialPosition'),
        shuffleOrder: any(named: 'shuffleOrder'),
      ),
    ).thenAnswer((_) async => null);
    when(
      () => player.setAudioSources(
        any(),
        shuffleOrder: any(named: 'shuffleOrder'),
      ),
    ).thenAnswer((_) async => null);
    when(() => player.pause()).thenAnswer((_) async {});
    when(() => player.play()).thenAnswer((_) async {});
    when(() => player.stop()).thenAnswer((_) async {});
    when(() => player.clearAudioSources()).thenAnswer((_) async {});
    when(() => player.removeAudioSourceAt(any())).thenAnswer((_) async {});
    when(() => player.insertAudioSource(any(), any())).thenAnswer((_) async {});
    when(() => player.moveAudioSource(any(), any())).thenAnswer((_) async {});
    when(
      () => player.seek(any(), index: any(named: 'index')),
    ).thenAnswer((_) async {});
    when(() => player.seek(any())).thenAnswer((_) async {});
    when(() => player.setShuffleModeEnabled(any())).thenAnswer((_) async {});
    when(() => player.shuffle()).thenAnswer((_) async {});
    when(() => player.setLoopMode(any())).thenAnswer((_) async {});
    when(() => player.setSpeed(any())).thenAnswer((_) async {});
    when(() => player.shuffleModeEnabled).thenReturn(false);
    when(() => player.shuffleIndices).thenReturn(const <int>[]);
    when(() => player.loopMode).thenReturn(LoopMode.off);
    when(() => player.speed).thenReturn(1.0);
    when(() => player.seekToNext()).thenAnswer((_) async {});
    when(() => player.seekToPrevious()).thenAnswer((_) async {});
    when(() => player.position).thenReturn(Duration.zero);
    when(() => player.hasPrevious).thenReturn(true);
    when(() => player.hasNext).thenReturn(true);
    when(() => player.playing).thenReturn(false);
    when(() => player.processingState).thenReturn(ProcessingState.ready);
    when(() => player.effectiveIndices).thenReturn(const [0]);
  }

  /// Émet un état de séquence ; réutiliser la même [sequence] pour une
  /// émission « stable », en créer une nouvelle pour une transition.
  void emitSequence(List<IndexedAudioSource> sequence, int? index) {
    _sequence.add(
      SequenceState(
        sequence: sequence,
        currentIndex: index,
        shuffleIndices: List.generate(sequence.length, (i) => i),
        shuffleModeEnabled: false,
        loopMode: LoopMode.off,
      ),
    );
  }

  Future<void> dispose() => _sequence.close();
}

List<IndexedAudioSource> fakeSequence(int length) =>
    List.generate(length, (i) => AudioSource.uri(Uri.file('/musique/s$i.mp3')));

PlayerException playerException([String message = 'illisible']) =>
    PlayerException(0, message, 0);

PlatformException platformException() => PlatformException(code: 'boom');
