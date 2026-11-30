import 'dart:async';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/pages/equalizer_page.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/theme/artwork_contrast.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/common/empty_state.dart';
import 'package:audio_player/widget/player_controls.dart';
import 'package:audio_player/widget/player/artwork_scrim.dart';
import 'package:audio_player/widget/player/dominant_color_background.dart';
import 'package:audio_player/widget/player/dominant_color_controller.dart';
import 'package:audio_player/widget/player/lyrics_view.dart';
import 'package:audio_player/widget/player/track_info.dart';
import 'package:audio_player/widget/progress_bar_widget.dart';
import 'package:audio_player/widget/shuffle_repeat_widget.dart';
import 'package:audio_player/widget/sleep_timer_widget.dart';
import 'package:audio_player/widget/speed_control_widget.dart';
import 'package:flutter/material.dart';

class HomePage extends StatefulWidget {
  final VoidCallback? onGoToPlaylist;
  const HomePage({super.key, this.onGoToPlaylist});

  @override
  State<StatefulWidget> createState() => HomePageState();
}

class HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  final audioService = PlayerService();
  final _dominantColor = DominantColorController();
  late final AnimationController _rotation = AnimationController(
    duration: const Duration(seconds: 10),
    vsync: this,
  );
  late final StreamSubscription<bool> _playingSub;
  late final StreamSubscription<int?> _indexSub;

  Song? _song;
  bool _showLyrics = false;
  bool _playing = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _song = audioService.currentSong;
    _dominantColor.updateFor(_song);
    _playingSub = audioService.player.playingStream.listen((playing) {
      _playing = playing;
      _syncRotation();
    });
    _indexSub = audioService.stableIndexStream.listen((_) => _syncSong());
    audioService.queue.addListener(_syncSong);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncRotation();
  }

  void _syncRotation() {
    if (_playing && !_reduceMotion) {
      if (!_rotation.isAnimating) _rotation.repeat();
    } else if (_reduceMotion) {
      _rotation.value = 0;
    } else {
      _rotation.stop();
    }
  }

  @override
  void dispose() {
    audioService.queue.removeListener(_syncSong);
    _indexSub.cancel();
    _playingSub.cancel();
    _rotation.dispose();
    _dominantColor.dispose();
    super.dispose();
  }

  void _syncSong() {
    final song = audioService.currentSong;
    if (!mounted || identical(song, _song)) return;
    setState(() {
      _song = song;
      _showLyrics = false;
    });
    _dominantColor.updateFor(song);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<Color?>(
      valueListenable: _dominantColor,
      builder: (context, dominant, _) => Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: scheme.surface,
        appBar: AppBar(
          backgroundColor: artworkScrimColor(scheme),
          foregroundColor: artworkTextColor(scheme, dominant),
          elevation: 0,
          title: const Text("Lecture en cours"),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.equalizer),
              tooltip: "Égaliseur",
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EqualizerPage()),
              ),
            ),
          ],
        ),
        body: DominantColorBackground(
          controller: _dominantColor,
          child: ArtworkForeground(
            dominantColor: dominant,
            child: SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: audioService.queueState,
                builder: (context, _) {
                  if (audioService.isRestoring.value) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final song = _song;
                  return song == null ? _buildEmptyState() : _buildPlayer(song);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ArtworkScrim(
        child: EmptyState(
          icon: Icons.music_off,
          title: "Aucune musique chargée",
          subtitle: "Allez dans la Playlist pour charger un dossier",
          action: ElevatedButton.icon(
            onPressed: widget.onGoToPlaylist,
            icon: const Icon(Icons.queue_music),
            label: const Text("Aller à la Playlist"),
            style: ElevatedButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildArtwork(Song song) {
    final lyrics = song.lyrics;
    if (_showLyrics && lyrics != null && lyrics.isNotEmpty) {
      return LyricsView(
        lyrics: lyrics,
        positionStream: audioService.player.positionStream,
      );
    }
    return RotationTransition(
      turns: _rotation,
      child: ArtworkThumbnail(
        song: song,
        size: 200,
        radius: 100,
        semanticLabel: 'Pochette : ${song.displayTitle}',
      ),
    );
  }

  Widget _buildPlayer(Song song) {
    final hasLyrics = song.lyrics?.isNotEmpty ?? false;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        children: [
          GestureDetector(
            onTap: hasLyrics
                ? () => setState(() => _showLyrics = !_showLyrics)
                : null,
            onHorizontalDragEnd: (details) {
              final v = details.primaryVelocity ?? 0;
              if (v < -300) {
                audioService.seekToNext();
              } else if (v > 300) {
                audioService.seekToPrevious();
              }
            },
            child: AnimatedSwitcher(
              duration: _reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 300),
              child: _buildArtwork(song),
            ),
          ),
          const SizedBox(height: 12),
          ArtworkScrim(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  if (hasLyrics) ...[
                    LyricsHint(showingLyrics: _showLyrics),
                    const SizedBox(height: 12),
                  ],
                  TrackInfo(song: song),
                  const SizedBox(height: 20),
                  ProgressBar(),
                  const SizedBox(height: 16),
                  const PlayerControls(),
                  const SizedBox(height: 8),
                  const ShuffleRepeatWidget(),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [SpeedControlWidget(), SleepTimerWidget()],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
