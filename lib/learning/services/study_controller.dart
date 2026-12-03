import 'dart:async';
import 'dart:math' as math;

import 'package:audio_player/learning/bridge/learning_player_bridge.dart';
import 'package:audio_player/learning/models/segment.dart';
import 'package:audio_player/learning/services/segment_builder.dart';
import 'package:audio_player/model/song.dart';
import 'package:flutter/foundation.dart';

enum StudyPacing { continuous, pauseEachSegment, repeat }

enum RecallGap {
  none(0),
  segment(1),
  segmentAndHalf(1.5);

  const RecallGap(this.factor);

  final double factor;
}

const Object _keep = Object();

class StudyMode {
  const StudyMode({
    this.pacing = StudyPacing.continuous,
    this.repeatCount = 2,
    this.recallGap = RecallGap.none,
  });

  final StudyPacing pacing;

  /// Nombre de passages par segment ; null pour une répétition sans fin.
  final int? repeatCount;
  final RecallGap recallGap;

  static const List<int?> repeatChoices = <int?>[1, 2, 3, null];

  /// [repeatCount] accepte explicitement null (répétition sans fin) ; omis, il
  /// reste inchangé.
  StudyMode copyWith({
    StudyPacing? pacing,
    Object? repeatCount = _keep,
    RecallGap? recallGap,
  }) => StudyMode(
    pacing: pacing ?? this.pacing,
    repeatCount: identical(repeatCount, _keep)
        ? this.repeatCount
        : repeatCount as int?,
    recallGap: recallGap ?? this.recallGap,
  );

  @override
  bool operator ==(Object other) =>
      other is StudyMode &&
      other.pacing == pacing &&
      other.repeatCount == repeatCount &&
      other.recallGap == recallGap;

  @override
  int get hashCode => Object.hash(pacing, repeatCount, recallGap);

  @override
  String toString() => 'StudyMode($pacing, x$repeatCount, $recallGap)';
}

class StudyController {
  StudyController(this._bridge, List<Segment> segments)
    : _segments = List.unmodifiable(segments);

  /// Marge de fin du dernier segment : sa fin coïncide souvent avec celle du
  /// morceau, que le lecteur peut quitter avant d'émettre une position >= end.
  static const Duration lastSegmentMargin = Duration(milliseconds: 300);

  /// Au-delà de ce retard sur la fin d'un segment, une position est un seek
  /// externe et non la fin naturelle du passage. Proportionnelle à la vitesse
  /// (au-dessus de 1) : le pas des positions s'allonge d'autant.
  static const Duration _endTolerance = Duration(milliseconds: 600);

  /// Imprécision admise d'un seek (formats à débit variable) : une position
  /// juste avant le début du segment courant ne le fait pas quitter.
  static const Duration _seekTolerance = Duration(milliseconds: 300);

  final LearningPlayerBridge _bridge;
  final List<Segment> _segments;

  final ValueNotifier<int> currentIndex = ValueNotifier(-1);
  final ValueNotifier<StudyMode> mode = ValueNotifier(const StudyMode());
  final ValueNotifier<int> repetition = ValueNotifier(1);
  final ValueNotifier<bool> active = ValueNotifier(false);

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Song?>? _songSub;
  StreamSubscription<void>? _sleepSub;
  Timer? _silenceTimer;
  Future<void> Function()? _pendingAction;
  void Function()? _settlePending;
  int _parkedIndex = -1;
  String? _songPath;
  bool _followPosition = false;
  bool _seeking = false;
  bool _disposed = false;
  int _epoch = 0;

  List<Segment> get segments => _segments;

  Future<void> start({int? fromIndex}) async {
    if (_disposed || _segments.isEmpty) return;
    _bridge.clearAbLoop();
    _epoch++;
    _seeking = false;
    _clearPending();
    _unsubscribe();
    _songPath = _bridge.currentSong?.path;
    _subscribe();
    active.value = true;
    repetition.value = 1;
    if (fromIndex == null) {
      _followPosition = true;
      currentIndex.value = -1;
      return;
    }
    _followPosition = false;
    await _guarded(
      (alive) => _playFrom(math.min(math.max(fromIndex, 0), _lastIndex), alive),
    );
  }

