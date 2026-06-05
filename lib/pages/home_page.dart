import 'package:audio_player/widget/progress_bar_widget.dart';
import 'package:audio_player/widget/shuffle_repeat_widget.dart';
import 'package:audio_player/widget/speed_control_widget.dart';
import 'package:flutter/material.dart';
import 'package:audio_player/services/audio_service.dart';
import 'package:audio_player/widget/payer_controls.dart';
import 'package:palette_generator/palette_generator.dart';
import 'dart:async';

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
  late AnimationController _rotationController;
  late AnimationController _colorController;
  late Animation<Color?> _gradientTopAnimation;
  Color _dominantColor = Colors.deepPurple;
  Color _previousColor = Colors.deepPurple;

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

    _gradientTopAnimation = ColorTween(
      begin: Colors.deepPurple,
      end: Colors.deepPurple,
    ).animate(CurvedAnimation(parent: _colorController, curve: Curves.easeInOut));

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
        audioService.setCurrentIndex(i);
        setState(() {});
        _extractColor();
      }
    });

    // extraire la couleur du morceau déjà en cours (session restaurée)
    if (audioService.musics.isNotEmpty) {
      _extractColor();
    }
  }

  Future<void> _extractColor() async {
    final song = audioService.currentSong;
    if (song?.picture == null) {
      _animateTo(Colors.deepPurple);
      return;
    }
    try {
      final palette = await PaletteGenerator.fromImageProvider(
        MemoryImage(song!.picture!.bytes),
        maximumColorCount: 8,
      );
      final color = palette.dominantColor?.color ??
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
    _gradientTopAnimation = ColorTween(
      begin: _previousColor,
      end: _dominantColor,
    ).animate(CurvedAnimation(parent: _colorController, curve: Curves.easeInOut));
    _colorController.forward(from: 0);
    setState(() {});
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _colorController.dispose();
    _indexSubscription?.cancel();
    _playingSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final song = audioService.currentSong;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text("Lecture en cours"),
        centerTitle: true,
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
            child: audioService.musics.isEmpty
                ? _buildEmptyState(context)
                : _buildPlayer(context, song),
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
          Icon(Icons.music_off, size: 80, color: Colors.white.withValues(alpha: 0.3)),
          const SizedBox(height: 20),
          const Text(
            "Aucune musique chargée",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            "Allez dans la Playlist pour charger un dossier",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.6)),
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

  Widget _buildPlayer(BuildContext context, song) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RotationTransition(
            turns: _rotationController,
            child: CircleAvatar(
              radius: 100,
              backgroundImage: (song?.picture != null)
                  ? MemoryImage(song!.picture!.bytes)
                  : null,
              child: (song?.picture == null)
                  ? const Icon(Icons.music_note, size: 80, color: Colors.white54)
                  : null,
            ),
          ),
          const SizedBox(height: 30),
          Text(
            song?.title ?? 'Titre inconnu',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          Text(
            song?.artist ?? 'Artiste inconnu',
            style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 40),
          ProgressBar(),
          const SizedBox(height: 30),
          PlayerControls(),
          const SizedBox(height: 10),
          ShuffleRepeatWidget(),
          SpeedControlWidget(),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
