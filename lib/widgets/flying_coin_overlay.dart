import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Launches a brief parabolic flying-coin animation across the root [Overlay].
abstract final class FlyingCoinOverlay {
  static void launch(
    BuildContext context, {
    required Offset startGlobal,
    required Offset endGlobal,
    Color color = AppColors.warning,
  }) {
    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (BuildContext _) {
        return _FlyingCoinWidget(
          start: startGlobal,
          end: endGlobal,
          color: color,
          onDone: () {
            if (entry.mounted) {
              entry.remove();
            }
          },
        );
      },
    );

    overlay.insert(entry);
  }
}

class _FlyingCoinWidget extends StatefulWidget {
  const _FlyingCoinWidget({
    required this.start,
    required this.end,
    required this.color,
    required this.onDone,
  });

  final Offset start;
  final Offset end;
  final Color color;
  final VoidCallback onDone;

  @override
  State<_FlyingCoinWidget> createState() => _FlyingCoinWidgetState();
}

class _FlyingCoinWidgetState extends State<_FlyingCoinWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          widget.onDone();
        }
      });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          final double t = Curves.easeInOutCubic.transform(_controller.value);
          final double arcLift = math.sin(t * math.pi) * 68;
          final double x =
              widget.start.dx + (widget.end.dx - widget.start.dx) * t;
          final double y =
              widget.start.dy + (widget.end.dy - widget.start.dy) * t - arcLift;
          final double scale = 1.0 + math.sin(t * math.pi) * 0.35;
          final double opacity = t > 0.82 ? (1.0 - t) / 0.18 : 1.0;

          return Stack(
            children: <Widget>[
              Positioned(
                left: x - 16,
                top: y - 16,
                child: Opacity(
                  opacity: opacity.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: widget.color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: widget.color.withAlpha(110),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Text(
                          '₹',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
