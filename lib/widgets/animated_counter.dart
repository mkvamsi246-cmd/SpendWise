import 'package:flutter/material.dart';

import '../core/formatters.dart';

/// Smoothly animates numeric values (defaults to Indian Rupee formatting).
class AnimatedCounter extends StatefulWidget {
  const AnimatedCounter({
    super.key,
    required this.value,
    this.style,
    this.duration = const Duration(milliseconds: 550),
    this.curve = Curves.easeOutCubic,
    this.formatter,
    this.prefix = '',
    this.suffix = '',
  });

  final double value;
  final TextStyle? style;
  final Duration duration;
  final Curve curve;
  final String Function(double value)? formatter;
  final String prefix;
  final String suffix;

  @override
  State<AnimatedCounter> createState() => _AnimatedCounterState();
}

class _AnimatedCounterState extends State<AnimatedCounter> {
  double _previousValue = 0;

  @override
  void didUpdateWidget(covariant AnimatedCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _previousValue = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: _previousValue, end: widget.value),
      duration: widget.duration,
      curve: widget.curve,
      builder: (BuildContext context, double animatedValue, Widget? child) {
        final String text =
            widget.formatter != null
                ? widget.formatter!(animatedValue)
                : Formatters.currency(animatedValue.round());
        return Text(
          '${widget.prefix}$text${widget.suffix}',
          style: widget.style,
        );
      },
    );
  }
}
