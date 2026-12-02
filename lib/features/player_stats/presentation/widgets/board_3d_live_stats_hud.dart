import 'package:captain/core/router/app_router.dart';
import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/presentation/widgets/tactical_3d_player_hud.dart';
import 'package:captain/features/player_stats/presentation/widgets/weekly_export_sheet.dart';
import 'package:captain/features/tactical_board/application/tactical_board_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Broadcast-style Live Stats, 3D Player HUD & Skill-Click overlay for [Board3DView].
///
/// Mirrors [playerStatsProvider] in real time so coaches can:
/// - View live Home vs Away Team Overalls over the 3D stadium
/// - Tap any player to open [Tactical3DPlayerHud] with live OVR & +1 skill buttons
/// - Toggle Quick-Tap Skill Mode to log +1 of the active skill on player tap
/// - Sync the current 3D board's 11 Home or Away players into the Dual Playground
class Board3DLiveStatsHud extends ConsumerStatefulWidget {
  const Board3DLiveStatsHud({super.key});

  @override
  ConsumerState<Board3DLiveStatsHud> createState() =>
      _Board3DLiveStatsHudState();
}

class _Board3DLiveStatsHudState extends ConsumerState<Board3DLiveStatsHud> {
  var _dockExpanded = false;
  var _showHomeTeam = true;
  var _quickTapSkillMode = true;
  String? _selected3DPlayerId;

  void _sync3DBoardToTeam() {
    final boardPlayers = ref.read(tacticalBoardProvider).players;
    final count = ref.read(playerStatsProvider.notifier).syncFrom3DBoard(
          boardPlayers: boardPlayers,
          isHomeTeam: _showHomeTeam,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Synced $count ${_showHomeTeam ? 'Home' : 'Away'} players from 3D Board to Dual Playground.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerStatsProvider);
    final notifier = ref.read(playerStatsProvider.notifier);
    final home = state.homeTeamSummary;
    final away = state.awayTeamSummary;
    final activeSkill = state.activeSkill;
    final teamPlayers = _showHomeTeam ? state.homePlayers : state.awayPlayers;

    return Stack(
      children: [
        // ── 1. Top-Center Broadcast Overall Pill (Home vs Away) ────────────
        Positioned(
          top: 12,
          left: 60,
          right: 64,
          child: Center(
            child: Material(
              color: const Color(0xE60F172A),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: () => setState(() => _dockExpanded = !_dockExpanded),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TeamScoreBadge(
                        label: 'HOME',
                        overall: home.averagePlayerOverall,
                        clicks: home.totalSkillClicks,
                        color: AppColors.homeTeam,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'VS',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      _TeamScoreBadge(
                        label: 'AWAY',
                        overall: away.averagePlayerOverall,
                        clicks: away.totalSkillClicks,
                        color: AppColors.awayTeam,
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        _dockExpanded
                            ? Icons.expand_less_rounded
                            : Icons.bolt_rounded,
                        size: 18,
                        color: const Color(0xFF10B981),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // ── 2. Interactive Selected Player Card over 3D Pitch ──────────────
        if (_selected3DPlayerId != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: _dockExpanded ? 196 : 64,
            child: Tactical3DPlayerHud(
              selectedPlayerId: _selected3DPlayerId!,
              onClose: () => setState(() => _selected3DPlayerId = null),
            ),
          ),

        // ── 3. Collapsible Quick Skill-Click & Roster Dock ─────────────────
        if (_dockExpanded)
          Positioned(
            left: 12,
            right: 12,
            bottom: 64,
            child: Material(
              color: const Color(0xEC0F172A),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          selected: _showHomeTeam,
                          selectedColor:
                              AppColors.homeTeam.withValues(alpha: 0.35),
                          label: const Text(
                            'Home',
                            style: TextStyle(fontSize: 11, color: Colors.white),
                          ),
                          onSelected: (_) =>
                              setState(() => _showHomeTeam = true),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          selected: !_showHomeTeam,
                          selectedColor:
                              AppColors.awayTeam.withValues(alpha: 0.35),
                          label: const Text(
                            'Away',
                            style: TextStyle(fontSize: 11, color: Colors.white),
                          ),
                          onSelected: (_) =>
                              setState(() => _showHomeTeam = false),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: _quickTapSkillMode
                              ? 'Quick-Tap +1 Skill Mode: ON'
                              : 'Quick-Tap +1 Skill Mode: OFF (Select only)',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(
                            () => _quickTapSkillMode = !_quickTapSkillMode,
                          ),
                          icon: Icon(
                            Icons.bolt_rounded,
                            size: 18,
                            color: _quickTapSkillMode
                                ? AppColors.gold
                                : Colors.white38,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sync 3D Board players to Dual Playground',
                          visualDensity: VisualDensity.compact,
                          onPressed: _sync3DBoardToTeam,
                          icon: const Icon(
                            Icons.sync_rounded,
                            size: 18,
                            color: Colors.white70,
                          ),
                        ),
                        if (state.canUndoSkillClick)
                          IconButton(
                            tooltip: 'Undo last skill click',
                            visualDensity: VisualDensity.compact,
                            onPressed: notifier.undoLastSkillClick,
                            icon: const Icon(
                              Icons.undo_rounded,
                              size: 18,
                              color: Colors.white70,
                            ),
                          ),
                        IconButton(
                          tooltip: 'Weekly Export',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => WeeklyExportSheet.show(context),
                          icon: const Icon(
                            Icons.ios_share_rounded,
                            size: 18,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Open 2-Team Skill Playground',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              context.push(AppRoutes.dualPlayground),
                          icon: const Icon(
                            Icons.open_in_full_rounded,
                            size: 17,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Active skill selector
                    SizedBox(
                      height: 30,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: state.skillsBoard.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final skill = state.skillsBoard[index];
                          final selected = activeSkill?.id == skill.id;
                          return InkWell(
                            onTap: () => notifier.selectActiveSkill(skill.id),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? skill.category.color
                                        .withValues(alpha: 0.3)
                                    : Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selected
                                      ? skill.category.color
                                      : Colors.transparent,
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
                                  const SizedBox(width: 4),
                                  Text(
                                    skill.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Tap any player pill to open Tactical3DPlayerHud (+1 skill if quick-tap enabled)
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: teamPlayers.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final p = teamPlayers[index];
                          final color = _showHomeTeam
                              ? AppColors.homeTeam
                              : AppColors.awayTeam;
                          final isSelected = _selected3DPlayerId == p.id;
                          return InkWell(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setState(() => _selected3DPlayerId = p.id);
                              if (_quickTapSkillMode) {
                                notifier.incrementActiveSkillForPlayer(p.id);
                              }
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(
                                  alpha: isSelected ? 0.45 : 0.25,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.gold
                                      : color.withValues(alpha: 0.7),
                                  width: isSelected ? 1.5 : 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '#${p.jerseyNumber} ${p.name.split(' ').last}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.gold,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${p.totalSkillClicks}',
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                      ),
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
            ),
          ),
      ],
    );
  }
}

class _TeamScoreBadge extends StatelessWidget {
  const _TeamScoreBadge({
    required this.label,
    required this.overall,
    required this.clicks,
    required this.color,
  });

  final String label;
  final double overall;
  final int clicks;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$label ${overall.toStringAsFixed(1)}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '($clicks)',
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
