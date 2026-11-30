import 'package:audio_player/pages/player_screen.dart';
import 'package:audio_player/widget/player/player_close_gesture.dart';
import 'package:flutter/material.dart';

/// Route du lecteur plein écran : glisse de bas en haut ; sans animation si le
/// système les désactive.
class PlayerRoute extends PageRouteBuilder<void>
    implements DragDismissibleRoute {
  static const slideDuration = Duration(milliseconds: 300);

  PlayerRoute({bool animated = true})
    : super(
        settings: const RouteSettings(name: 'player'),
        pageBuilder: (_, _, _) => const PlayerScreen(),
        transitionDuration: animated ? slideDuration : Duration.zero,
        reverseTransitionDuration: animated ? slideDuration : Duration.zero,
        transitionsBuilder: _slide,
      );

  @override
  AnimationController? get dismissController => controller;

  factory PlayerRoute.of(BuildContext context) =>
      PlayerRoute(animated: !MediaQuery.disableAnimationsOf(context));

  static Widget _slide(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final slide = Tween(begin: const Offset(0, 1), end: Offset.zero);
    // Le doigt doit être suivi à l'identique : la courbe ne s'applique pas
    // pendant un glissement.
    final position = Navigator.of(context).userGestureInProgress
        ? slide.animate(animation)
        : slide
              .chain(CurveTween(curve: Curves.easeOutCubic))
              .animate(animation);
    return SlideTransition(position: position, child: child);
  }
}
