import 'package:flutter/widgets.dart';

/// Motion durations, curves, and behavioural timing tokens (DS §3.6, NAV §5.4–5.5).
class NfMotion {
  const NfMotion._();

  static const Duration instant = Duration(milliseconds: 90);
  static const Duration quick = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 240);
  static const Duration ticker = Duration(milliseconds: 320);
  static const Duration themeSwitch = Duration(milliseconds: 300);
  static const Duration emphasis = Duration(milliseconds: 400);
  static const Duration ring = Duration(milliseconds: 600);
  static const Duration shimmer = Duration(milliseconds: 1400);
  static const Duration tickStagger = Duration(milliseconds: 8);
  static const Duration choreographyDelay = Duration(milliseconds: 60);
  static const Duration splashCap = Duration(milliseconds: 1200);

  static const Curve linear = Curves.linear;
  static const Curve standard = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve emphasized = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve tickerCurve = Curves.easeOut;
  static const Curve ambientCurve = Curves.easeInOutSine;

  /// Returns [quick] cross-fade when OS "Remove animations" is enabled (DS §3.6).
  static Duration effective(BuildContext context, Duration normal) =>
      MediaQuery.disableAnimationsOf(context) ? quick : normal;
}

/// Non-animation behavioural timing tokens so feature code has zero Duration literals.
class NfTiming {
  const NfTiming._();

  static const Duration bridgeReplyTimeout = Duration(milliseconds: 500);
  static const Duration staleThreshold = Duration(seconds: 3);
  static const Duration lostThreshold = Duration(seconds: 10);
  static const Duration slowConnectHint = Duration(seconds: 8);
  static const Duration scrubReleaseHold = Duration(seconds: 2);
  static const Duration toastShort = Duration(seconds: 4);
  static const Duration toastUndo = Duration(seconds: 5);
  static const Duration cancelUndo = Duration(seconds: 3);
  static const Duration bannerCooldown = Duration(minutes: 10);
  static const Duration forceBondingLockout = Duration(minutes: 10);
  static const Duration a11yAnnounceThrottle = Duration(seconds: 2);
  static const Duration serverRefresh = Duration(seconds: 60);
  static const Duration liveChartTick = Duration(seconds: 1);
  static const Duration longPress = Duration(milliseconds: 400);
  static const Duration connectStep = Duration(milliseconds: 900);
}
