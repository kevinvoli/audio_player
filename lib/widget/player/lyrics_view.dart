import 'dart:async';

import 'package:audio_player/theme/artwork_contrast.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:flutter/material.dart';

/// Index de la dernière ligne dont le timestamp est <= [position], ou -1.
int lyricIndexAt(Duration position, List<LrcLine> lyrics) {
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

class LyricsHint extends StatelessWidget {
  final bool showingLyrics;

  const LyricsHint({super.key, required this.showingLyrics});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ExcludeSemantics(
          child: Icon(
            showingLyrics ? Icons.image : Icons.lyrics_outlined,
            size: 14,
            color: color,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          showingLyrics
              ? "Taper pour voir la pochette"
              : "Taper pour voir les paroles",
          style: TextStyle(fontSize: 12, color: color),
        ),
      ],
    );
  }
}

class LyricsView extends StatefulWidget {
  final List<LrcLine> lyrics;
  final Stream<Duration> positionStream;

  const LyricsView({
    super.key,
    required this.lyrics,
    required this.positionStream,
  });

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  static const _itemHeight = 40.0;
  static const _viewHeight = 200.0;

  final ScrollController _scroll = ScrollController();
  late final StreamSubscription<Duration> _sub;
  int _current = -1;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _sub = widget.positionStream.listen(_onPosition);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _sub.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _onPosition(Duration position) {
    final index = lyricIndexAt(position, widget.lyrics);
    if (index == _current) return;
    setState(() => _current = index);
    _scrollTo(index);
  }

  void _scrollTo(int index) {
    if (!_scroll.hasClients || index < 0) return;
    final target = (index * _itemHeight - (_viewHeight - _itemHeight) / 2)
        .clamp(0.0, _scroll.position.maxScrollExtent);
    if (_disableAnimations) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lyrics = widget.lyrics;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: _viewHeight,
      height: _viewHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: artworkScrimColor(scheme),
          child: ListView.builder(
            controller: _scroll,
            itemCount: lyrics.length,
            itemBuilder: (_, i) {
              final isCurrent = i == _current;
              return Container(
                height: _itemHeight,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  lyrics[i].text,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isCurrent
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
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
}
