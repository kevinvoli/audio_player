import 'dart:async';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/pages/equalizer_page.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/widget/progress_bar_widget.dart';
import 'package:audio_player/widget/shuffle_repeat_widget.dart';
import 'package:audio_player/widget/sleep_timer_widget.dart';
import 'package:audio_player/widget/speed_control_widget.dart';
import 'package:flutter/material.dart';
import 'package:audio_player/services/audio_service.dart';
import 'package:audio_player/widget/payer_controls.dart';
import 'package:palette_generator/palette_generator.dart';

class HomePage extends StatefulWidget {
  final VoidCallback? onGoToPlaylist;
  const HomePage({super.key, this.onGoToPlaylist});

  @override
  State<StatefulWidget> createState() => HomePageState();
}

class HomePageState extends State<HomePage> with TickerProviderStateMixin {
  final audioService = AudioService();

  StreamSubscription<int?>? _indexSubscription;
  StreamSubscription<bool>? _playingSubscription;
  StreamSubscription<Duration>? _positionSubscription;

  late AnimationController _rotationController;
  late AnimationController _colorController;
  late Animation<Color?> _gradientTopAnimation;

  Color _dominantColor = Colors.deepPurple;
  Color _previousColor = Colors.deepPurple;

  bool _showLyrics = false;
  int _lastLyricIndex = -1;
  final ScrollController _lyricsScrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    _rotationController = AnimationController(
      duration: const Duration(seconds: 10),
      vsync: this,
    );

