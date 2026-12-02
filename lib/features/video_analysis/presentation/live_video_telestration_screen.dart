import 'package:captain/core/router/app_router.dart';
import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/presentation/widgets/weekly_export_sheet.dart';
import 'package:captain/features/video_analysis/data/video_controller_factory.dart';
import 'package:captain/features/video_analysis/data/video_player_tracker.dart';
import 'package:captain/features/video_analysis/domain/video_annotation.dart';
import 'package:captain/features/video_analysis/presentation/widgets/live_video_telestration_overlay.dart';
import 'package:captain/features/video_analysis/presentation/widgets/video_analysis_toolbox.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

/// Offline-ready Live Video Telestration & Player Skill Tagging Studio.
///
/// Pick any match clip from the device, pause/slow-mo, draw tactical graphics
/// (spotlights, arrows, freehand, zone boxes), and tap any player to tag them
/// with a broadcast graphic while logging `+1` skill straight into
/// [playerStatsProvider] (updating Live Overall, Team Overall & Supabase).
class LiveVideoTelestrationScreen extends ConsumerStatefulWidget {
  const LiveVideoTelestrationScreen({super.key});

  @override
  ConsumerState<LiveVideoTelestrationScreen> createState() =>
      _LiveVideoTelestrationScreenState();
}

