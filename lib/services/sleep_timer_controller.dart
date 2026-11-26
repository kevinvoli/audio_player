import 'dart:async';

import 'package:flutter/foundation.dart';

class SleepTimerController {
  SleepTimerController({required Future<void> Function() onExpire})
    : _onExpire = onExpire;

  final Future<void> Function() _onExpire;
  final ValueNotifier<DateTime?> deadline = ValueNotifier(null);
  Timer? _timer;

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
    await _onExpire();
  }

  void dispose() {
    _timer?.cancel();
    deadline.dispose();
  }
}