    _colorController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );

    _gradientTopAnimation =
        ColorTween(begin: Colors.deepPurple, end: Colors.deepPurple).animate(
          CurvedAnimation(parent: _colorController, curve: Curves.easeInOut),
        );

    _playingSubscription = audioService.player.playingStream.listen((playing) {
      if (!mounted) return;
      if (playing) {
        _rotationController.repeat();
      } else {
        _rotationController.stop();
      }
    });

    _indexSubscription = audioService.player.currentIndexStream.listen((i) {
      if (!mounted) return;
      if (i != null && i < audioService.musics.length) {
        _onSongChanged(audioService.musics[i]);
      }
    });
    audioService.queueRevision.addListener(_onQueueChanged);

    _positionSubscription = audioService.player.positionStream.listen((pos) {
      if (!mounted || !_showLyrics) return;
      final lyrics = audioService.currentSong?.lyrics;
      if (lyrics == null || lyrics.isEmpty) return;
      final idx = _currentLyricIndex(pos, lyrics);
      if (idx != _lastLyricIndex) {
        _lastLyricIndex = idx;
        setState(() {});
        _scrollToLyric(idx);
      }
    });

    if (audioService.musics.isNotEmpty) {
      _extractColor(audioService.currentSong);
    }
  }

  void _onQueueChanged() {
    if (mounted) _onSongChanged(audioService.currentSong);
  }

  void _onSongChanged(Song? song) {
    _lastLyricIndex = -1;
    _showLyrics = false;
    setState(() {});
    _extractColor(song);
  }

  int _currentLyricIndex(Duration position, List<LrcLine> lyrics) {
    int lo = 0, hi = lyrics.length - 1, result = -1;
    while (lo <= hi) {
      final mid = (lo + hi) ~/ 2;
      if (lyrics[mid].timestamp <= position) {
        result = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return result;
  }

  void _scrollToLyric(int index) {
    if (!_lyricsScrollController.hasClients || index < 0) return;
    const itemHeight = 40.0;
    const viewHeight = 200.0;
    final targetOffset =
        (index * itemHeight - (viewHeight / 2 - itemHeight / 2)).clamp(
          0.0,
          _lyricsScrollController.position.maxScrollExtent,
        );
    _lyricsScrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Future<void> _extractColor(Song? song) async {
    if (song?.picture == null) {
      _animateTo(Colors.deepPurple);
      return;
    }
    try {
      final bytes = song!.picture!.bytes;
      if (bytes.length < 4) {
        _animateTo(Colors.deepPurple);
        return;
      }
      final palette = await PaletteGenerator.fromImageProvider(
        MemoryImage(bytes),
        maximumColorCount: 8,
      );
      final color =
          palette.dominantColor?.color ??
          palette.vibrantColor?.color ??
          Colors.deepPurple;
      _animateTo(color);
    } catch (_) {
      _animateTo(Colors.deepPurple);
    }
  }

  void _animateTo(Color target) {
    if (!mounted) return;
    _previousColor = _dominantColor;
    _dominantColor = target;
    _gradientTopAnimation =
        ColorTween(begin: _previousColor, end: _dominantColor).animate(
          CurvedAnimation(parent: _colorController, curve: Curves.easeInOut),
        );
    _colorController.forward(from: 0);
    setState(() {});
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _colorController.dispose();
    _lyricsScrollController.dispose();
    audioService.queueRevision.removeListener(_onQueueChanged);
    _indexSubscription?.cancel();
    _playingSubscription?.cancel();
    _positionSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text("Lecture en cours"),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.equalizer, color: Colors.white70),
            tooltip: "Égaliseur",
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EqualizerPage()),
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _gradientTopAnimation,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _gradientTopAnimation.value ?? _dominantColor,
                  Colors.black87,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: audioService.isRestoring,
              builder: (context, restoring, _) {
                if (restoring) {
                  return const Center(child: CircularProgressIndicator());
                }
                return audioService.musics.isEmpty
                    ? _buildEmptyState(context)
                    : _buildPlayer(context, audioService.currentSong);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.music_off,
            size: 80,
            color: Colors.white.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 20),
          const Text(
            "Aucune musique chargée",
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Allez dans la Playlist pour charger un dossier",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 30),
          ElevatedButton.icon(
            onPressed: widget.onGoToPlaylist,
            icon: const Icon(Icons.queue_music),
            label: const Text("Aller à la Playlist"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purpleAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _albumPlaceholder(double size) => Container(
    width: size,
    height: size,
    color: Colors.white12,
    child: Icon(Icons.music_note, size: size * 0.4, color: Colors.white54),
  );

  Widget _buildAlbumArt(song) {
    return RotationTransition(
      turns: _rotationController,
      child: ClipOval(
        child: (song?.picture != null)
            ? Image.memory(
                song!.picture!.bytes,
                width: 200,
                height: 200,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _albumPlaceholder(200),
              )
            : _albumPlaceholder(200),
      ),
    );
  }

  Widget _buildLyricsView(List<LrcLine> lyrics) {
    return SizedBox(
      width: 200,
      height: 200,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: Colors.black38,
          child: ListView.builder(
            controller: _lyricsScrollController,
            itemCount: lyrics.length,
            itemBuilder: (_, i) {
              final isCurrent = i == _lastLyricIndex;
              return Container(
                height: 40,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  lyrics[i].text,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isCurrent ? Colors.white : Colors.white38,
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                    fontSize: isCurrent ? 15 : 13,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPlayer(BuildContext context, song) {
    final hasLyrics = song?.lyrics != null && (song!.lyrics as List).isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: hasLyrics
                ? () {
                    final wasShowing = _showLyrics;
                    setState(() => _showLyrics = !_showLyrics);
                    if (!wasShowing) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _scrollToLyric(_lastLyricIndex),
                      );
                    }
                  }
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
              duration: const Duration(milliseconds: 300),
              child: _showLyrics && hasLyrics
                  ? _buildLyricsView(song!.lyrics!)
                  : _buildAlbumArt(song),
            ),
          ),
          const SizedBox(height: 6),
          if (hasLyrics)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _showLyrics ? Icons.image : Icons.lyrics_outlined,
                  size: 14,
                  color: Colors.white38,
                ),
                const SizedBox(width: 4),
                Text(
                  _showLyrics
                      ? "Taper pour voir la pochette"
                      : "Taper pour voir les paroles",
                  style: const TextStyle(fontSize: 11, color: Colors.white38),
                ),
              ],
            )
          else
            const SizedBox(height: 0),
          const SizedBox(height: 16),
          Text(
            song?.title ?? 'Titre inconnu',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            song?.artist ?? 'Artiste inconnu',
            style: TextStyle(
              fontSize: 15,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 20),
          ProgressBar(),
          const SizedBox(height: 16),
          PlayerControls(),
          const SizedBox(height: 8),
          ShuffleRepeatWidget(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [SpeedControlWidget(), SleepTimerWidget()],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
