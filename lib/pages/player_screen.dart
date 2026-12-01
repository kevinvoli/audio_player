import 'dart:async';
import 'dart:math' as math;

import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/favorites_service.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/common/current_artwork_hero.dart';
import 'package:audio_player/widget/player/artwork_scrim.dart';
import 'package:audio_player/widget/player/dominant_color_background.dart';
import 'package:audio_player/widget/player/dominant_color_controller.dart';
import 'package:audio_player/widget/player/favorite_button.dart';
import 'package:audio_player/widget/player/lyrics_toggle_button.dart';
import 'package:audio_player/widget/player/lyrics_view.dart';
import 'package:audio_player/widget/player/player_close_gesture.dart';
import 'package:audio_player/widget/player/player_header.dart';
import 'package:audio_player/widget/player/queue_button.dart';
import 'package:audio_player/widget/player/track_info.dart';
import 'package:audio_player/widget/player_controls.dart';
import 'package:audio_player/widget/playback_options_sheet.dart';
import 'package:audio_player/widget/progress_bar_widget.dart';
import 'package:audio_player/widget/queue_sheet.dart';
import 'package:audio_player/widget/shuffle_repeat_widget.dart';
import 'package:flutter/material.dart';

/// Lecteur plein écran, ouvert par `PlayerRoute`.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  static const _artworkRadius = 24.0;
  static const _pagePadding = 16.0;
  static const _artworkHeightShare = 0.45;
  static const _landscapeArtworkShare = 0.4;
  static const _swipeVelocity = 300.0;

  final audioService = PlayerService();
  final _dominantColor = DominantColorController();
  late final StreamSubscription<int?> _indexSub;

  Song? _song;
  bool _showLyrics = false;

  @override
  void initState() {
    super.initState();
    FavoritesService.preload();
    _song = audioService.currentSong;
    unawaited(_dominantColor.updateFor(_song));
    _indexSub = audioService.stableIndexStream.listen((_) => _syncSong());
    audioService.queue.addListener(_syncSong);
  }

  @override
  void dispose() {
    audioService.queue.removeListener(_syncSong);
    unawaited(_indexSub.cancel());
    _dominantColor.dispose();
    super.dispose();
  }

  void _syncSong() {
    if (!mounted) return;
    if (audioService.queue.value.isEmpty && !audioService.isRestoring.value) {
      _close();
      return;
    }
    final song = audioService.currentSong;
    if (identical(song, _song)) return;
    setState(() {
      _song = song;
      _showLyrics = false;
    });
    unawaited(_dominantColor.updateFor(song));
  }

  // Retire cette route précisément : un `pop` fermerait l'écran qui la
  // recouvre (égaliseur) ou celui situé dessous si elle se ferme déjà.
  void _close() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  // Le contexte de l'état est au-dessus de `ArtworkForeground` : la feuille
  // garde le thème de l'application.
  void _openOptions() => showPlaybackOptionsSheet(context);

  void _openQueue() => unawaited(showQueueSheet(context));

  void _toggleLyrics() => setState(() => _showLyrics = !_showLyrics);

  void _onArtworkSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -_swipeVelocity) {
      unawaited(audioService.seekToNext());
    } else if (velocity > _swipeVelocity) {
      unawaited(audioService.seekToPrevious());
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<Color?>(
      valueListenable: _dominantColor,
      builder: (context, dominant, _) => Scaffold(
        backgroundColor: scheme.surface,
        body: DominantColorBackground(
          controller: _dominantColor,
          child: ArtworkForeground(
            dominantColor: dominant,
            child: SafeArea(
              child: ListenableBuilder(
                listenable: audioService.queueState,
                builder: (context, _) {
                  if (audioService.isRestoring.value) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final song = _song;
                  if (song == null) return const SizedBox.shrink();
                  return LayoutBuilder(
                    builder: (context, box) => box.maxWidth > box.maxHeight
                        ? _landscape(song, box)
                        : _portrait(song, box),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => PlayerCloseGesture(
    child: PlayerHeader(onClose: _close, onOpenOptions: _openOptions),
  );

  Widget _portrait(Song song, BoxConstraints box) {
    return Column(
      children: [
        _header(),
        Expanded(
          child: LayoutBuilder(
            builder: (context, area) {
              final side = math.max(
                0.0,
                math.min(
                  area.maxWidth - 3 * _pagePadding,
                  area.maxHeight * _artworkHeightShare,
                ),
              );
              return SingleChildScrollView(
                padding: const EdgeInsets.all(_pagePadding),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0.0, area.maxHeight - 2 * _pagePadding),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: _artwork(song, side)),
                      const SizedBox(height: _pagePadding),
                      _details(song),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _landscape(Song song, BoxConstraints box) {
    final side = math.max(
      0.0,
      math.min(
        box.maxWidth * _landscapeArtworkShare - _pagePadding,
        box.maxHeight - 2 * _pagePadding,
      ),
    );
    return Row(
      children: [
        SizedBox(
          width: box.maxWidth * _landscapeArtworkShare,
          child: Center(child: _artwork(song, side)),
        ),
        Expanded(
          child: Column(
            children: [
              _header(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(_pagePadding),
                  child: _details(song),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _artwork(Song song, double side) {
    final lyrics = song.lyrics;
    final hasLyrics = lyrics != null && lyrics.isNotEmpty;
    final showLyrics = _showLyrics && hasLyrics;
    return PlayerCloseGesture(
      enabled: !showLyrics,
      child: GestureDetector(
        // Le bouton « Paroles » remplace ce geste pour les lecteurs d'écran ;
        // le balayage n'a pas d'équivalent sémantique.
        excludeFromSemantics: true,
        onTap: hasLyrics ? _toggleLyrics : null,
        onHorizontalDragEnd: _onArtworkSwipe,
        child: CurrentArtworkHero(
          song: song,
          size: side,
          radius: _artworkRadius,
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            child: showLyrics
                ? LyricsView(
                    lyrics: lyrics,
                    positionStream: audioService.player.positionStream,
                    size: side,
                  )
                : ArtworkThumbnail(
                    song: song,
                    size: side,
                    radius: _artworkRadius,
                    semanticLabel: 'Pochette : ${song.displayTitle}',
                  ),
          ),
        ),
      ),
    );
  }

  Widget _details(Song song) {
    final hasLyrics = song.lyrics?.isNotEmpty ?? false;
    return ArtworkScrim(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const SizedBox(width: kMinInteractiveDimension),
                Expanded(child: TrackInfo(song: song)),
                FavoriteButton(song: song),
              ],
            ),
            const SizedBox(height: 16),
            const ProgressBar(),
            const SizedBox(height: 8),
            const PlayerControls(
              size: PlayerControlsSize.large,
              leading: ShuffleButton(),
              trailing: RepeatButton(),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                QueueButton(onPressed: _openQueue),
                if (hasLyrics)
                  LyricsToggleButton(
                    showing: _showLyrics,
                    onPressed: _toggleLyrics,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
