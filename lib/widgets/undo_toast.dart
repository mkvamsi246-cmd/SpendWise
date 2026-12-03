import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/haptics.dart';

/// Overlay toast with slide-up entrance, UNDO action, and 4-second countdown bar.
class UndoToast extends StatefulWidget {
  const UndoToast({
    super.key,
    required this.message,
    required this.onDismiss,
    this.onUndo,
    this.duration = const Duration(seconds: 4),
    this.undoLabel = 'UNDO',
  });

  final String message;
  final VoidCallback onDismiss;
  final VoidCallback? onUndo;
  final Duration duration;
  final String undoLabel;

  @override
  State<UndoToast> createState() => _UndoToastState();
}

class _UndoToastState extends State<UndoToast> with TickerProviderStateMixin {
  late final AnimationController _enterController;
  late final AnimationController _progressController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOut,
    );

    _progressController = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _progressController.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed && !_dismissed) {
        _handleDismiss();
      }
    });

    _enterController.forward();
    _progressController.forward();
  }

  Future<void> _handleDismiss() async {
    if (_dismissed) return;
    _dismissed = true;
    if (mounted) {
      await _enterController.reverse();
    }
    widget.onDismiss();
  }

  void _handleUndo() {
    if (_dismissed) return;
    _dismissed = true;
    Haptics.medium();
    widget.onUndo?.call();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _enterController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.maxContentWidth - 24,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.textPrimary,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.textPrimary.withAlpha(65),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.accent,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              widget.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          if (widget.onUndo != null) ...<Widget>[
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: _handleUndo,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.accent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                widget.undoLabel,
                                style: textTheme.labelLarge?.copyWith(
                                  color: AppColors.accent,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _progressController,
                      builder: (BuildContext context, Widget? child) {
                        return LinearProgressIndicator(
                          value: (1.0 - _progressController.value).clamp(0.0, 1.0),
                          minHeight: 3,
                          backgroundColor: Colors.white.withAlpha(28),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.accent,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
