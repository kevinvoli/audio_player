import 'package:flutter/material.dart';
import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/services/audio_service.dart';
import 'package:audio_player/utils/playback_logic.dart';

class ProgressBar extends StatefulWidget {
  final audioService = AudioService();

  ProgressBar({super.key});

  @override
  State<ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<ProgressBar> {
  static const _overlayRadius = 14.0;
  static const _markerWidth = 2.0;

  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final player = widget.audioService.player;
    final abLoop = widget.audioService.abLoop;

    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final duration = player.duration;
        final bounds = sliderBounds(position, duration);
        final canSeek = duration != null && duration > Duration.zero;
        if (!canSeek && _dragValue != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _dragValue != null) {
              setState(() => _dragValue = null);
            }
          });
        }
        final displayed = canSeek ? (_dragValue ?? bounds.value) : bounds.value;

        return Column(
          children: [
            // --- BARRE PRINCIPALE ---
            ValueListenableBuilder<AbLoop?>(
              valueListenable: abLoop.loop,
              builder: (context, loop, _) => LayoutBuilder(
                builder: (context, constraints) {
                  final trackWidth = constraints.maxWidth - 2 * _overlayRadius;
                  double markerLeft(Duration mark) =>
                      _overlayRadius +
                      trackWidth *
                          (mark.inMilliseconds / bounds.max).clamp(0.0, 1.0) -
                      _markerWidth / 2;
                  final end = loop?.end;

                  return Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      SliderTheme(
                        data: SliderThemeData(
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 8,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: _overlayRadius,
                          ),
                          trackHeight: 4,
                        ),
                        child: Slider(
                          activeColor: Colors.purpleAccent,
                          inactiveColor: Colors.white24,
                          value: displayed.clamp(0.0, bounds.max),
                          max: bounds.max,
                          onChanged: canSeek
                              ? (v) => setState(() => _dragValue = v)
                              : null,
                          onChangeEnd: canSeek ? _seekTo : null,
                        ),
                      ),

                      // --- INDICATEURS DE LOOP A / B ---
                      if (canSeek && loop != null)
                        _marker(markerLeft(loop.start), Colors.greenAccent),
                      if (canSeek && end != null)
                        _marker(markerLeft(end), Colors.redAccent),
                    ],
                  );
                },
              ),
            ),

            // --- TEMPS ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatTime(Duration(milliseconds: displayed.round())),
                  style: const TextStyle(color: Colors.white70),
                ),
                Text(
                  _formatTime(duration ?? Duration.zero),
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
            // --- BOUTONS LOOP ---
            loopButton(position),
          ],
        );
      },
    );
  }

  Widget _marker(double left, Color color) => Positioned(
    left: left,
    child: Container(width: _markerWidth, height: 18, color: color),
  );

  Future<void> _seekTo(double milliseconds) async {
    await widget.audioService.player.seek(
      Duration(milliseconds: milliseconds.round()),
    );
    if (mounted) setState(() => _dragValue = null);
  }

  String _formatTime(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(d.inMinutes.remainder(60))}:${twoDigits(d.inSeconds.remainder(60))}';
  }

  Widget loopButton(Duration position) {
    final abLoop = widget.audioService.abLoop;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () => abLoop.setStart(position),
          icon: Icon(
            Icons.playlist_add_check_circle,
            color: Colors.greenAccent,
          ),
        ),
        const SizedBox(width: 10),
        IconButton(
          onPressed: () => abLoop.setEnd(position),
          icon: Icon(Icons.playlist_add_circle, color: Colors.redAccent),
        ),
        const SizedBox(width: 10),
        IconButton(
          onPressed: abLoop.clear,
          icon: Icon(Icons.restart_alt, color: Colors.grey),
        ),
      ],
    );
  }
}
