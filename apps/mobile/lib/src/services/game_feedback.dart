import 'package:flutter/services.dart';

/// Tactile feedback helper safe across Android, iOS, desktop, and web.
class GameFeedback {
  const GameFeedback._();

  static void buttonTap() {
    HapticFeedback.selectionClick();
  }

  static void diceRoll() {
    HapticFeedback.mediumImpact();
  }

  static void purchase() {
    HapticFeedback.lightImpact();
  }

  static void cardFlip() {
    HapticFeedback.mediumImpact();
  }

  static void alert() {
    HapticFeedback.heavyImpact();
  }
}
