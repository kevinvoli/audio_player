import 'dart:async';

import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/utils/playback_logic.dart';
import 'package:flutter/foundation.dart';

export 'package:audio_player/model/ab_loop.dart';

class AbLoopController {
  AbLoopController({
    required Stream<Duration> positionStream,
    required Stream<Object?> currentSourceStream,
    required Future<void> Function(Duration position) seek,
  }) : _seek = seek {
    _positionSub = positionStream.listen(_onPosition);
    _sourceSub = currentSourceStream.listen(_onSource);
  }

  final Future<void> Function(Duration position) _seek;
  final ValueNotifier<AbLoop?> loop = ValueNotifier(null);
  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<Object?> _sourceSub;
  Object? _lastSource;
  bool _seeking = false;

  void setStart(Duration position) {
    final end = loop.value?.end;
    loop.value = AbLoop(
      start: position,
      end: end != null && end > position ? end : null,
    );
  }

  void setEnd(Duration position) {
    final start = loop.value?.start ?? Duration.zero;
    if (position <= start) return;
    loop.value = AbLoop(start: start, end: position);
  }

  void clear() => loop.value = null;

  Future<void> _onPosition(Duration position) async {
    final current = loop.value;
    if (_seeking || current == null || !shouldLoopBack(position, current)) {
      return;
    }
    _seeking = true;
    try {
      await _seek(current.start);
    } on Object catch (e) {
      debugPrint('Seek de boucle A-B impossible : $e');
    } finally {
      _seeking = false;
    }
  }

  void _onSource(Object? source) {
    if (source == _lastSource) return;
    _lastSource = source;
    clear();
  }

  void dispose() {
    unawaited(_positionSub.cancel());
    unawaited(_sourceSub.cancel());
    loop.dispose();
  }
}
