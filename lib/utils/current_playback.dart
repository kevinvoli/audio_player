import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/utils/stream_combine.dart';

typedef CurrentPlayback = ({int? index, bool playing});

/// Index courant (sans les émissions transitoires d'un remove/insert) et état
/// de lecture, combinés en un seul flux : une seule écoute de `playingStream`
/// pour toute une liste.
Stream<CurrentPlayback> currentPlaybackStream(PlayerService service) =>
    combineLatest2<int?, bool, CurrentPlayback>(
      service.stableIndexStream,
      service.player.playingStream,
      (index, playing) => (index: index, playing: playing),
      initialA: service.currentIndex,
      initialB: service.player.playing,
    ).distinct();
