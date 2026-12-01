import 'dart:async';

/// Combine la dernière valeur de [a] et de [b] : un événement de l'un ou
/// l'autre émet [combine] avec la valeur courante de l'autre, initialisée par
/// [initialA] / [initialB]. Les abonnements n'existent que pendant l'écoute et
/// le flux se ferme quand les deux sources sont closes.
Stream<T> combineLatest2<A, B, T>(
  Stream<A> a,
  Stream<B> b,
  T Function(A a, B b) combine, {
  required A initialA,
  required B initialB,
}) {
  late final StreamController<T> controller;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;
  var latestA = initialA;
  var latestB = initialB;
  var open = 2;

  void closeIfDone() {
    if (--open == 0) unawaited(controller.close());
  }

  controller = StreamController<T>(
    onListen: () {
      subA = a.listen(
        (value) {
          latestA = value;
          controller.add(combine(latestA, latestB));
        },
        onError: controller.addError,
        onDone: closeIfDone,
      );
      subB = b.listen(
        (value) {
          latestB = value;
          controller.add(combine(latestA, latestB));
        },
        onError: controller.addError,
        onDone: closeIfDone,
      );
    },
    onCancel: () async {
      await subA?.cancel();
      await subB?.cancel();
    },
  );
  return controller.stream;
}