  void stop() {
    if (_disposed) return;
    _epoch++;
    _seeking = false;
    _followPosition = false;
    _clearPending();
    _unsubscribe();
    active.value = false;
    currentIndex.value = -1;
    repetition.value = 1;
  }

  void setMode(StudyMode value) {
    if (_disposed || value == mode.value) return;
    mode.value = value;
    _settlePending?.call();
    _clearPending();
  }

  /// Sur le premier segment, le rejoue.
  Future<void> previous() =>
      goTo(math.max(math.max(currentIndex.value, 0) - 1, 0));

  Future<void> next() => goTo(math.max(currentIndex.value, 0) + 1);

  Future<void> replay() => goTo(math.max(currentIndex.value, 0));

  /// Hors bornes : sans effet.
  Future<void> goTo(int index) async {
    if (!active.value || _seeking || index < 0 || index > _lastIndex) return;
    _followPosition = false;
    _clearPending();
    await _guarded((alive) => _playFrom(index, alive));
  }

  void dispose() {
    if (_disposed) return;
    stop();
    _disposed = true;
    currentIndex.dispose();
    mode.dispose();
    repetition.dispose();
    active.dispose();
  }

  int get _lastIndex => _segments.length - 1;

  void _subscribe() {
    _positionSub = _bridge.positionStream.listen(_onPosition);
    _playingSub = _bridge.playingStream.listen(_onPlaying);
    _songSub = _bridge.currentSongStream.listen(_onSong);
    _sleepSub = _bridge.sleepTimerExpired.listen((_) => stop());
    _bridge.abLoop.addListener(_onAbLoop);
  }

  void _unsubscribe() {
    unawaited(_positionSub?.cancel());
    unawaited(_playingSub?.cancel());
    unawaited(_songSub?.cancel());
    unawaited(_sleepSub?.cancel());
    _positionSub = _playingSub = _songSub = _sleepSub = null;
    _bridge.abLoop.removeListener(_onAbLoop);
  }

  void _onSong(Song? song) {
    if (song?.path != _songPath) stop();
  }

  void _onAbLoop() {
    if (_bridge.abLoop.value != null) stop();
  }

  void _onPlaying(bool playing) {
    if (playing && active.value) _runPending();
  }

  void _onPosition(Duration position) {
    if (!active.value || _seeking) return;
    if (_followPosition) {
      _followPosition = false;
      currentIndex.value = _indexAt(position);
      return;
    }
    if (_pendingAction != null) {
      if (!_isAt(_parkedIndex, position)) {
        _clearPending();
        _resync(position);
      }
      return;
    }
    final index = currentIndex.value;
    if (_hasEndAction(index) && _reachedEnd(index, position)) {
      unawaited(_guarded((alive) => _onPassageEnd(index, position, alive)));
      return;
    }
    _resync(position);
  }

  void _resync(Duration position) {
    final current = currentIndex.value;
    if (current >= 0 && _isAt(current, position)) return;
    currentIndex.value = _indexAt(position);
    repetition.value = 1;
  }

  int _indexAt(Duration position) =>
      math.max(segmentIndexAt(position, _segments), 0);

  /// [position] est dans le segment [index], à l'imprécision d'un seek près
  /// (formats à débit variable) avant son début.
  bool _isAt(int index, Duration position) {
    final at = _indexAt(position);
    return at == index ||
        (index > 0 &&
            at == index - 1 &&
            position >= _segments[index].start - _seekTolerance);
  }

  double get _speedScale => math.max(1, _bridge.speed);

  bool _hasEndAction(int index) {
    final settings = mode.value;
    return settings.pacing != StudyPacing.continuous ||
        (settings.recallGap != RecallGap.none && index < _lastIndex);
  }

