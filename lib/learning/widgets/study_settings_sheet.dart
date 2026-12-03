import 'package:audio_player/learning/services/segment_offset.dart';
import 'package:audio_player/learning/services/study_controller.dart';
import 'package:audio_player/learning/study_speeds.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:audio_player/widget/playback_options/options_section.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// « +150 ms », « −50 ms » ou « 0 ms ».
String formatSegmentOffset(Duration offset) {
  final ms = offset.inMilliseconds;
  if (ms == 0) return '0 ms';
  return '${ms > 0 ? '+' : '−'}${ms.abs()} ms';
}

String _pacingLabel(StudyPacing pacing) => switch (pacing) {
  StudyPacing.continuous => 'Continu',
  StudyPacing.pauseEachSegment => 'Pause après chaque phrase',
  StudyPacing.repeat => 'Répéter',
};

String _repeatLabel(int? count) => switch (count) {
  null => 'Sans fin',
  1 => '1 passage',
  final n => '$n passages',
};

String _gapLabel(RecallGap gap) => switch (gap) {
  RecallGap.none => 'Aucun',
  RecallGap.segment => 'Durée de la phrase',
  RecallGap.segmentAndHalf => 'Durée de la phrase ×1,5',
};

/// Réglages de l'écran Étude : mode, passages, silence de reprise, vitesse et
/// décalage des paroles.
class StudySettingsSheet extends StatelessWidget {
  const StudySettingsSheet({
    super.key,
    required this.controller,
    required this.speed,
    required this.offset,
    required this.onSpeedSelected,
    required this.onOffsetChanged,
  });

  final ValueListenable<StudyController?> controller;
  final ValueListenable<double> speed;
  final ValueListenable<Duration> offset;
  final ValueChanged<double> onSpeedSelected;
  final ValueChanged<Duration> onOffsetChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<StudyController?>(
      valueListenable: controller,
      builder: (context, study, _) {
        if (study == null) return const SizedBox.shrink();
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ValueListenableBuilder<StudyMode>(
                valueListenable: study.mode,
                builder: (context, mode, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _modeSection(study, mode),
                    if (mode.pacing == StudyPacing.repeat)
                      _repeatSection(study, mode),
                    _gapSection(study, mode),
                  ],
                ),
              ),
              _speedSection(),
              _offsetSection(context),
            ],
          ),
        );
      },
    );
  }

  Widget _modeSection(StudyController study, StudyMode mode) => OptionsSection(
    title: "Mode d'étude",
    child: Wrap(
      spacing: 8,
      children: [
        for (final pacing in StudyPacing.values)
          ChoiceChip(
            label: Text(_pacingLabel(pacing)),
            selected: mode.pacing == pacing,
            onSelected: (_) => study.setMode(mode.copyWith(pacing: pacing)),
          ),
      ],
    ),
  );

  Widget _repeatSection(StudyController study, StudyMode mode) =>
      OptionsSection(
        title: 'Nombre de passages par phrase',
        child: Wrap(
          spacing: 8,
          children: [
            for (final count in StudyMode.repeatChoices)
              ChoiceChip(
                label: Text(_repeatLabel(count)),
                selected: mode.repeatCount == count,
                onSelected: (_) =>
                    study.setMode(mode.copyWith(repeatCount: count)),
              ),
          ],
        ),
      );

  Widget _gapSection(StudyController study, StudyMode mode) => OptionsSection(
    title: 'Silence de reprise',
    child: Wrap(
      spacing: 8,
      children: [
        for (final gap in RecallGap.values)
          ChoiceChip(
            label: Text(_gapLabel(gap)),
            selected: mode.recallGap == gap,
            onSelected: (_) => study.setMode(mode.copyWith(recallGap: gap)),
          ),
      ],
    ),
  );

  Widget _speedSection() => OptionsSection(
    title: "Vitesse d'étude",
    child: ValueListenableBuilder<double>(
      valueListenable: speed,
      builder: (context, current, _) => Wrap(
        spacing: 8,
        children: [
          for (final value in studySpeeds)
            ChoiceChip(
              label: Text(formatSpeed(value)),
              selected: (value - current).abs() < 0.01,
              onSelected: (_) => onSpeedSelected(value),
            ),
        ],
      ),
    ),
  );

  Widget _offsetSection(BuildContext context) => OptionsSection(
    title: 'Décalage des paroles',
    child: ValueListenableBuilder<Duration>(
      valueListenable: offset,
      builder: (context, current, _) {
        final max = maxSegmentOffset;
        final step = segmentOffsetStep;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                IconButton.outlined(
                  tooltip: 'Décalage −${step.inMilliseconds} ms',
                  icon: const Icon(Icons.remove),
                  onPressed: current > -max
                      ? () => onOffsetChanged(current - step)
                      : null,
                ),
                Semantics(
                  liveRegion: true,
                  child: SizedBox(
                    width: 88,
                    child: Text(
                      formatSegmentOffset(current),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Décalage +${step.inMilliseconds} ms',
                  icon: const Icon(Icons.add),
                  onPressed: current < max
                      ? () => onOffsetChanged(current + step)
                      : null,
                ),
                TextButton(
                  onPressed: current == Duration.zero
                      ? null
                      : () => onOffsetChanged(Duration.zero),
                  child: const Text('Remise à zéro'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Valeur positive : les phrases commencent plus tard '
              '(± ${max.inMilliseconds} ms, par morceau).',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      },
    ),
  );
}
