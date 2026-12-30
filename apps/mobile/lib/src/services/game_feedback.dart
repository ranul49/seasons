import 'package:flutter/services.dart';

/// Named sound effects bundled in `assets/audio/` (CC0 1.0).
enum SoundEffect {
  diceTumble('assets/audio/dice_tumble.wav'),
  coinClink('assets/audio/coin_clink.wav'),
  harvestPop('assets/audio/harvest_pop.wav'),
  stormThunder('assets/audio/storm_thunder.wav'),
  auctionGavel('assets/audio/auction_gavel.wav');

  final String assetPath;
  const SoundEffect(this.assetPath);
}

/// Tactile and audio feedback helper safe across Android, iOS, desktop, and web.
class GameFeedback {
  const GameFeedback._();

  /// Optional test/platform observer invoked whenever a sound is played.
  static void Function(SoundEffect effect)? onSoundPlayed;

  /// Optional test/platform observer invoked whenever haptic feedback fires.
  static void Function(String kind)? onHapticPlayed;

  static void buttonTap() {
    onHapticPlayed?.call('buttonTap');
    HapticFeedback.selectionClick();
  }

  static void diceRoll() {
    onHapticPlayed?.call('diceRoll');
    HapticFeedback.mediumImpact();
  }

  static void purchase() {
    onHapticPlayed?.call('purchase');
    HapticFeedback.lightImpact();
  }

  static void cardFlip() {
    onHapticPlayed?.call('cardFlip');
    HapticFeedback.mediumImpact();
  }

  static void alert() {
    onHapticPlayed?.call('alert');
    HapticFeedback.heavyImpact();
  }

  static void playSound(SoundEffect effect) {
    onSoundPlayed?.call(effect);
    SystemSound.play(
      effect == SoundEffect.stormThunder
          ? SystemSoundType.alert
          : SystemSoundType.click,
    );
  }
}
