enum LearningUnavailableReason {
  notConfigured,
  offline,
  unauthorized,
  quotaExceeded,
  notSupported,
}

class LearningUnavailable implements Exception {
  const LearningUnavailable(
    this.message, {
    this.reason = LearningUnavailableReason.notConfigured,
  });

  final String message;
  final LearningUnavailableReason reason;

  @override
  String toString() => message;
}
