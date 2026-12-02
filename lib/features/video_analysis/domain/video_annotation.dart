import 'package:flutter/material.dart';

/// Tactical telestration, motion-tracking, and player-tagging tools.
enum TelestrationTool {
  selectAndTag, // Tap video to tag a player (+1 skill) or drag existing tag
  moveAndTrack, // Grab & move any spotlight, tag, arrow, or zone to track motion
  spotlight, // Draw animated broadcast spotlight beam & ground ring
  arrow, // Draw pass/movement arrow
  freehand, // Freehand tactical pen
  zoneBox, // Highlight pressing/space zone
}

/// A single normalized `(0.0..1.0)` position recorded at a video timestamp.
@immutable
class MotionKeyframe {
  const MotionKeyframe({
    required this.timestampMs,
    required this.position,
  });

  final int timestampMs;
  final Offset position;

  MotionKeyframe copyWith({int? timestampMs, Offset? position}) {
    return MotionKeyframe(
      timestampMs: timestampMs ?? this.timestampMs,
      position: position ?? this.position,
    );
  }
}

/// Smoothly interpolates a normalized position across sorted [MotionKeyframe]s.
Offset interpolateKeyframes(
  List<MotionKeyframe> keyframes,
  int currentPositionMs,
  Offset fallback,
) {
  if (keyframes.isEmpty) return fallback;
  if (keyframes.length == 1) return keyframes.first.position;

  if (currentPositionMs <= keyframes.first.timestampMs) {
    return keyframes.first.position;
  }
  if (currentPositionMs >= keyframes.last.timestampMs) {
    return keyframes.last.position;
  }

  for (var i = 0; i < keyframes.length - 1; i++) {
    final a = keyframes[i];
    final b = keyframes[i + 1];
    if (currentPositionMs >= a.timestampMs &&
        currentPositionMs <= b.timestampMs) {
      final span = b.timestampMs - a.timestampMs;
      if (span <= 0) return b.position;
      final t = ((currentPositionMs - a.timestampMs) / span).clamp(0.0, 1.0);
      return Offset.lerp(a.position, b.position, t) ?? b.position;
    }
  }
  return keyframes.last.position;
}

/// Inserts or updates a keyframe at [timestampMs] (merging within 90ms so
/// live drag tracking stays compact and smooth).
List<MotionKeyframe> upsertMotionKeyframe(
  List<MotionKeyframe> existing,
  int timestampMs,
  Offset position, {
  int mergeThresholdMs = 90,
}) {
  final next = List<MotionKeyframe>.from(existing);
  final nearIdx = next.indexWhere(
    (k) => (k.timestampMs - timestampMs).abs() <= mergeThresholdMs,
  );
  if (nearIdx != -1) {
    next[nearIdx] = MotionKeyframe(
      timestampMs: timestampMs,
      position: position,
    );
  } else {
    next.add(MotionKeyframe(timestampMs: timestampMs, position: position));
    next.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
  }
  return next;
}

/// Interactive player marker anchored to normalized video coordinates (0..1)
/// with keyframe motion tracking so it moves smoothly with the player.
@immutable
class VideoPlayerMarker {
  VideoPlayerMarker({
    required this.id,
    required this.playerId,
    required this.playerName,
    required this.jerseyNumber,
    required this.position,
    required this.teamSide,
    required this.normalizedPos,
    required this.timestampMs,
    this.taggedSkillName,
    List<MotionKeyframe>? keyframes,
  }) : keyframes = keyframes != null && keyframes.isNotEmpty
            ? keyframes
            : [MotionKeyframe(timestampMs: timestampMs, position: normalizedPos)];

  final String id;
  final String playerId;
  final String playerName;
  final int jerseyNumber;
  final String position;
  final String teamSide; // 'home' or 'away'
  final Offset normalizedPos; // initial normalized position
  final int timestampMs; // initial timestamp
  final String? taggedSkillName;
  final List<MotionKeyframe> keyframes;

  int get startMs => keyframes.first.timestampMs;
  int get endMs => keyframes.last.timestampMs;
  bool get isTracked => keyframes.length > 1;

  Offset positionAt(int currentPositionMs) {
    return interpolateKeyframes(keyframes, currentPositionMs, normalizedPos);
  }

  bool isVisibleAt(int currentPositionMs, {int padBeforeMs = 1500, int padAfterMs = 4000}) {
    // Stays locked on the player until the analyst presses Undo or Clear.
    return currentPositionMs >= (startMs - padBeforeMs);
  }

  VideoPlayerMarker withKeyframeAt(int ms, Offset newPos) {
    return VideoPlayerMarker(
      id: id,
      playerId: playerId,
      playerName: playerName,
      jerseyNumber: jerseyNumber,
      position: position,
      teamSide: teamSide,
      normalizedPos: normalizedPos,
      timestampMs: timestampMs,
      taggedSkillName: taggedSkillName,
      keyframes: upsertMotionKeyframe(keyframes, ms, newPos),
    );
  }
}

/// Lifecycle phases of a dynamic broadcast Spotlight.
enum SpotlightPhase {
  initialFocus, // Focused tightly on the specific player at the start
  movingHidden, // Fades out / disappears as the player begins moving
  returnMovementFocus, // Returns to spotlight the player & highlight their movement
}

/// Visual intensities computed for a [TelestrationTool.spotlight] at a given frame.
@immutable
class SpotlightVisualState {
  const SpotlightVisualState({
    required this.phase,
    required this.opacity,
    required this.dimmerAlpha,
    required this.showMovementTrail,
  });

