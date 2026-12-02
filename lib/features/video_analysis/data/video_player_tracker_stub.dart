import 'dart:ui';

/// Cross-platform real-time visual player tracker interface.
/// On Web, samples the active HTML5 `<video>` element to track players live.
class LiveVideoPlayerTracker {
  bool get isSupported => false;

  /// Locks onto the player at normalized [normalizedFootPos] (`0..1`).
  bool registerTarget(String id, Offset normalizedFootPos) => false;

  /// Removes a tracked target (e.g. on Undo / Clear).
  void unregisterTarget(String id) {}

  /// Clears all active visual tracking targets.
  void clear() {}

  /// Computes updated normalized `(0..1)` positions for all active targets
  /// from the current video frame.
  Map<String, Offset> trackFrame() => const {};

  void dispose() {}
}
