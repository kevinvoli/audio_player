import 'package:audio_player/theme/artwork_contrast.dart';
import 'package:audio_player/widget/player/dominant_color_controller.dart';
import 'package:flutter/material.dart';

class DominantColorBackground extends StatelessWidget {
  final DominantColorController controller;
  final Widget child;

  const DominantColorBackground({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 700);
    return ValueListenableBuilder<Color?>(
      valueListenable: controller,
      child: child,
      builder: (context, dominant, child) {
        final top = artworkGradientTop(scheme, dominant);
        return TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: top),
          duration: duration,
          curve: Curves.easeInOut,
          child: child,
          builder: (_, animated, child) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [animated ?? top, scheme.surface],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: child,
          ),
        );
      },
    );
  }
}
