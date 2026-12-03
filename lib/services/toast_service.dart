import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../widgets/undo_toast.dart';

/// Overlay-based toast manager that replaces any active toast with the newest one.
abstract final class ToastService {
  static OverlayEntry? _activeEntry;
  static int _activeToken = 0;

  /// Displays an [UndoToast] in the root [Overlay], replacing any active toast.
  static void show(
    BuildContext context, {
    required String message,
    VoidCallback? onUndo,
    Duration duration = const Duration(seconds: 4),
    double bottomOffset = 94,
  }) {
    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    dismiss();
    Haptics.light();

    final int token = ++_activeToken;
    late final OverlayEntry entry;

    entry = OverlayEntry(
      builder: (BuildContext overlayContext) {
        final double safeBottom = MediaQuery.paddingOf(overlayContext).bottom;
        return Positioned(
          left: 12,
          right: 12,
          bottom: safeBottom + bottomOffset,
          child: Center(
            child: UndoToast(
              key: ValueKey<int>(token),
              message: message,
              duration: duration,
              onUndo: onUndo,
              onDismiss: () {
                if (_activeToken == token) {
                  dismiss();
                } else if (entry.mounted) {
                  entry.remove();
                }
              },
            ),
          ),
        );
      },
    );

    _activeEntry = entry;
    overlay.insert(entry);
  }

  /// Immediately removes any currently displayed toast.
  static void dismiss() {
    final OverlayEntry? entry = _activeEntry;
    _activeEntry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }
}
