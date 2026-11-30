import 'package:flutter/material.dart';

class PulsingBarsWidget extends StatefulWidget {
  final Color? color;
  final double size;
  const PulsingBarsWidget({super.key, this.color, this.size = 24});

  @override
  State<PulsingBarsWidget> createState() => _PulsingBarsWidgetState();
}

class _PulsingBarsWidgetState extends State<PulsingBarsWidget>
    with TickerProviderStateMixin {
  static const _durations = [500, 380, 440];
  static const _staticLevels = [0.4, 1.0, 0.7];

  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controllers = _durations
        .map(
          (ms) => AnimationController(
            duration: Duration(milliseconds: ms),
            vsync: this,
          ),
        )
        .toList();
    _animations = _controllers
        .map(
          (c) => Tween<double>(
            begin: 4.0,
            end: widget.size * 0.7,
          ).animate(CurvedAnimation(parent: c, curve: Curves.easeInOut)),
        )
        .toList();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    for (var i = 0; i < _controllers.length; i++) {
      final controller = _controllers[i];
      if (reduceMotion) {
        controller
          ..stop()
          ..value = _staticLevels[i];
      } else if (!controller.isAnimating) {
        controller.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _animations[i],
            builder: (_, _) => Container(
              width: widget.size * 0.18,
              height: _animations[i].value,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}
