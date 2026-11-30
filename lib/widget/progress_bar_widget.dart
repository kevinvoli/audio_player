import 'package:flutter/material.dart';
import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:audio_player/utils/playback_logic.dart';
import 'package:audio_player/widget/common/player_icon_button.dart';

class ProgressBar extends StatelessWidget {
  final audioService = PlayerService();

  ProgressBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _PositionSlider(audioService: audioService),
        _LoopButtons(audioService: audioService),
      ],
    );
  }
}

/// Seul abonné à `positionStream` : slider, marqueurs A-B et temps.
class _PositionSlider extends StatefulWidget {
  final PlayerService audioService;

  const _PositionSlider({required this.audioService});

  @override
  State<_PositionSlider> createState() => _PositionSliderState();
}

class _PositionSliderState extends State<_PositionSlider> {
  static const _overlayRadius = 14.0;
  static const _markerWidth = 2.0;

  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final player = widget.audioService.player;
    final abLoop = widget.audioService.abLoop;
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
    await widget.audioService.seek(
      Duration(milliseconds: milliseconds.round()),
    );
    if (mounted) setState(() => _dragValue = null);
  }
}

/// Non abonnés à la position : elle est lue au moment de l'appui.
class _LoopButtons extends StatelessWidget {
  final PlayerService audioService;

  const _LoopButtons({required this.audioService});

  @override
  Widget build(BuildContext context) {
    final abLoop = audioService.abLoop;
    final player = audioService.player;
    final loopColors = PlayerColors.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        PlayerIconButton(
          icon: Icons.playlist_add_check_circle,
          tooltip: 'Point A',
          size: 24,
          color: loopColors.loopStart,
          onPressed: () => abLoop.setStart(player.position),
        ),
        const SizedBox(width: 10),
        PlayerIconButton(
          icon: Icons.playlist_add_circle,
          tooltip: 'Point B',
          size: 24,
          color: loopColors.loopEnd,
          onPressed: () => abLoop.setEnd(player.position),
        ),
        const SizedBox(width: 10),
        PlayerIconButton(
          icon: Icons.restart_alt,
          tooltip: 'Effacer la boucle',
          size: 24,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          onPressed: abLoop.clear,
        ),
      ],
    );
  }
}
