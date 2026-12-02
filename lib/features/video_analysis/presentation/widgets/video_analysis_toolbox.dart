import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/video_analysis/domain/video_annotation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Complete live video analysis toolbox:
/// - Playback controls (upload, -5s, play/pause, +5s, slow-mo 0.5x/1.0x/1.5x)
/// - Telestration tools (Tag Player, Spotlight, Arrow, Freehand, Zone Box) + Colors + Undo/Clear
/// - Active skill bar linked to [playerStatsProvider]
class VideoAnalysisToolbox extends ConsumerWidget {
  const VideoAnalysisToolbox({
    super.key,
    required this.isPlaying,
    required this.playbackSpeed,
    required this.activeTool,
    required this.activeColor,
    required this.onTogglePlay,
    required this.onSeekRelativeSeconds,
    required this.onSpeedChanged,
    required this.onToolChanged,
    required this.onColorChanged,
    required this.onUndoAnnotation,
    required this.onClearAnnotations,
    required this.onUploadVideoPressed,
  });

  final bool isPlaying;
  final double playbackSpeed;
  final TelestrationTool activeTool;
  final Color activeColor;
  final VoidCallback onTogglePlay;
  final ValueChanged<int> onSeekRelativeSeconds;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<TelestrationTool> onToolChanged;
  final ValueChanged<Color> onColorChanged;
  final VoidCallback onUndoAnnotation;
  final VoidCallback onClearAnnotations;
  final VoidCallback onUploadVideoPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skillsBoard = ref.watch(
      playerStatsProvider.select((s) => s.skillsBoard),
    );
    final activeSkillId = ref.watch(
      playerStatsProvider.select((s) => s.activeSkillId),
    );

    const paletteColors = [
      Colors.amberAccent,
      Colors.cyanAccent,
      Colors.greenAccent,
      Colors.redAccent,
      Colors.white,
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF141824),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Upload + Playback + Slow-Mo Speed
          Row(
            children: [
              FilledButton.tonalIcon(
                onPressed: onUploadVideoPressed,
                icon: const Icon(Icons.video_library_rounded, size: 18),
                label: const Text('Video'),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Back 5s',
                icon: const Icon(Icons.replay_5_rounded, color: Colors.white),
                onPressed: () => onSeekRelativeSeconds(-5),
              ),
              IconButton(
                tooltip: isPlaying ? 'Pause' : 'Play',
                icon: Icon(
                  isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                  color: Colors.amberAccent,
                  size: 34,
                ),
                onPressed: onTogglePlay,
              ),
              IconButton(
                tooltip: 'Forward 5s',
                icon: const Icon(Icons.forward_5_rounded, color: Colors.white),
                onPressed: () => onSeekRelativeSeconds(5),
              ),
              const Spacer(),
              ActionChip(
                backgroundColor: playbackSpeed != 1.0
                    ? Colors.amberAccent.withValues(alpha: 0.25)
                    : Colors.white10,
                label: Text(
                  '${playbackSpeed}x',
                  style: const TextStyle(
                    color: Colors.amberAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: () {
                  final nextSpeed = playbackSpeed == 1.0
                      ? 0.5
                      : (playbackSpeed == 0.5 ? 1.5 : 1.0);
                  onSpeedChanged(nextSpeed);
                },
              ),
            ],
          ),

          const Divider(color: Colors.white12, height: 14),

          // Row 2: Telestration Tools + Color Palette + Undo / Clear
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ToolButton(
                  icon: Icons.person_pin_circle_rounded,
                  label: 'Tag Player',
                  isSelected: activeTool == TelestrationTool.selectAndTag,
                  onTap: () => onToolChanged(TelestrationTool.selectAndTag),
                ),
                _ToolButton(
                  icon: Icons.open_with_rounded,
                  label: 'Move / Track',
                  isSelected: activeTool == TelestrationTool.moveAndTrack,
                  onTap: () => onToolChanged(TelestrationTool.moveAndTrack),
                ),
                _ToolButton(
                  icon: Icons.album_outlined,
                  label: 'Spotlight',
                  isSelected: activeTool == TelestrationTool.spotlight,
                  onTap: () => onToolChanged(TelestrationTool.spotlight),
                ),
                _ToolButton(
                  icon: Icons.north_east_rounded,
                  label: 'Arrow',
                  isSelected: activeTool == TelestrationTool.arrow,
                  onTap: () => onToolChanged(TelestrationTool.arrow),
                ),
                _ToolButton(
                  icon: Icons.gesture_rounded,
                  label: 'Freehand',
                  isSelected: activeTool == TelestrationTool.freehand,
                  onTap: () => onToolChanged(TelestrationTool.freehand),
                ),
                _ToolButton(
                  icon: Icons.crop_square_rounded,
                  label: 'Zone',
                  isSelected: activeTool == TelestrationTool.zoneBox,
                  onTap: () => onToolChanged(TelestrationTool.zoneBox),
                ),
                const SizedBox(width: 8),
                ...paletteColors.map((color) {
                  final selected = activeColor == color;
                  return GestureDetector(
                    onTap: () => onColorChanged(color),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: selected ? 22 : 18,
                      height: selected ? 22 : 18,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? Colors.white : Colors.black54,
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Undo last annotation',
                  icon: const Icon(Icons.undo_rounded, color: Colors.white70),
                  onPressed: onUndoAnnotation,
                ),
                IconButton(
                  tooltip: 'Clear all annotations',
                  icon: const Icon(
                    Icons.delete_sweep_rounded,
                    color: Colors.redAccent,
                  ),
                  onPressed: onClearAnnotations,
                ),
              ],
            ),
          ),

          // Row 3: Active skill bar (logged automatically when tagging a player)
          if (skillsBoard.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: skillsBoard.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (ctx, idx) {
                  final skill = skillsBoard[idx];
                  final isSelected = skill.id == activeSkillId;
                  return ChoiceChip(
                    label: Text(
                      skill.name,
                      style: TextStyle(
                        fontSize: 11,
                        color: isSelected ? Colors.black : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: Colors.greenAccent,
                    backgroundColor: Colors.white10,
                    onSelected: (_) {
                      ref
                          .read(playerStatsProvider.notifier)
                          .selectActiveSkill(skill.id);
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? Colors.amberAccent.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? Colors.amberAccent : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.amberAccent : Colors.white70,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: isSelected ? Colors.amberAccent : Colors.white70,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
