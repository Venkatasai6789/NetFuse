import 'package:flutter/services.dart';

/// Centralized NetFuse haptic vocabulary (DS §3.7).
/// Sound is never played — haptics and visuals only (DS §3.8).
class NfHaptics {
  const NfHaptics._();

  static Future<void> connect() => HapticFeedback.lightImpact();

  static Future<void> disconnect() => HapticFeedback.lightImpact();

  static Future<void> bonded() async {
    await HapticFeedback.lightImpact();
    await HapticFeedback.selectionClick();
  }

  static Future<void> linkLost() => HapticFeedback.mediumImpact();

  static Future<void> error() => HapticFeedback.heavyImpact();

  static Future<void> detent() => HapticFeedback.selectionClick();
}
