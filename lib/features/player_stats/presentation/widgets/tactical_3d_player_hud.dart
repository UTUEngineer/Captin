import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/presentation/widgets/player_stats_editor_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Interactive player card displayed over the 3D Tactical Board when a player
/// is selected. Uses [selected3DPlayerStatsProvider] so only this card rebuilds
/// on skill clicks without impacting 3D frame rate.
class Tactical3DPlayerHud extends ConsumerWidget {
  const Tactical3DPlayerHud({
    super.key,
    required this.selectedPlayerId,
    required this.onClose,
  });

  final String selectedPlayerId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(selected3DPlayerStatsProvider(selectedPlayerId));
    final skillsBoard = ref.watch(
      playerStatsProvider.select((s) => s.skillsBoard),
    );
    final activeSkillId = ref.watch(
      playerStatsProvider.select((s) => s.activeSkillId),
    );

    if (player == null) return const SizedBox.shrink();

    final isHome = player.isHomeTeam;
    final teamColor = isHome ? AppColors.homeTeam : AppColors.awayTeam;
    final totalClicks = player.totalSkillClicks;
    final quickSkills = skillsBoard.take(6).toList();

    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF141824).withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: teamColor.withValues(alpha: 0.65),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: teamColor,
                  child: Text(
                    '${player.jerseyNumber}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${isHome ? 'HOME' : 'AWAY'} • ${player.position} • Clicks: $totalClicks',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.68),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                // Live Overall badge
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.gold),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'OVR',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        player.computedOverall.toStringAsFixed(0),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                // Full 13-stat editor button
                IconButton(
                  tooltip: 'Edit full manual stats',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.tune_rounded, color: Colors.white70),
                  onPressed: () => PlayerStatsEditorSheet.show(
                    context,
                    playerId: player.id,
                  ),
                ),
                IconButton(
                  tooltip: 'Close player HUD',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, color: Colors.white54),
                  onPressed: onClose,
                ),
              ],
            ),
            const Divider(color: Colors.white12, height: 16),
            const Text(
              'Quick Skill Click (+1):',
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: quickSkills.map((skill) {
                  final clicks = player.countForSkill(skill.id);
                  final isSelectedSkill = skill.id == activeSkillId;

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        ref
                            .read(playerStatsProvider.notifier)
                            .recordSkillClick(player.id, skill.id);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isSelectedSkill
                              ? teamColor.withValues(alpha: 0.3)
                              : Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelectedSkill ? teamColor : Colors.white24,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              skill.category.icon,
                              size: 13,
                              color: skill.category.color,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              skill.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: teamColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '+$clicks',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
