import 'dart:async';

import 'package:flutter/foundation.dart';

class SleepTimerController {
  SleepTimerController({required Future<void> Function() onExpire})
    : _onExpire = onExpire;

  final Future<void> Function() _onExpire;
  final ValueNotifier<DateTime?> deadline = ValueNotifier(null);
  final StreamController<void> _expired = StreamController<void>.broadcast(
    sync: true,
  );
  Timer? _timer;

  /// Émet à chaque expiration, avant l'appel de `onExpire`. Synchrone : un
  /// abonné peut annuler une reprise de lecture avant la mise en pause.
  Stream<void> get expired => _expired.stream;

  void start(Duration duration) {
    _timer?.cancel();
    deadline.value = DateTime.now().add(duration);
    _timer = Timer(duration, _expire);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    deadline.value = null;
  }

  Future<void> _expire() async {
    _timer = null;
    deadline.value = null;
    _expired.add(null);
    await _onExpire();
  }

  void dispose() {
    _timer?.cancel();
    unawaited(_expired.close());
    deadline.dispose();
  }
}
