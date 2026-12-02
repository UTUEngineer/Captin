import 'dart:math' as math;

import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/video_analysis/domain/video_annotation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Interactive motion-tracked telestration & player-tagging overlay.
///
/// Key capabilities:
/// - **Movable & In Motion**: Drag any Player Tag, Spotlight, Arrow, Zone Box,
///   or Freehand graphic at any timestamp (paused OR while playing in slow-mo)
///   to record smooth motion keyframes. On playback, every graphic glides at
///   60fps following the player!
/// - **Broadcast Spotlight**: Renders an animated vertical light cone + pulsing
///   ground ring under the player's feet plus a subtle motion trajectory trail.
class LiveVideoTelestrationOverlay extends ConsumerStatefulWidget {
  const LiveVideoTelestrationOverlay({
    super.key,
    required this.currentPositionMs,
    required this.isPlaying,
    required this.onPauseVideoRequested,
    required this.activeTool,
    required this.activeColor,
    required this.markers,
    required this.strokes,
    required this.onMarkerAdded,
    required this.onMarkerUpdated,
    required this.onStrokeAdded,
    required this.onStrokeUpdated,
  });

  final int currentPositionMs;
  final bool isPlaying;
  final VoidCallback onPauseVideoRequested;
  final TelestrationTool activeTool;
  final Color activeColor;
  final List<VideoPlayerMarker> markers;
  final List<TelestrationStroke> strokes;
  final ValueChanged<VideoPlayerMarker> onMarkerAdded;
  final ValueChanged<VideoPlayerMarker> onMarkerUpdated;
  final ValueChanged<TelestrationStroke> onStrokeAdded;
  final ValueChanged<TelestrationStroke> onStrokeUpdated;

  @override
  ConsumerState<LiveVideoTelestrationOverlay> createState() =>
      _LiveVideoTelestrationOverlayState();
}

