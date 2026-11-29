import 'dart:async';

import 'package:flutter/foundation.dart';

import '../theme/theme.dart';

/// Choreography guard (NAV §7): at most 2 animated regions run simultaneously;
/// any additional region is queued by [NfMotion.choreographyDelay] (60 ms).
class MotionBudget extends ChangeNotifier {
  MotionBudget({this.maxConcurrent = 2});

  final int maxConcurrent;
  final Set<String> _active = <String>{};
  int _delayedCount = 0;

  int get activeCount => _active.length;
  int get delayedCount => _delayedCount;
  Set<String> get activeRegions => Set.unmodifiable(_active);

  /// Requests permission to start animating [regionId]. Returns `Duration.zero`
  /// if a slot is available immediately, or [NfMotion.choreographyDelay] if deferred.
  Duration acquire(String regionId) {
    if (_active.contains(regionId)) return Duration.zero;
    if (_active.length < maxConcurrent) {
      _active.add(regionId);
      notifyListeners();
      return Duration.zero;
    }
    _delayedCount++;
    notifyListeners();
    return NfMotion.choreographyDelay;
  }

  /// Releases [regionId] when its transition finishes.
  void release(String regionId) {
    if (_active.remove(regionId)) {
      notifyListeners();
    }
  }

  /// Schedules [onStart] immediately or after [NfMotion.choreographyDelay].
  Timer? run(String regionId, VoidCallback onStart) {
    final delay = acquire(regionId);
    if (delay == Duration.zero) {
      onStart();
      return null;
    }
    return Timer(delay, () {
      _active.add(regionId);
      notifyListeners();
      onStart();
    });
  }
}
