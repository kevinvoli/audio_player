import 'package:flutter/material.dart';

/// Route dont l'animation peut être pilotée par [PlayerCloseGesture].
abstract interface class DragDismissibleRoute implements Route<void> {
  AnimationController? get dismissController;
}

/// Ferme la route courante par un glissement vers le bas : l'écran suit le
/// doigt, puis se ferme au-delà de [closeFraction] de la hauteur ou d'une
/// vitesse de [flingVelocity], sinon revient en place.
///
/// À poser sur les seules zones qui ne défilent pas (en-tête, jaquette).
class PlayerCloseGesture extends StatefulWidget {
  static const closeFraction = 0.25;
  static const flingVelocity = 700.0;

  final bool enabled;
  final Widget child;

  const PlayerCloseGesture({
    super.key,
    this.enabled = true,
    required this.child,
  });

  @override
  State<PlayerCloseGesture> createState() => _PlayerCloseGestureState();
}

class _Drag {
  final DragDismissibleRoute route;
  final AnimationController controller;
  final NavigatorState navigator;
  final double height;

  const _Drag(this.route, this.controller, this.navigator, this.height);
}

class _PlayerCloseGestureState extends State<PlayerCloseGesture> {
  static const _settleDuration = Duration(milliseconds: 200);

  _Drag? _drag;

  @override
  void didUpdateWidget(PlayerCloseGesture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _abort();
  }

  @override
  void dispose() {
    _abort();
    super.dispose();
  }

  void _onStart(DragStartDetails details) {
    final Object? route = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    if (_drag != null ||
        route is! DragDismissibleRoute ||
        !route.isCurrent ||
        !navigator.canPop()) {
      return;
    }
    final controller = route.dismissController;
    if (controller == null) return;
    _drag = _Drag(
      route,
      controller,
      navigator,
      MediaQuery.sizeOf(context).height,
    );
    navigator.didStartUserGesture();
  }

  void _onUpdate(DragUpdateDetails details) {
    final drag = _drag;
    if (drag == null || !drag.route.isCurrent) return;
    drag.controller.value -= (details.primaryDelta ?? 0) / drag.height;
  }

  void _onEnd(DragEndDetails details) => _finish(details.primaryVelocity ?? 0);

  void _finish(double velocity) {
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    final close =
        drag.route.isCurrent &&
        (velocity.abs() > PlayerCloseGesture.flingVelocity
            ? velocity > 0
            : drag.controller.value < 1 - PlayerCloseGesture.closeFraction);
    _settle(drag, close: close);
  }

  // Le widget peut disparaître en plein glissement (rotation, désactivation) :
  // sans cela le navigateur resterait indéfiniment en geste utilisateur et
  // ignorerait tous les appuis.
  void _abort() {
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (drag.navigator.mounted) _settle(drag, close: false);
    });
  }

  static void _settle(_Drag drag, {required bool close}) {
    final DragDismissibleRoute route = drag.route;
    final AnimationController controller = drag.controller;
    final NavigatorState navigator = drag.navigator;
    if (route.navigator == null) {
      if (navigator.mounted) navigator.didStopUserGesture();
      return;
    }
    if (route.isCurrent && close) {
      navigator.pop();
    } else if (route.isActive) {
      controller.animateTo(
        1,
        duration: _settleDuration,
        curve: Curves.easeOutCubic,
      );
    } else if (!controller.isAnimating) {
      // Dépilée ailleurs pendant le glissement : le doigt a interrompu sa
      // fermeture.
      controller.reverse();
    }
    if (!controller.isAnimating) {
      if (navigator.mounted) navigator.didStopUserGesture();
      return;
    }
    // La courbe linéaire du glissement reste appliquée jusqu'à l'arrêt : en
    // changer en cours de route ferait sauter l'écran.
    void onStatus(AnimationStatus status) {
      if (status.isAnimating) return;
      controller.removeStatusListener(onStatus);
      if (navigator.mounted) navigator.didStopUserGesture();
    }

    controller.addStatusListener(onStatus);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    return GestureDetector(
      excludeFromSemantics: true,
      onVerticalDragStart: enabled ? _onStart : null,
      onVerticalDragUpdate: enabled ? _onUpdate : null,
      onVerticalDragEnd: enabled ? _onEnd : null,
      onVerticalDragCancel: enabled ? () => _finish(0) : null,
      child: widget.child,
    );
  }
}
