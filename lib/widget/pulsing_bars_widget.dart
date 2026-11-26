import 'package:flutter/material.dart';

class PulsingBarsWidget extends StatefulWidget {
  final Color color;
  final double size;
  const PulsingBarsWidget({
    super.key,
    this.color = Colors.purpleAccent,
    this.size = 24,
  });

  @override
  State<PulsingBarsWidget> createState() => _PulsingBarsWidgetState();
}

class _PulsingBarsWidgetState extends State<PulsingBarsWidget>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    final durations = [500, 380, 440];
    _controllers = durations
        .map(
          (ms) => AnimationController(
            duration: Duration(milliseconds: ms),
            vsync: this,
          )..repeat(reverse: true),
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
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _animations[i],
            builder: (_, __) => Container(
              width: widget.size * 0.18,
              height: _animations[i].value,
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}
