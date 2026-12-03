import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/haptics.dart';

/// Rounded 20 px surface card with optional tap-scale micro-interaction.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin = EdgeInsets.zero,
    this.color = AppColors.surface,
    this.borderColor = AppColors.border,
    this.gradient,
    this.borderRadius = AppLayout.cardRadius,
    this.onTap,
    this.onLongPress,
    this.enableShadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color color;
  final Color? borderColor;
  final Gradient? gradient;
  final double borderRadius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enableShadow;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  bool get _isInteractive => widget.onTap != null || widget.onLongPress != null;

  void _setPressed(bool value) {
    if (!_isInteractive || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(widget.borderRadius);

    final Widget innerBody = Padding(
      padding: widget.padding,
      child: widget.child,
    );

    final Widget materialSurface = Material(
      type: MaterialType.transparency,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child:
          _isInteractive
              ? InkWell(
                borderRadius: radius,
                onTapDown: (_) => _setPressed(true),
                onTapUp: (_) => _setPressed(false),
                onTapCancel: () => _setPressed(false),
                onTap:
                    widget.onTap == null
                        ? null
                        : () {
                          Haptics.light();
                          widget.onTap!();
                        },
                onLongPress:
                    widget.onLongPress == null
                        ? null
                        : () {
                          Haptics.medium();
                          widget.onLongPress!();
                        },
                child: innerBody,
              )
              : innerBody,
    );

    final Widget cardContainer = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: widget.gradient == null ? widget.color : null,
        gradient: widget.gradient,
        borderRadius: radius,
        border:
            widget.borderColor != null
                ? Border.all(color: widget.borderColor!, width: 1)
                : null,
        boxShadow:
            widget.enableShadow
                ? <BoxShadow>[
                  BoxShadow(
                    color: AppColors.textPrimary.withAlpha(10),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
                : null,
      ),
      child: materialSurface,
    );

    if (!_isInteractive) {
      return Padding(padding: widget.margin, child: cardContainer);
    }

    return Padding(
      padding: widget.margin,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: cardContainer,
      ),
    );
  }
}