class _LiveVideoTelestrationScreenState
    extends ConsumerState<LiveVideoTelestrationScreen>
    with SingleTickerProviderStateMixin {
  VideoPlayerController? _videoController;
  void Function()? _videoCleanup;
  String? _videoFileName;
  bool _isLoadingVideo = false;
  double _playbackSpeed = 1.0;

  // 60fps interpolated video clock + real-time visual player tracker
  late final Ticker _smoothTicker;
  final LiveVideoPlayerTracker _tracker = LiveVideoPlayerTracker();
  int _lastSyncedVideoMs = 0;
  DateTime _lastSyncedWallTime = DateTime.now();
  int _smoothPositionMs = 0;

  TelestrationTool _activeTool = TelestrationTool.spotlight;
  Color _activeColor = Colors.redAccent;

  final List<VideoPlayerMarker> _markers = [];
  final List<TelestrationStroke> _strokes = [];
  final List<String> _undoOrder = []; // 'marker' or 'stroke'

  @override
  void initState() {
    super.initState();
    _smoothTicker = createTicker(_onSmoothTick);
  }

  @override
  void dispose() {
    _smoothTicker.dispose();
    _tracker.dispose();
    _videoController?.removeListener(_onVideoTick);
    _videoController?.dispose();
    _videoCleanup?.call();
    super.dispose();
  }

  void _onSmoothTick(Duration _) {
    final c = _videoController;
    if (c == null || !c.value.isInitialized) return;
    if (!c.value.isPlaying) {
      if (_smoothTicker.isActive) _smoothTicker.stop();
      return;
    }
    final elapsedWallMs =
        DateTime.now().difference(_lastSyncedWallTime).inMilliseconds;
    final estimated =
        (_lastSyncedVideoMs + (elapsedWallMs * _playbackSpeed).round())
            .clamp(0, _durationMs);

    // Run real-time pixel template tracking on the active video frame!
    final trackedPositions = _tracker.trackFrame();
    var didTrackUpdate = false;

    if (trackedPositions.isNotEmpty) {
      for (var i = 0; i < _strokes.length; i++) {
        final s = _strokes[i];
        final newPos = trackedPositions[s.id];
        if (newPos != null && s.points.isNotEmpty) {
          final baseFoot = s.points.last;
          final delta = newPos - baseFoot;
          _strokes[i] = s.withTranslationAt(estimated, delta);
          didTrackUpdate = true;
        }
      }
      for (var i = 0; i < _markers.length; i++) {
        final m = _markers[i];
        final newPos = trackedPositions[m.id];
        if (newPos != null) {
          _markers[i] = m.withKeyframeAt(estimated, newPos);
          didTrackUpdate = true;
        }
      }
    }

    if ((estimated != _smoothPositionMs || didTrackUpdate) && mounted) {
      setState(() => _smoothPositionMs = estimated);
    }
  }

  void _onVideoTick() {
    final c = _videoController;
    if (c == null || !c.value.isInitialized) return;
    final posMs = c.value.position.inMilliseconds;
    _lastSyncedVideoMs = posMs;
    _lastSyncedWallTime = DateTime.now();
    _smoothPositionMs = posMs;

    if (c.value.isPlaying && !_smoothTicker.isActive) {
      _smoothTicker.start();
    } else if (!c.value.isPlaying && _smoothTicker.isActive) {
      _smoothTicker.stop();
    }

    if (mounted) setState(() {});
  }

  Future<void> _pickAndLoadVideo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mp4', 'mov', 'mkv'],
      allowMultiple: false,
      withData: kIsWeb,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.single;
    if (!kIsWeb && (picked.path == null || picked.path!.isEmpty)) return;
    if (kIsWeb && (picked.bytes == null || picked.bytes!.isEmpty)) return;

    setState(() => _isLoadingVideo = true);

    final old = _videoController;
    final oldCleanup = _videoCleanup;
    old?.removeListener(_onVideoTick);
    await old?.dispose();
    oldCleanup?.call();

    try {
      final ext = (picked.extension ?? 'mp4').toLowerCase();
      final mime = switch (ext) {
        'mov' => 'video/quicktime',
        'mkv' => 'video/x-matroska',
        _ => 'video/mp4',
      };
      final created = createVideoPlayerController(
        filePath: kIsWeb ? null : picked.path,
        bytes: picked.bytes,
        mimeType: mime,
      );
      final controller = created.controller;
      await controller.initialize();
      await controller.setPlaybackSpeed(_playbackSpeed);
      controller.addListener(_onVideoTick);
      if (!mounted) {
        await controller.dispose();
        created.cleanup?.call();
        return;
      }
      setState(() {
        _videoController = controller;
        _videoCleanup = created.cleanup;
        _videoFileName = picked.name;
        _isLoadingVideo = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _videoController = null;
        _videoCleanup = null;
        _isLoadingVideo = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load video: $e')),
      );
    }
  }

  int get _currentPositionMs => _smoothPositionMs;

  int get _durationMs =>
      _videoController?.value.duration.inMilliseconds ?? 0;

  bool get _isPlaying => _videoController?.value.isPlaying ?? false;

  void _togglePlay() {
    final c = _videoController;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      c.pause();
    } else {
      c.play();
    }
    setState(() {});
  }

  void _seekRelative(int deltaSeconds) {
    final c = _videoController;
    if (c == null || !c.value.isInitialized) return;
    final targetMs = (_currentPositionMs + deltaSeconds * 1000)
        .clamp(0, _durationMs);
    c.seekTo(Duration(milliseconds: targetMs));
  }

  void _setSpeed(double speed) {
    setState(() => _playbackSpeed = speed);
    _videoController?.setPlaybackSpeed(speed);
  }

  void _undoAnnotation() {
    if (_undoOrder.isEmpty) return;
    setState(() {
      final last = _undoOrder.removeLast();
      if (last == 'marker' && _markers.isNotEmpty) {
        final removed = _markers.removeLast();
        _tracker.unregisterTarget(removed.id);
      } else if (last == 'stroke' && _strokes.isNotEmpty) {
        final removed = _strokes.removeLast();
        _tracker.unregisterTarget(removed.id);
      }
    });
  }

  void _clearAnnotations() {
    setState(() {
      _markers.clear();
      _strokes.clear();
      _undoOrder.clear();
      _tracker.clear();
    });
  }

  String _formatMs(int ms) {
    final totalSec = ms ~/ 1000;
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildTelestrationOverlay() {
    return LiveVideoTelestrationOverlay(
      currentPositionMs: _currentPositionMs,
      isPlaying: _isPlaying,
      onPauseVideoRequested: () {
        if (_isPlaying) {
          _videoController?.pause();
          setState(() {});
        }
      },
      activeTool: _activeTool,
      activeColor: _activeColor,
      markers: _markers,
      strokes: _strokes,
      onMarkerAdded: (m) {
        _tracker.registerTarget(m.id, m.normalizedPos);
        setState(() {
          _markers.add(m);
          _undoOrder.add('marker');
        });
      },
      onMarkerUpdated: (updated) {
        _tracker.registerTarget(
          updated.id,
          updated.positionAt(_currentPositionMs),
        );
        setState(() {
          final idx = _markers.indexWhere((m) => m.id == updated.id);
          if (idx != -1) _markers[idx] = updated;
        });
      },
      onStrokeAdded: (s) {
        if (s.tool == TelestrationTool.spotlight && s.points.isNotEmpty) {
          _tracker.registerTarget(s.id, s.points.last);
        }
        setState(() {
          _strokes.add(s);
          _undoOrder.add('stroke');
        });
      },
      onStrokeUpdated: (updated) {
        if (updated.tool == TelestrationTool.spotlight &&
            updated.points.isNotEmpty) {
          _tracker.registerTarget(
            updated.id,
            updated.centerAt(_currentPositionMs),
          );
        }
        setState(() {
          final idx = _strokes.indexWhere((s) => s.id == updated.id);
          if (idx != -1) _strokes[idx] = updated;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(playerStatsProvider.select((s) => s.homeTeamSummary));
    final away = ref.watch(playerStatsProvider.select((s) => s.awayTeamSummary));
    final controller = _videoController;
    final isReady = controller != null && controller.value.isInitialized;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_videoFileName ?? 'Live Video Telestration'),
        actions: [
          IconButton(
            tooltip: 'Open 2-Team Skill Playground',
            onPressed: () => context.push(AppRoutes.dualPlayground),
            icon: const Icon(Icons.sports_soccer_rounded),
          ),
          IconButton(
            tooltip: 'Weekly Data Export',
            onPressed: () => WeeklyExportSheet.show(context),
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Column(
            children: [
              // Live Home vs Away Overall scoreboard strip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'HOME OVR ${home.averagePlayerOverall.toStringAsFixed(1)} (${home.totalSkillClicks})',
                      style: const TextStyle(
                        color: AppColors.homeTeam,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      'Tags: ${_markers.length} • Drawings: ${_strokes.length}',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      'AWAY OVR ${away.averagePlayerOverall.toStringAsFixed(1)} (${away.totalSkillClicks})',
                      style: const TextStyle(
                        color: AppColors.awayTeam,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Video Stage + 1:1 Pixel-Aligned Telestration & Auto-Tracking Overlay
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    color: Colors.black,
                    child: _isLoadingVideo
                        ? const Center(child: CircularProgressIndicator())
                        : isReady
                            ? Center(
                                child: AspectRatio(
                                  aspectRatio: controller.value.aspectRatio,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      VideoPlayer(controller),
                                      _buildTelestrationOverlay(),
                                    ],
                                  ),
                                ),
                              )
                            : Stack(
                                fit: StackFit.expand,
                                children: [
                                  Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.video_call_outlined,
                                          size: 56,
                                          color: Colors.white
                                              .withValues(alpha: 0.45),
                                        ),
                                        const SizedBox(height: 10),
                                        const Text(
                                          'Upload a match clip to spotlight & auto-track players',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        FilledButton.icon(
                                          onPressed: _pickAndLoadVideo,
                                          icon: const Icon(
                                            Icons.upload_file_rounded,
                                          ),
                                          label: const Text(
                                            'Choose Match Video',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  _buildTelestrationOverlay(),
                                ],
                              ),
                  ),
                ),
              ),

              // Scrubber timeline when video is loaded
              if (isReady && _durationMs > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Text(
                        _formatMs(_currentPositionMs),
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: _currentPositionMs
                              .clamp(0, _durationMs)
                              .toDouble(),
                          min: 0,
                          max: _durationMs.toDouble(),
                          onChanged: (v) => controller.seekTo(
                            Duration(milliseconds: v.round()),
                          ),
                        ),
                      ),
                      Text(
                        _formatMs(_durationMs),
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox(height: 8),

              // Toolbox
              VideoAnalysisToolbox(
                isPlaying: _isPlaying,
                playbackSpeed: _playbackSpeed,
                activeTool: _activeTool,
                activeColor: _activeColor,
                onTogglePlay: _togglePlay,
                onSeekRelativeSeconds: _seekRelative,
                onSpeedChanged: _setSpeed,
                onToolChanged: (tool) => setState(() => _activeTool = tool),
                onColorChanged: (color) => setState(() => _activeColor = color),
                onUndoAnnotation: _undoAnnotation,
                onClearAnnotations: _clearAnnotations,
                onUploadVideoPressed: _pickAndLoadVideo,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