class _LiveVideoTelestrationOverlayState
    extends ConsumerState<LiveVideoTelestrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  List<Offset> _currentNormalizedPoints = [];

  // Active drag-to-move / motion-tracking state
  String? _draggingMarkerId;
  String? _draggingStrokeId;
  Offset? _dragStartNorm;
  Offset _dragStartStrokeTranslation = Offset.zero;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Offset _toNormalized(Offset localPos, Size size) {
    if (size.width <= 0 || size.height <= 0) return Offset.zero;
    return Offset(
      (localPos.dx / size.width).clamp(0.0, 1.0),
      (localPos.dy / size.height).clamp(0.0, 1.0),
    );
  }

  /// Finds the nearest visible marker within a generous touch radius.
  VideoPlayerMarker? _hitTestMarker(
    Offset localPos,
    Size size,
    List<VideoPlayerMarker> visibleMarkers,
  ) {
    VideoPlayerMarker? best;
    var bestDist = 48.0;
    for (final m in visibleMarkers.reversed) {
      final pos = m.positionAt(widget.currentPositionMs);
      final px = Offset(pos.dx * size.width, pos.dy * size.height);
      final d = (localPos - px).distance;
      if (d < bestDist) {
        bestDist = d;
        best = m;
      }
    }
    return best;
  }

  /// Finds the nearest visible stroke (Spotlight, Arrow, Zone, Freehand).
  TelestrationStroke? _hitTestStroke(
    Offset localPos,
    Size size,
    List<TelestrationStroke> visibleStrokes,
  ) {
    TelestrationStroke? best;
    var bestDist = 54.0;
    for (final s in visibleStrokes.reversed) {
      final center = s.centerAt(widget.currentPositionMs);
      final px = Offset(center.dx * size.width, center.dy * size.height);
      final d = (localPos - px).distance;
      if (d < bestDist) {
        bestDist = d;
        best = s;
      }
    }
    return best;
  }

  Future<void> _handleTagPlayerTap(Offset normalizedPos) async {
    widget.onPauseVideoRequested();
    HapticFeedback.selectionClick();

    final statsState = ref.read(playerStatsProvider);
    final players = statsState.players;
    final activeSkill = statsState.activeSkill;

    if (players.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add players or seed 11v11 squads first to tag players on video.',
          ),
        ),
      );
      return;
    }

    final selectedPlayer = await showModalBottomSheet<PlayerManualStats>(
      context: context,
      backgroundColor: const Color(0xFF141824),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _QuickPlayerPickerSheet(players: players),
    );

    if (selectedPlayer == null || !mounted) return;

    String? loggedSkillName;
    if (activeSkill != null) {
      ref
          .read(playerStatsProvider.notifier)
          .recordSkillClick(selectedPlayer.id, activeSkill.id);
      loggedSkillName = activeSkill.name;
    }

    final marker = VideoPlayerMarker(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      playerId: selectedPlayer.id,
      playerName: selectedPlayer.name,
      jerseyNumber: selectedPlayer.jerseyNumber,
      position: selectedPlayer.position,
      teamSide: selectedPlayer.teamSide,
      normalizedPos: normalizedPos,
      timestampMs: widget.currentPositionMs,
      taggedSkillName: loggedSkillName,
    );
    setState(() => _selectedId = marker.id);
    widget.onMarkerAdded(marker);
  }

  void _onPanStart(
    DragStartDetails details,
    Size size,
    List<VideoPlayerMarker> visibleMarkers,
    List<TelestrationStroke> visibleStrokes,
  ) {
    final norm = _toNormalized(details.localPosition, size);

    // 1. In Move/Track or Select/Tag mode, allow grabbing ANY visible marker or stroke
    //    WITHOUT pausing the video so the analyst can live-track a running player!
    if (widget.activeTool == TelestrationTool.moveAndTrack ||
        widget.activeTool == TelestrationTool.selectAndTag) {
      final hitMarker = _hitTestMarker(details.localPosition, size, visibleMarkers);
      if (hitMarker != null) {
        HapticFeedback.selectionClick();
        setState(() {
          _draggingMarkerId = hitMarker.id;
          _draggingStrokeId = null;
          _selectedId = hitMarker.id;
          _dragStartNorm = norm;
        });
        return;
      }

      final hitStroke = _hitTestStroke(details.localPosition, size, visibleStrokes);
      if (hitStroke != null) {
        HapticFeedback.selectionClick();
        setState(() {
          _draggingStrokeId = hitStroke.id;
          _draggingMarkerId = null;
          _selectedId = hitStroke.id;
          _dragStartNorm = norm;
          _dragStartStrokeTranslation =
              hitStroke.translationAt(widget.currentPositionMs);
        });
        return;
      }
      return;
    }

    // 2. Drawing a brand-new Spotlight, Arrow, Freehand, or Zone Box
    //    Note: for Spotlight, if the user grabs an existing spotlight, let them drag it!
    if (widget.activeTool == TelestrationTool.spotlight) {
      final hitStroke = _hitTestStroke(details.localPosition, size, visibleStrokes);
      if (hitStroke != null && hitStroke.tool == TelestrationTool.spotlight) {
        setState(() {
          _draggingStrokeId = hitStroke.id;
          _draggingMarkerId = null;
          _selectedId = hitStroke.id;
          _dragStartNorm = norm;
          _dragStartStrokeTranslation =
              hitStroke.translationAt(widget.currentPositionMs);
        });
        return;
      }
    }

    widget.onPauseVideoRequested();
    setState(() {
      _currentNormalizedPoints = [norm];
    });
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    final norm = _toNormalized(details.localPosition, size);

    // Live-tracking a Player Marker
    if (_draggingMarkerId != null) {
      final marker = widget.markers
          .cast<VideoPlayerMarker?>()
          .firstWhere((m) => m?.id == _draggingMarkerId, orElse: () => null);
      if (marker != null) {
        widget.onMarkerUpdated(
          marker.withKeyframeAt(widget.currentPositionMs, norm),
        );
      }
      return;
    }

    // Live-tracking a Stroke (Spotlight / Arrow / Zone / Freehand)
    if (_draggingStrokeId != null && _dragStartNorm != null) {
      final stroke = widget.strokes
          .cast<TelestrationStroke?>()
          .firstWhere((s) => s?.id == _draggingStrokeId, orElse: () => null);
      if (stroke != null) {
        final delta = _dragStartStrokeTranslation + (norm - _dragStartNorm!);
        widget.onStrokeUpdated(
          stroke.withTranslationAt(widget.currentPositionMs, delta),
        );
      }
      return;
    }

    // Continuing a new stroke drawing
    if (_currentNormalizedPoints.isNotEmpty) {
      setState(() {
        _currentNormalizedPoints.add(norm);
      });
    }
  }

  void _onPanEnd(DragEndDetails details) {
    if (_draggingMarkerId != null || _draggingStrokeId != null) {
      setState(() {
        _draggingMarkerId = null;
        _draggingStrokeId = null;
        _dragStartNorm = null;
      });
      return;
    }

    if (_currentNormalizedPoints.isEmpty) return;
    final created = TelestrationStroke(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      tool: widget.activeTool,
      color: widget.activeColor,
      points: List.of(_currentNormalizedPoints),
      timestampMs: widget.currentPositionMs,
    );
    setState(() {
      _selectedId = created.id;
      _currentNormalizedPoints = [];
    });
    widget.onStrokeAdded(created);
  }

  @override
  Widget build(BuildContext context) {
    final visibleMarkers = widget.markers
        .where((m) => m.isVisibleAt(widget.currentPositionMs))
        .toList();
    final visibleStrokes = widget.strokes
        .where((s) => s.isVisibleAt(widget.currentPositionMs))
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) {
            final norm = _toNormalized(details.localPosition, size);
            // Tap on Spotlight tool quickly drops a movable Spotlight right on the player!
            if (widget.activeTool == TelestrationTool.spotlight) {
              final hit = _hitTestStroke(details.localPosition, size, visibleStrokes);
              if (hit != null) {
                setState(() => _selectedId = hit.id);
                return;
              }
              final created = TelestrationStroke(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                tool: TelestrationTool.spotlight,
                color: widget.activeColor,
                points: [norm],
                timestampMs: widget.currentPositionMs,
              );
              setState(() => _selectedId = created.id);
              widget.onStrokeAdded(created);
              return;
            }

            if (widget.activeTool == TelestrationTool.selectAndTag) {
              final hitMarker =
                  _hitTestMarker(details.localPosition, size, visibleMarkers);
              if (hitMarker != null) {
                setState(() => _selectedId = hitMarker.id);
                return;
              }
              _handleTagPlayerTap(norm);
            }
          },
          onPanStart: (d) =>
              _onPanStart(d, size, visibleMarkers, visibleStrokes),
          onPanUpdate: (d) => _onPanUpdate(d, size),
          onPanEnd: _onPanEnd,
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              final pulse = _pulseController.value;
              return Stack(
                children: [
                  // 1. Animated strokes, broadcast spotlights, and motion trails
                  CustomPaint(
                    size: size,
                    painter: _TelestrationPainter(
                      strokes: visibleStrokes,
                      markers: visibleMarkers,
                      currentPositionMs: widget.currentPositionMs,
                      activePoints: _currentNormalizedPoints,
                      activeTool: widget.activeTool,
                      activeColor: widget.activeColor,
                      selectedId: _selectedId,
                      draggingStrokeId: _draggingStrokeId,
                      pulsePhase: pulse,
                    ),
                  ),

                  // 2. Movable & motion-tracked Player Tags with broadcast ring
                  ...visibleMarkers.map((marker) {
                    final pos = marker.positionAt(widget.currentPositionMs);
                    final left = pos.dx * size.width;
                    final top = pos.dy * size.height;
                    final isHome = marker.teamSide == 'home';
                    final badgeColor = isHome
                        ? const Color(0xFF1E88E5)
                        : const Color(0xFFE53935);
                    final isSelected = _selectedId == marker.id;
                    final ringPulse = 1.0 + math.sin(pulse * math.pi * 2) * 0.1;

                    return Positioned(
                      left: (left - 50)
                          .clamp(6.0, (size.width - 104).clamp(6.0, double.infinity)),
                      top: (top - 64)
                          .clamp(6.0, (size.height - 74).clamp(6.0, double.infinity)),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.86),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.greenAccent
                                    : Colors.amberAccent,
                                width: isSelected ? 1.8 : 1.2,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${marker.position} #${marker.jerseyNumber}',
                                      style: const TextStyle(
                                        color: Colors.amberAccent,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    if (marker.isTracked) ...[
                                      const SizedBox(width: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 0.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.greenAccent
                                              .withValues(alpha: 0.25),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          '${marker.keyframes.length}KF',
                                          style: const TextStyle(
                                            color: Colors.greenAccent,
                                            fontSize: 8,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (marker.taggedSkillName != null)
                                  Text(
                                    '+1 ${marker.taggedSkillName}',
                                    style: const TextStyle(
                                      color: Colors.greenAccent,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Pulsing broadcast ground ring under player's feet
                          Transform.scale(
                            scale: ringPulse,
                            child: Container(
                              width: 42,
                              height: 16,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: badgeColor,
                                  width: 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: badgeColor.withValues(alpha: 0.75),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  // 3. Live drag-tracking HUD pill while dragging
                  if (_draggingMarkerId != null || _draggingStrokeId != null)
                    Positioned(
                      top: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.greenAccent),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.my_location_rounded,
                                size: 14,
                                color: Colors.greenAccent,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                widget.isPlaying
                                    ? 'LIVE MOTION TRACKING...'
                                    : 'KEYFRAME UPDATED (DRAG TO TRACK)',
                                style: const TextStyle(
                                  color: Colors.greenAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _QuickPlayerPickerSheet extends StatelessWidget {
  const _QuickPlayerPickerSheet({required this.players});

  final List<PlayerManualStats> players;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Player to Tag & Log Skill (+1):',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 240,
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  childAspectRatio: 1.25,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: players.length,
                itemBuilder: (ctx, idx) {
                  final p = players[idx];
                  final color =
                      p.isHomeTeam ? AppColors.homeTeam : AppColors.awayTeam;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.pop(ctx, p),
                    child: Container(
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: color),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            p.position,
                            style: const TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '#${p.jerseyNumber}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TelestrationPainter extends CustomPainter {
  _TelestrationPainter({
    required this.strokes,
    required this.markers,
    required this.currentPositionMs,
    required this.activePoints,
    required this.activeTool,
    required this.activeColor,
    required this.selectedId,
    required this.draggingStrokeId,
    required this.pulsePhase,
  });

  final List<TelestrationStroke> strokes;
  final List<VideoPlayerMarker> markers;
  final int currentPositionMs;
  final List<Offset> activePoints;
  final TelestrationTool activeTool;
  final Color activeColor;
  final String? selectedId;
  final String? draggingStrokeId;
  final double pulsePhase;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw subtle motion trails for tracked player markers
    for (final marker in markers) {
      if (marker.keyframes.length > 1) {
        _drawMotionTrail(
          canvas,
          size,
          marker.keyframes.map((k) => k.position).toList(),
          marker.teamSide == 'home'
              ? const Color(0xFF1E88E5)
              : const Color(0xFFE53935),
        );
      }
    }

    // Draw tracked strokes at their interpolated positions
    for (final stroke in strokes) {
      if (stroke.tool == TelestrationTool.spotlight) {
        final visual = stroke.spotlightStateAt(
          currentPositionMs,
          isDragging: stroke.id == draggingStrokeId,
          continuousTracking: true,
        );

        // During Phase 2 (movingHidden with opacity == 0), skip drawing so
        // the spotlight cleanly disappears while the player moves!
        if (visual.opacity <= 0.01) continue;

        // During Phase 3 (returnMovementFocus), illuminate the player's
        // movement trail from their start point up to their current spot!
        if (visual.showMovementTrail &&
            stroke.keyframes.length > 1 &&
            stroke.points.isNotEmpty) {
          final baseCenter = stroke.points.last;
          final currentPos = baseCenter + stroke.translationAt(currentPositionMs);
          final trailPoints = <Offset>[
            for (final k in stroke.keyframes)
              if (k.timestampMs <= currentPositionMs) baseCenter + k.position,
            currentPos,
          ];
          _drawMotionTrail(
            canvas,
            size,
            trailPoints,
            stroke.color,
            alpha: 0.78 * visual.opacity,
            strokeWidth: 3.0,
          );
        }

        _drawSingleStroke(
          canvas,
          size,
          stroke.pointsAt(currentPositionMs),
          stroke.tool,
          stroke.color,
          isSelected: stroke.id == selectedId,
          spotlightVisual: visual,
        );
        continue;
      }

      if (stroke.keyframes.length > 1 && stroke.points.isNotEmpty) {
        final baseCenter = stroke.points.first;
        _drawMotionTrail(
          canvas,
          size,
          stroke.keyframes.map((k) => baseCenter + k.position).toList(),
          stroke.color,
        );
      }

      _drawSingleStroke(
        canvas,
        size,
        stroke.pointsAt(currentPositionMs),
        stroke.tool,
        stroke.color,
        isSelected: stroke.id == selectedId,
      );
    }

    if (activePoints.isNotEmpty) {
      _drawSingleStroke(
        canvas,
        size,
        activePoints,
        activeTool,
        activeColor,
      );
    }
  }

  void _drawMotionTrail(
    Canvas canvas,
    Size size,
    List<Offset> normPath,
    Color color, {
    double alpha = 0.4,
    double strokeWidth = 2.0,
  }) {
    if (normPath.length < 2) return;
    final trailPaint = Paint()
      ..color = color.withValues(alpha: alpha)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(normPath.first.dx * size.width, normPath.first.dy * size.height);
    for (var i = 1; i < normPath.length; i++) {
      path.lineTo(normPath[i].dx * size.width, normPath[i].dy * size.height);
    }
    canvas.drawPath(path, trailPaint);
  }

  void _drawSingleStroke(
    Canvas canvas,
    Size size,
    List<Offset> normPoints,
    TelestrationTool tool,
    Color color, {
    bool isSelected = false,
    SpotlightVisualState? spotlightVisual,
  }) {
    if (normPoints.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = isSelected ? 4.0 : 3.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final pts = normPoints
        .map((p) => Offset(p.dx * size.width, p.dy * size.height))
        .toList();

    switch (tool) {
      case TelestrationTool.freehand:
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (var i = 1; i < pts.length; i++) {
          path.lineTo(pts[i].dx, pts[i].dy);
        }
        canvas.drawPath(path, paint);

      case TelestrationTool.arrow:
        if (pts.length >= 2) {
          final start = pts.first;
          final end = pts.last;
          final vec = end - start;
          final len = vec.distance;
          if (len > 4) {
            final dir = vec / len;
            final perp = Offset(-dir.dy, dir.dx);
            final headLen = (len * 0.22).clamp(16.0, 26.0);
            final shaftHalfW = isSelected ? 5.5 : 4.5;
            final headHalfW = shaftHalfW * 2.4;
            final base = end - dir * headLen;

            // Bold broadcast polygon arrow (matches FIFA Club World Cup TV style)
            final arrowPath = Path()
              ..moveTo(start.dx + perp.dx * shaftHalfW, start.dy + perp.dy * shaftHalfW)
              ..lineTo(base.dx + perp.dx * shaftHalfW, base.dy + perp.dy * shaftHalfW)
              ..lineTo(base.dx + perp.dx * headHalfW, base.dy + perp.dy * headHalfW)
              ..lineTo(end.dx, end.dy)
              ..lineTo(base.dx - perp.dx * headHalfW, base.dy - perp.dy * headHalfW)
              ..lineTo(base.dx - perp.dx * shaftHalfW, base.dy - perp.dy * shaftHalfW)
              ..lineTo(start.dx - perp.dx * shaftHalfW, start.dy - perp.dy * shaftHalfW)
              ..close();

            canvas.drawPath(
              arrowPath,
              Paint()
                ..color = color
                ..style = PaintingStyle.fill,
            );
            canvas.drawPath(
              arrowPath,
              Paint()
                ..color = Colors.black.withValues(alpha: 0.85)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.6
                ..strokeJoin = StrokeJoin.round,
            );
          }
        }

      case TelestrationTool.spotlight:
        final visual = spotlightVisual ??
            const SpotlightVisualState(
              phase: SpotlightPhase.initialFocus,
              opacity: 1.0,
              dimmerAlpha: 0.0,
              showMovementTrail: false,
            );
        final alpha = visual.opacity.clamp(0.0, 1.0);
        if (alpha <= 0.01) return;

        final center = pts.last;
        final baseRadius =
            pts.length > 1 ? (pts.last - pts.first).distance : 26.0;
        final r = baseRadius.clamp(20.0, 64.0);
        final pulseScale = 1.0 + math.sin(pulsePhase * math.pi * 2) * 0.05;
        final ovalW = r * 1.9 * pulseScale;
        final ovalH = r * 0.62 * pulseScale;

        // 1. Vertical straight-sided broadcast light pillar (pitch stays bright!)
        final beamHeight = (r * 4.8).clamp(95.0, size.height * 0.58);
        final pillarW = ovalW * 0.78;
        final pillarRect = Rect.fromLTWH(
          center.dx - pillarW / 2,
          center.dy - beamHeight,
          pillarW,
          beamHeight,
        );
        // Vertical warm-white / color glow column fading softly upward
        canvas.drawRect(
          pillarRect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              stops: const [0.0, 0.55, 1.0],
              colors: [
                Color.lerp(color, const Color(0xFFFFF3D6), 0.65)!
                    .withValues(alpha: 0.42 * alpha),
                Color.lerp(color, const Color(0xFFFFF3D6), 0.78)!
                    .withValues(alpha: 0.20 * alpha),
                Colors.white.withValues(alpha: 0.0),
              ],
            ).createShader(pillarRect),
        );
        // Subtle vertical side rays inside the pillar (TV broadcast polish)
        for (final side in [-0.46, 0.46]) {
          final x = center.dx + pillarW * side;
          canvas.drawLine(
            Offset(x, center.dy - ovalH * 0.25),
            Offset(x, center.dy - beamHeight * 0.92),
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.40 * alpha),
                  Colors.white.withValues(alpha: 0.0),
                ],
              ).createShader(pillarRect)
              ..strokeWidth = 1.4,
          );
        }

        // 2. Perspective ground disc under the player's feet (bold color fill)
        final groundOval = Rect.fromCenter(
          center: center,
          width: ovalW,
          height: ovalH,
        );
        canvas.drawOval(
          groundOval,
          Paint()
            ..color = color.withValues(alpha: 0.62 * alpha)
            ..style = PaintingStyle.fill,
        );

        // 3. Crisp bright WHITE outer ring (exact broadcast look)
        canvas.drawOval(
          groundOval,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.95 * alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSelected ? 3.2 : 2.3,
        );
        // Subtle outer echo ring
        canvas.drawOval(
          Rect.fromCenter(
            center: center,
            width: ovalW * 1.18,
            height: ovalH * 1.18,
          ),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.35 * alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );

      case TelestrationTool.zoneBox:
        if (pts.length >= 2) {
          final rect = Rect.fromPoints(pts.first, pts.last);
          canvas.drawRect(
            rect,
            Paint()
              ..color = color.withValues(alpha: 0.20)
              ..style = PaintingStyle.fill,
          );
          canvas.drawRect(rect, paint);
        }

      case TelestrationTool.selectAndTag:
      case TelestrationTool.moveAndTrack:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _TelestrationPainter oldDelegate) => true;
}