  final SpotlightPhase phase;
  final double opacity; // 0.0 (hidden) .. 1.0 (full spotlight)
  final double dimmerAlpha; // Pitch surround dimming (0.0 .. 0.55)
  final bool showMovementTrail;
}

/// Geometric or freehand telestration graphic (Spotlight, Arrow, Zone, Freehand)
/// with keyframe motion tracking so it can be dragged and animated with a player.
@immutable
class TelestrationStroke {
  TelestrationStroke({
    required this.id,
    required this.tool,
    required this.color,
    required this.points,
    required this.timestampMs,
    List<MotionKeyframe>? keyframes,
  }) : keyframes = keyframes != null && keyframes.isNotEmpty
            ? keyframes
            : [MotionKeyframe(timestampMs: timestampMs, position: Offset.zero)];

  final String id;
  final TelestrationTool tool;
  final Color color;
  final List<Offset> points; // base normalized (0.0..1.0) geometry
  final int timestampMs;

  /// Keyframed translation deltas `(dx, dy)` in normalized coordinates.
  final List<MotionKeyframe> keyframes;

  int get startMs => keyframes.first.timestampMs;
  int get endMs => keyframes.last.timestampMs;
  bool get isTracked => keyframes.length > 1;

  Offset translationAt(int currentPositionMs) {
    return interpolateKeyframes(keyframes, currentPositionMs, Offset.zero);
  }

  /// Returns the stroke's normalized points translated to [currentPositionMs].
  List<Offset> pointsAt(int currentPositionMs) {
    final delta = translationAt(currentPositionMs);
    if (delta == Offset.zero) return points;
    return [
      for (final p in points)
        Offset(
          (p.dx + delta.dx).clamp(0.0, 1.0),
          (p.dy + delta.dy).clamp(0.0, 1.0),
        ),
    ];
  }

  /// Visual center of the stroke at [currentPositionMs] (used for hit-testing & trails).
  Offset centerAt(int currentPositionMs) {
    final pts = pointsAt(currentPositionMs);
    if (pts.isEmpty) return Offset.zero;
    if (tool == TelestrationTool.spotlight) return pts.last;
    var sx = 0.0;
    var sy = 0.0;
    for (final p in pts) {
      sx += p.dx;
      sy += p.dy;
    }
    return Offset(sx / pts.length, sy / pts.length);
  }

  bool isVisibleAt(int currentPositionMs, {int padBeforeMs = 1500, int padAfterMs = 4000}) {
    // Stays locked on the player until the analyst presses Undo or Clear.
    return currentPositionMs >= (startMs - padBeforeMs);
  }

  /// Computes the 3-phase cinematic broadcast Spotlight state:
  /// 1. **Initial Focus**: locks onto the specific player with dimmed pitch surround.
  /// 2. **Disappears While Moving**: fades out cleanly as the player starts running.
  /// 3. **Returns on Movement**: smoothly fades back in on the player's new
  ///    position and illuminates their movement trajectory.
  SpotlightVisualState spotlightStateAt(
    int currentPositionMs, {
    bool isDragging = false,
    bool continuousTracking = false,
  }) {
    // Always keep 100% visible while dragging, placing, or live auto-tracking.
    if (isDragging || continuousTracking || keyframes.length < 2) {
      return SpotlightVisualState(
        phase: SpotlightPhase.initialFocus,
        opacity: 1.0,
        dimmerAlpha: 0.0,
        showMovementTrail: keyframes.length > 1,
      );
    }

    final span = (endMs - startMs).clamp(1, 1 << 30);
    final t = (currentPositionMs - startMs) / span;

    // Phase 1: Initial Focus on the specific player (t <= 0.16)
    if (t <= 0.16) {
      return const SpotlightVisualState(
        phase: SpotlightPhase.initialFocus,
        opacity: 1.0,
        dimmerAlpha: 0.52,
        showMovementTrail: false,
      );
    }

    // Fade-out transition as the player begins moving (0.16 < t < 0.28)
    if (t < 0.28) {
      final fadeOut = (1.0 - ((t - 0.16) / 0.12)).clamp(0.0, 1.0);
      return SpotlightVisualState(
        phase: SpotlightPhase.movingHidden,
        opacity: fadeOut,
        dimmerAlpha: 0.52 * fadeOut,
        showMovementTrail: false,
      );
    }

    // Phase 2: Disappeared during mid-movement (0.28 <= t <= 0.48)
    if (t <= 0.48) {
      return const SpotlightVisualState(
        phase: SpotlightPhase.movingHidden,
        opacity: 0.0,
        dimmerAlpha: 0.0,
        showMovementTrail: false,
      );
    }

    // Fade-in return to spotlight the player's movement (0.48 < t < 0.62)
    if (t < 0.62) {
      final fadeIn = ((t - 0.48) / 0.14).clamp(0.0, 1.0);
      return SpotlightVisualState(
        phase: SpotlightPhase.returnMovementFocus,
        opacity: fadeIn,
        dimmerAlpha: 0.46 * fadeIn,
        showMovementTrail: true,
      );
    }

    // Phase 3: Full return focus spotlighting the player's movement & end hold
    return const SpotlightVisualState(
      phase: SpotlightPhase.returnMovementFocus,
      opacity: 1.0,
      dimmerAlpha: 0.46,
      showMovementTrail: true,
    );
  }

  TelestrationStroke withTranslationAt(int ms, Offset translationDelta) {
    return TelestrationStroke(
      id: id,
      tool: tool,
      color: color,
      points: points,
      timestampMs: timestampMs,
      keyframes: upsertMotionKeyframe(keyframes, ms, translationDelta),
    );
  }
}
