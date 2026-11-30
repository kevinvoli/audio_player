import 'package:flutter/material.dart';
import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:audio_player/utils/playback_logic.dart';

/// Seul abonné à `positionStream` : slider, marqueurs A-B et temps.
class ProgressBar extends StatefulWidget {
  const ProgressBar({super.key});

  @override
  State<ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<ProgressBar> {
  static const _overlayRadius = 14.0;
  static const _markerWidth = 2.0;

  final _audioService = PlayerService();
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final player = _audioService.player;
    final abLoop = _audioService.abLoop;
    final scheme = Theme.of(context).colorScheme;
    final loopColors = PlayerColors.of(context);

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
                    clipBehavior: Clip.none,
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
                          activeColor: scheme.primary,
                          inactiveColor: scheme.onSurface.withValues(
                            alpha: 0.3,
                          ),
                          value: displayed.clamp(0.0, bounds.max),
                          max: bounds.max,
                          semanticFormatterCallback: (v) => durationSemantics(
                            Duration(milliseconds: v.round()),
                            duration ?? Duration.zero,
                          ),
                          onChanged: canSeek
                              ? (v) => setState(() => _dragValue = v)
                              : null,
                          onChangeEnd: canSeek ? _seekTo : null,
                        ),
                      ),

                      // --- INDICATEURS DE LOOP A / B ---
                      if (canSeek && loop != null)
                        _marker(
                          markerLeft(loop.start),
                          loopColors.loopStart,
                          'A',
                        ),
                      if (canSeek && end != null)
                        _marker(markerLeft(end), loopColors.loopEnd, 'B'),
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
                  formatDuration(Duration(milliseconds: displayed.round())),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                Text(
                  formatDuration(duration ?? Duration.zero),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _marker(double left, Color color, String label) => Positioned(
    left: left,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(width: _markerWidth, height: 18, color: color),
        Positioned(
          top: -16,
          child: ExcludeSemantics(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                height: 1,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _seekTo(double milliseconds) async {
    await _audioService.seek(Duration(milliseconds: milliseconds.round()));
    if (mounted) setState(() => _dragValue = null);
  }
}
