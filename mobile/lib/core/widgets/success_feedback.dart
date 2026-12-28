import 'package:flutter/material.dart';

/// Non-blocking feedback for a confirmed, successful operation.
/// Colors follow the active theme; no repeating or asset-based animation.
void showSuccessFeedback(BuildContext context, String message) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  final color = Theme.of(context).colorScheme.onSurface;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      showCloseIcon: true,
      closeIconColor: color,
      content: Row(
        children: [
          Icon(Icons.check_circle_outline_rounded, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    ),
    snackBarAnimationStyle: AnimationStyle(
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
      reverseDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
    ),
  );
}