  bool _reachedEnd(int index, Duration position) {
    final segment = _segments[index];
    final scale = _speedScale;
    var threshold = segment.end;
    if (index == _lastIndex) {
      final margin = math.min(
        (lastSegmentMargin.inMicroseconds * scale).round(),
        (segment.end - segment.start).inMicroseconds ~/ 2,
      );
      threshold = segment.end - Duration(microseconds: margin);
    }
    final limit =
        segment.end +
        Duration(microseconds: (_endTolerance.inMicroseconds * scale).round());
    return position >= threshold && position < limit;
  }

  Duration _silenceFor(Segment segment) {
    final speed = _bridge.speed > 0 ? _bridge.speed : 1.0;
    final micros = (segment.end - segment.start).inMicroseconds;
    return Duration(
      microseconds: (micros * mode.value.recallGap.factor / speed).round(),
    );
  }

  Future<void> _onPassageEnd(
    int index,
    Duration position,
    bool Function() alive,
  ) async {
    final settings = mode.value;
    final isLast = index == _lastIndex;
    final parked = segmentIndexAt(position, _segments);
    final hasGap = settings.recallGap != RecallGap.none;
    switch (settings.pacing) {
      case StudyPacing.continuous:
        await _bridge.pause();
        if (!alive()) return;
        _park(
          parked,
          _silenceFor(_segments[index]),
          (isAlive) => _playFrom(index + 1, isAlive),
        );
      case StudyPacing.pauseEachSegment:
        await _bridge.pause();
        if (!alive()) return;
        if (isLast) {
          _park(parked, null, (_) async => stop());
          return;
        }
        try {
          await _bridge.seek(_segments[index + 1].start);
        } on Object catch (e) {
          _logSeekError(e);
        }
        if (!alive()) return;
        void advance() {
          currentIndex.value = index + 1;
          repetition.value = 1;
        }

        _park(index + 1, null, (_) async => advance(), settle: advance);
      case StudyPacing.repeat:
        final count = settings.repeatCount;
        final more = count == null || repetition.value < count;
        final pass = repetition.value + 1;
        final Future<void> Function(bool Function() alive) action;
        if (more) {
          action = (isAlive) => _playFrom(index, isAlive, pass: pass);
        } else if (isLast) {
          action = (_) async => stop();
        } else {
          action = hasGap
              ? (isAlive) => _playFrom(index + 1, isAlive)
              : (_) => _advance(index + 1);
        }
        if (hasGap || (!more && isLast)) {
          await _bridge.pause();
          if (!alive()) return;
        }
        if (hasGap) {
          _park(parked, _silenceFor(_segments[index]), action);
        } else {
          await action(alive);
        }
    }
  }

  Future<void> _playFrom(
    int index,
    bool Function() alive, {
    int pass = 1,
  }) async {
    currentIndex.value = index;
    repetition.value = pass;
    await _bridge.seek(_segments[index].start);
    if (!alive()) return;
    await _bridge.play();
  }

  Future<void> _advance(int index) async {
    final contiguous = _segments[index - 1].end == _segments[index].start;
    currentIndex.value = index;
    repetition.value = 1;
    if (!contiguous) await _bridge.seek(_segments[index].start);
  }

  void _park(
    int parkedIndex,
    Duration? silence,
    Future<void> Function(bool Function() alive) action, {
    void Function()? settle,
  }) {
    _parkedIndex = parkedIndex;
    _settlePending = settle;
    _pendingAction = () => _guarded(action);
    if (silence != null) _silenceTimer = Timer(silence, _runPending);
  }

  void _runPending() {
    final action = _pendingAction;
    if (action == null) return;
    _clearPending();
    unawaited(action());
  }

  void _clearPending() {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _pendingAction = null;
    _settlePending = null;
    _parkedIndex = -1;
  }

  Future<void> _guarded(
    Future<void> Function(bool Function() alive) body,
  ) async {
    final epoch = _epoch;
    bool alive() => epoch == _epoch;
    _seeking = true;
    try {
      await body(alive);
    } on Object catch (e) {
      _logSeekError(e);
    } finally {
      if (alive()) _seeking = false;
    }
  }

  void _logSeekError(Object error) =>
      debugPrint("Seek d'étude impossible : $error");
}
