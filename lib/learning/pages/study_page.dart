import 'dart:async';

import 'package:audio_player/learning/bridge/learning_player_bridge.dart';
import 'package:audio_player/learning/learning_services.dart';
import 'package:audio_player/learning/models/segment.dart';
import 'package:audio_player/learning/services/segment_builder.dart';
import 'package:audio_player/learning/services/segment_offset.dart';
import 'package:audio_player/learning/services/study_controller.dart';
import 'package:audio_player/learning/widgets/study_settings_sheet.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/widget/common/empty_state.dart';
import 'package:flutter/material.dart';

/// Étude phrase par phrase du morceau courant du lecteur.
class StudyPage extends StatefulWidget {
  const StudyPage({super.key});

  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  final LearningPlayerBridge _bridge = LearningServices().playerBridge;
  final ValueNotifier<StudyController?> _controller = ValueNotifier(null);
  final ValueNotifier<Duration> _offset = ValueNotifier(Duration.zero);
  late final double _initialSpeed;
  late final ValueNotifier<double> _speed;
  StreamSubscription<Song?>? _songSub;
  Song? _song;
  Song? _target;
  List<Segment> _baseSegments = const [];
  Duration? _total;
  bool _speedChanged = false;
  int _lastIndex = -1;
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    _initialSpeed = _bridge.speed;
    _speed = ValueNotifier(_initialSpeed);
    _song = _target = _bridge.currentSong;
    _songSub = _bridge.currentSongStream.listen(_onSong);
    unawaited(_open(_song, autoStart: true));
  }

  @override
  void dispose() {
    _loadId++;
    unawaited(_songSub?.cancel());
    final study = _controller.value;
    study?.currentIndex.removeListener(_rememberIndex);
    study?.dispose();
    if (_speedChanged) unawaited(_bridge.setSpeed(_initialSpeed));
    _controller.dispose();
    _offset.dispose();
    _speed.dispose();
    super.dispose();
  }

  void _onSong(Song? song) {
    // Comparé au dernier morceau demandé, pas à celui affiché : un retour à A
    // pendant l'ouverture de B doit relancer l'ouverture de A.
    if (song?.path == _target?.path) return;
    _target = song;
    _lastIndex = -1;
    unawaited(_open(song, autoStart: false));
  }

  Future<void> _open(Song? song, {required bool autoStart}) async {
    final id = ++_loadId;
    final saved = song == null
        ? Duration.zero
        : await SegmentOffsetStore.read(song.path);
    if (!mounted || id != _loadId) return;
    final lyrics = song?.lyrics;
    final durationMs = song?.durationMs;
    _total = durationMs != null && durationMs > 0
        ? Duration(milliseconds: durationMs)
        : _bridge.duration;
    _baseSegments = lyrics == null
        ? const []
        : SegmentBuilder.fromLrc(lyrics, total: _total).segments;
    _offset.value = saved;
    setState(() => _song = song);
    _install(start: autoStart);
  }

  void _install({bool start = false, int? fromIndex}) {
    final previous = _controller.value;
    previous?.currentIndex.removeListener(_rememberIndex);
    previous?.stop();
    final next = StudyController(
      _bridge,
      applySegmentOffset(_baseSegments, _offset.value, total: _total),
    );
    final mode = previous?.mode.value;
    if (mode != null) next.setMode(mode);
    next.currentIndex.addListener(_rememberIndex);
    _controller.value = next;
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
    if (start) unawaited(next.start(fromIndex: fromIndex));
  }

  void _rememberIndex() {
    final index = _controller.value?.currentIndex.value ?? -1;
    if (index >= 0) _lastIndex = index;
  }

  void _resume(StudyController study) {
    unawaited(study.start(fromIndex: _lastIndex >= 0 ? _lastIndex : null));
  }

  void _select(StudyController study, int index) {
    if (study.active.value) {
      unawaited(study.goTo(index));
    } else {
      unawaited(study.start(fromIndex: index));
    }
  }

  void _setSpeed(double value) {
    _speedChanged = true;
    _speed.value = value;
    unawaited(_bridge.setSpeed(value));
  }

  void _setOffset(Duration value) {
    final song = _song;
    final study = _controller.value;
    if (song == null || study == null) return;
    final clamped = clampSegmentOffset(value);
    if (clamped == _offset.value) return;
    final wasActive = study.active.value;
    final index = study.currentIndex.value;
    _offset.value = clamped;
    _install(start: wasActive, fromIndex: index >= 0 ? index : null);
    unawaited(SegmentOffsetStore.write(song.path, clamped));
  }

  void _openSettings() {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => StudySettingsSheet(
          controller: _controller,
          speed: _speed,
          offset: _offset,
          onSpeedSelected: _setSpeed,
          onOffsetChanged: _setOffset,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_song?.displayTitle ?? 'Étude'),
        actions: [
          ValueListenableBuilder<StudyController?>(
            valueListenable: _controller,
            builder: (context, study, _) =>
                study == null || study.segments.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: "Réglages de l'étude",
                    icon: const Icon(Icons.tune),
                    onPressed: _openSettings,
                  ),
          ),
        ],
      ),
      body: ValueListenableBuilder<StudyController?>(
        valueListenable: _controller,
        builder: (context, study, _) {
          if (study == null) return const SizedBox.shrink();
          if (_song == null) return const _NoSong();
          if (study.segments.isEmpty) return const _NoSegments();
          return Column(
            children: [
              Expanded(
                child: _SegmentList(
                  key: ObjectKey(study),
                  controller: study,
                  onSelect: (index) => _select(study, index),
                ),
              ),
              _Footer(
                controller: study,
                bridge: _bridge,
                onResume: () => _resume(study),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NoSong extends StatelessWidget {
  const _NoSong();

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.music_off_outlined,
      title: 'Aucun morceau en cours',
      subtitle: "Lancez un morceau depuis l'onglet Apprendre pour l'étudier.",
    );
  }
}

class _NoSegments extends StatelessWidget {
  const _NoSegments();

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.lyrics_outlined,
      title: 'Pas de paroles synchronisées',
      subtitle:
          "Ce morceau n'a pas de paroles .lrc exploitables. Le marquage "
          'manuel des phrases sera bientôt disponible. Sur Android 11 et '
          'plus, un fichier .lrc peut ne pas être lu par le lecteur.',
    );
  }
}

class _SegmentList extends StatefulWidget {
  const _SegmentList({
    super.key,
    required this.controller,
    required this.onSelect,
  });

  final StudyController controller;
  final ValueChanged<int> onSelect;

  @override
  State<_SegmentList> createState() => _SegmentListState();
}

class _SegmentListState extends State<_SegmentList> {
  final ScrollController _scroll = ScrollController();
  late final List<GlobalKey> _keys = List.generate(
    widget.controller.segments.length,
    (_) => GlobalKey(),
  );
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    widget.controller.currentIndex.addListener(_onIndex);
    _onIndex();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    widget.controller.currentIndex.removeListener(_onIndex);
    _scroll.dispose();
    super.dispose();
  }

  void _onIndex() {
    final index = widget.controller.currentIndex.value;
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(index));
  }

  void _reveal(int index) {
    if (!mounted || index >= _keys.length) return;
    final target = _keys[index].currentContext;
    if (target == null) return;
    unawaited(
      Scrollable.ensureVisible(
        target,
        alignment: 0.4,
        duration: _disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final segments = widget.controller.segments;
    return ValueListenableBuilder<int>(
      valueListenable: widget.controller.currentIndex,
      builder: (context, current, _) => SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < segments.length; i++)
              _SegmentTile(
                key: _keys[i],
                text: segments[i].text,
                current: i == current,
                onTap: () => widget.onSelect(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _SegmentTile extends StatelessWidget {
  const _SegmentTile({
    super.key,
    required this.text,
    required this.current,
    required this.onTap,
  });

  final String text;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: current,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: current ? scheme.secondaryContainer : null,
            border: Border(
              left: BorderSide(
                width: 4,
                color: current ? scheme.primary : Colors.transparent,
              ),
            ),
          ),
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            style: TextStyle(
              color: current
                  ? scheme.onSecondaryContainer
                  : scheme.onSurfaceVariant,
              fontWeight: current ? FontWeight.bold : FontWeight.normal,
              fontSize: current ? 18 : 16,
            ),
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.controller,
    required this.bridge,
    required this.onResume,
  });

  final StudyController controller;
  final LearningPlayerBridge bridge;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ValueListenableBuilder<bool>(
        valueListenable: controller.active,
        builder: (context, active, _) => active
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Status(controller: controller),
                  _Commands(controller: controller, bridge: bridge),
                ],
              )
            : _Stopped(onResume: onResume),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.controller});

  final StudyController controller;

  @override
  Widget build(BuildContext context) {
    final segments = controller.segments;
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.currentIndex,
        controller.repetition,
        controller.mode,
      ]),
      builder: (context, _) {
        final index = controller.currentIndex.value;
        final mode = controller.mode.value;
        final repeating = mode.pacing == StudyPacing.repeat && index >= 0;
        final count = mode.repeatCount;
        final pass = controller.repetition.value;
        final style = Theme.of(context).textTheme.bodyMedium;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            children: [
              Semantics(
                container: true,
                liveRegion: true,
                excludeSemantics: true,
                label: index < 0
                    ? 'Étude en cours'
                    : 'Phrase ${index + 1} sur ${segments.length} : '
                          '${segments[index].text}',
                child: Text(
                  index < 0
                      ? 'Étude en cours'
                      : 'Phrase ${index + 1}/${segments.length}',
                  style: style,
                ),
              ),
              if (repeating)
                Semantics(
                  container: true,
                  excludeSemantics: true,
                  label: count == null
                      ? 'Passage $pass, répétition sans fin'
                      : 'Passage $pass sur $count',
                  child: Text('Passage $pass/${count ?? '∞'}', style: style),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Commands extends StatelessWidget {
  const _Commands({required this.controller, required this.bridge});

  final StudyController controller;
  final LearningPlayerBridge bridge;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Phrase précédente',
          iconSize: 32,
          icon: const Icon(Icons.skip_previous),
          onPressed: () => unawaited(controller.previous()),
        ),
        IconButton(
          tooltip: 'Rejouer la phrase',
          iconSize: 32,
          icon: const Icon(Icons.replay),
          onPressed: () => unawaited(controller.replay()),
        ),
        StreamBuilder<bool>(
          stream: bridge.playingStream,
          initialData: bridge.playing,
          builder: (context, snapshot) {
            final playing = snapshot.data ?? false;
            return IconButton.filled(
              tooltip: playing ? 'Pause' : 'Lecture',
              iconSize: 32,
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              onPressed: () =>
                  unawaited(playing ? bridge.pause() : bridge.play()),
            );
          },
        ),
        IconButton(
          tooltip: 'Phrase suivante',
          iconSize: 32,
          icon: const Icon(Icons.skip_next),
          onPressed: () => unawaited(controller.next()),
        ),
      ],
    );
  }
}

class _Stopped extends StatelessWidget {
  const _Stopped({required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              'Étude arrêtée',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: onResume,
            icon: const Icon(Icons.play_arrow),
            label: const Text("Reprendre l'étude"),
          ),
        ],
      ),
    );
  }
}
