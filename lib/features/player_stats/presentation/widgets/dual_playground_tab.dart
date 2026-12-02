import 'package:captain/core/router/app_router.dart';
import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/player_stats/domain/player_skill.dart';
import 'package:captain/features/player_stats/presentation/widgets/add_skill_dialog.dart';
import 'package:captain/features/player_stats/presentation/widgets/match_timer_bar.dart';
import 'package:captain/features/player_stats/presentation/widgets/player_stats_editor_sheet.dart';
import 'package:captain/features/player_stats/presentation/widgets/weekly_export_sheet.dart';
import 'package:captain/features/tactical_board/application/tactical_board_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum _PlaygroundLayoutMode { both, homeOnly, awayOnly }

/// Split 2-Team Interactive Skill Playground.
///
/// - Displays 2 separate playgrounds (Home Team Pitch & Away Team Pitch).
/// - Select any skill from the Active Skill bar, then tap any player on either
///   pitch to record +1 for that specific skill.
/// - Immediately recalculates that player's Overall Score AND each team's
///   Whole-Team Overall Score in real time.
class DualPlaygroundTab extends ConsumerStatefulWidget {
  const DualPlaygroundTab({super.key});

  @override
  ConsumerState<DualPlaygroundTab> createState() => _DualPlaygroundTabState();
}

class _DualPlaygroundTabState extends ConsumerState<DualPlaygroundTab> {
  var _layoutMode = _PlaygroundLayoutMode.both;
  String? _lastClickedPlayerId;

  void _handlePlayerClick(PlayerManualStats player, SkillDefinition? skill) {
    HapticFeedback.lightImpact();
    final notifier = ref.read(playerStatsProvider.notifier);
    if (skill == null) {
      notifier.selectPlayer(player.id);
      return;
    }
    notifier.recordSkillClick(player.id, skill.id);
    setState(() => _lastClickedPlayerId = player.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerStatsProvider);
    final notifier = ref.read(playerStatsProvider.notifier);
    final activeSkill = state.activeSkill;
    final homeSummary = state.homeTeamSummary;
    final awaySummary = state.awayTeamSummary;
    final selectedPlayer = state.selectedPlayer;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    if (state.players.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.sports_soccer_rounded,
                size: 64,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 16),
              Text(
                'Dual Skill Playground Ready',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Seed a default 11v11 (4-3-3) lineup for both teams to start clicking skills immediately, or import players from your Tactical Board.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.groups_rounded),
                    label: const Text('Seed 11v11 Squads'),
                    onPressed: notifier.seedDefault11v11Squads,
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.sync_alt_rounded),
                    label: const Text('Import from Tactical Board'),
                    onPressed: () {
                      final boardPlayers =
                          ref.read(tacticalBoardProvider).players;
                      notifier.syncFromTacticalBoard(boardPlayers);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 92),
      children: [
        // ── Match Half Timer Bar (isolated from pitch rebuilds) ────────────
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Center(child: MatchTimerBar()),
        ),

        // ── Weekly Export Due Banner ───────────────────────────────────────
        if (state.isWeeklyExportDue)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Weekly report ready to export (${state.totalSkillClicksAllPlayers} clicks logged)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => WeeklyExportSheet.show(context),
                  child: const Text('Export'),
                ),
              ],
            ),
          ),

        // ── 1. Active Skill Selector Bar (click armed skill) ───────────────
        Row(
          children: [
            Text(
              'ACTIVE SKILL (+1 PER CLICK)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: AppColors.textMuted,
              ),
            ),
            const Spacer(),
            if (state.canUndoSkillClick)
              TextButton.icon(
                onPressed: notifier.undoLastSkillClick,
                icon: const Icon(Icons.undo_rounded, size: 16),
                label: const Text('Undo'),
              ),
            IconButton(
              tooltip: 'Open 3D Tactical Board with Live HUD',
              visualDensity: VisualDensity.compact,
              onPressed: () => context.push('${AppRoutes.tacticalBoard}?view=3d'),
              icon: Icon(Icons.view_in_ar_rounded, color: AppColors.info),
            ),
            IconButton(
              tooltip: 'Add new skill',
              visualDensity: VisualDensity.compact,
              onPressed: () => AddSkillDialog.show(context),
              icon: Icon(Icons.add_circle_outline, color: AppColors.primary),
            ),
          ],
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: state.skillsBoard.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final skill = state.skillsBoard[index];
              final isSelected = activeSkill?.id == skill.id;
              return ChoiceChip(
                selected: isSelected,
                selectedColor: skill.category.color.withValues(alpha: 0.25),
                side: BorderSide(
                  color: isSelected ? skill.category.color : AppColors.border,
                ),
                avatar: Icon(
                  skill.category.icon,
                  size: 16,
                  color: skill.category.color,
                ),
                label: Text(
                  skill.name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
                onSelected: (_) => notifier.selectActiveSkill(skill.id),
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // ── 2. Whole-Team Overall Scoreboard (Home vs Away) ────────────────
        _TeamOverallComparisonBar(
          home: homeSummary,
          away: awaySummary,
          activeSkill: activeSkill,
        ),
        const SizedBox(height: 10),

        // Layout switcher for compact mobile screens
        if (!isWide)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SegmentedButton<_PlaygroundLayoutMode>(
              segments: const [
                ButtonSegment(
                  value: _PlaygroundLayoutMode.both,
                  label: Text('2 Pitches'),
                ),
                ButtonSegment(
                  value: _PlaygroundLayoutMode.homeOnly,
                  label: Text('Home'),
                ),
                ButtonSegment(
                  value: _PlaygroundLayoutMode.awayOnly,
                  label: Text('Away'),
                ),
              ],
              selected: {_layoutMode},
              onSelectionChanged: (v) => setState(() => _layoutMode = v.first),
            ),
          ),

        // ── 3. Split 2 Playgrounds (Home Team Pitch + Away Team Pitch) ─────
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _TeamPlaygroundCard(
                  summary: homeSummary,
                  players: state.homePlayers,
                  activeSkill: activeSkill,
                  selectedPlayerId: selectedPlayer?.id,
                  lastClickedPlayerId: _lastClickedPlayerId,
                  onTapPlayer: (p) => _handlePlayerClick(p, activeSkill),
                  onLongPressPlayer: (p) => PlayerStatsEditorSheet.show(
                    context,
                    playerId: p.id,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TeamPlaygroundCard(
                  summary: awaySummary,
                  players: state.awayPlayers,
                  activeSkill: activeSkill,
                  selectedPlayerId: selectedPlayer?.id,
                  lastClickedPlayerId: _lastClickedPlayerId,
                  onTapPlayer: (p) => _handlePlayerClick(p, activeSkill),
                  onLongPressPlayer: (p) => PlayerStatsEditorSheet.show(
                    context,
                    playerId: p.id,
                  ),
                ),
              ),
            ],
          )
        else ...[
          if (_layoutMode != _PlaygroundLayoutMode.awayOnly)
            _TeamPlaygroundCard(
              summary: homeSummary,
              players: state.homePlayers,
              activeSkill: activeSkill,
              selectedPlayerId: selectedPlayer?.id,
              lastClickedPlayerId: _lastClickedPlayerId,
              onTapPlayer: (p) => _handlePlayerClick(p, activeSkill),
              onLongPressPlayer: (p) => PlayerStatsEditorSheet.show(
                context,
                playerId: p.id,
              ),
            ),
          if (_layoutMode == _PlaygroundLayoutMode.both)
            const SizedBox(height: 12),
          if (_layoutMode != _PlaygroundLayoutMode.homeOnly)
            _TeamPlaygroundCard(
              summary: awaySummary,
              players: state.awayPlayers,
              activeSkill: activeSkill,
              selectedPlayerId: selectedPlayer?.id,
              lastClickedPlayerId: _lastClickedPlayerId,
              onTapPlayer: (p) => _handlePlayerClick(p, activeSkill),
              onLongPressPlayer: (p) => PlayerStatsEditorSheet.show(
                context,
                playerId: p.id,
              ),
            ),
        ],
        const SizedBox(height: 14),

        // ── 4. Selected Player Live Overall & Per-Skill Click Counter ──────
        if (selectedPlayer != null)
          _SelectedPlayerSkillBreakdown(
            player: selectedPlayer,
            catalog: state.skillCatalog,
            onAdjustClick: (skillId, delta) => notifier.recordSkillClick(
              selectedPlayer.id,
              skillId,
              delta: delta,
            ),
            onEditFullStats: () => PlayerStatsEditorSheet.show(
              context,
              playerId: selectedPlayer.id,
            ),
          ),
      ],
    );
  }
}

class _TeamOverallComparisonBar extends StatelessWidget {
  const _TeamOverallComparisonBar({
    required this.home,
    required this.away,
    required this.activeSkill,
  });

  final TeamOverallSummary home;
  final TeamOverallSummary away;
  final SkillDefinition? activeSkill;

  @override
  Widget build(BuildContext context) {
    final totalClicks = home.totalSkillClicks + away.totalSkillClicks;
    final homeShare = totalClicks == 0 ? 0.5 : home.totalSkillClicks / totalClicks;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HOME OVERALL',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.homeTeam,
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          home.averagePlayerOverall.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${home.totalSkillClicks} clicks',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  activeSkill != null ? '+1 ${activeSkill!.name}' : 'VS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: activeSkill?.category.color ?? AppColors.textMuted,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'AWAY OVERALL',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.awayTeam,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${away.totalSkillClicks} clicks',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          away.averagePlayerOverall.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 7,
              child: Row(
                children: [
                  Expanded(
                    flex: (homeShare * 100).round().clamp(5, 95),
                    child: Container(color: AppColors.homeTeam),
                  ),
                  Expanded(
                    flex: ((1 - homeShare) * 100).round().clamp(5, 95),
                    child: Container(color: AppColors.awayTeam),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamPlaygroundCard extends StatelessWidget {
  const _TeamPlaygroundCard({
    required this.summary,
    required this.players,
    required this.activeSkill,
    required this.selectedPlayerId,
    required this.lastClickedPlayerId,
    required this.onTapPlayer,
    required this.onLongPressPlayer,
  });

  final TeamOverallSummary summary;
  final List<PlayerManualStats> players;
  final SkillDefinition? activeSkill;
  final String? selectedPlayerId;
  final String? lastClickedPlayerId;
  final ValueChanged<PlayerManualStats> onTapPlayer;
  final ValueChanged<PlayerManualStats> onLongPressPlayer;

  @override
  Widget build(BuildContext context) {
    final teamColor =
        summary.isHomeTeam ? AppColors.homeTeam : AppColors.awayTeam;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: teamColor.withValues(alpha: 0.45)),
      ),
      child: Column(
        children: [
          // Playground Header
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: teamColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${summary.teamName} Playground',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  'OVR ${summary.averagePlayerOverall.toStringAsFixed(1)} • ${summary.totalSkillClicks} clicks',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: teamColor,
                  ),
                ),
              ],
            ),
          ),
          // Interactive Pitch Canvas
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(15),
            ),
            child: AspectRatio(
              aspectRatio: 0.88,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(painter: _MiniPitchPainter()),
                      ),
                      for (final player in players)
                        Positioned(
                          left: (player.effectivePitchX * w - 24)
                              .clamp(4.0, w - 52.0),
                          top: (player.effectivePitchY * h - 28)
                              .clamp(4.0, h - 62.0),
                          child: PitchPlayerToken(
                            player: player,
                            isSelected: player.id == selectedPlayerId,
                            wasJustClicked: player.id == lastClickedPlayerId,
                            onTap: () => onTapPlayer(player),
                            onLongPress: () => onLongPressPlayer(player),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular pitch token displaying the international position abbreviation
/// (`GK`, `RB`, `CDM`, `ST`, ...), jersey number, and live skill click badge.
class PitchPlayerToken extends StatelessWidget {
  const PitchPlayerToken({
    super.key,
    required this.player,
    required this.isSelected,
    this.wasJustClicked = false,
    required this.onTap,
    required this.onLongPress,
  });

  final PlayerManualStats player;
  final bool isSelected;
  final bool wasJustClicked;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final baseColor = player.isHomeTeam
        ? const Color(0xFF1E88E5)
        : const Color(0xFFE53935);
    final totalClicks = player.totalSkillClicks;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // International position abbreviation badge (RB, CB, CDM, ST...)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isSelected ? Colors.amberAccent : Colors.white24,
                width: 1,
              ),
            ),
            child: Text(
              player.position.toUpperCase(),
              style: const TextStyle(
                color: Colors.amberAccent,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 2),
          // Jersey number circle + live skill clicks counter badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: isSelected ? 42 : 36,
                height: isSelected ? 42 : 36,
                decoration: BoxDecoration(
                  color: baseColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? Colors.amberAccent : Colors.white,
                    width: isSelected ? 2.5 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (wasJustClicked ? Colors.amberAccent : Colors.black)
                          .withValues(alpha: 0.45),
                      blurRadius: wasJustClicked ? 10 : 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  '${player.jerseyNumber}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (totalClicks > 0)
                Positioned(
                  right: -6,
                  top: -4,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.greenAccent.shade700,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: Text(
                      '$totalClicks',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SelectedPlayerSkillBreakdown extends StatelessWidget {
  const _SelectedPlayerSkillBreakdown({
    required this.player,
    required this.catalog,
    required this.onAdjustClick,
    required this.onEditFullStats,
  });

  final PlayerManualStats player;
  final Map<String, SkillDefinition> catalog;
  final void Function(String skillId, int delta) onAdjustClick;
  final VoidCallback onEditFullStats;

  @override
  Widget build(BuildContext context) {
    final teamColor =
        player.isHomeTeam ? AppColors.homeTeam : AppColors.awayTeam;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: teamColor,
                child: Text(
                  '#${player.jerseyNumber}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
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
                      '${player.name} (${player.position})',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${player.isHomeTeam ? 'Home Team' : 'Away Team'} • ${player.totalSkillClicks} Skill Clicks • ${player.featureCount} Features',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                      player.computedOverall.toStringAsFixed(1),
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      'OVERALL',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Edit full manual stats',
                onPressed: onEditFullStats,
                icon: const Icon(Icons.tune_rounded, size: 20),
              ),
            ],
          ),
          if (player.skills.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: player.skills.map((entry) {
                final def = catalog[entry.skillId];
                if (def == null) return const SizedBox.shrink();
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: def.category.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: def.category.color.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        def.category.icon,
                        size: 13,
                        color: def.category.color,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        def.name,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: entry.count > 0
                            ? () => onAdjustClick(entry.skillId, -1)
                            : null,
                        child: Icon(
                          Icons.remove_circle_outline,
                          size: 16,
                          color: entry.count > 0
                              ? AppColors.textSecondary
                              : AppColors.border,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Text(
                          '${entry.count}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: def.category.color,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => onAdjustClick(entry.skillId, 1),
                        child: Icon(
                          Icons.add_circle_outline,
                          size: 16,
                          color: def.category.color,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

/// Paints a crisp striped football pitch for each team's playground.
class _MiniPitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stripeCount = 8;
    final stripeH = size.height / stripeCount;
    for (var i = 0; i < stripeCount; i++) {
      final paint = Paint()
        ..color = i.isEven
            ? AppColors.pitchGreen
            : AppColors.pitchGreenLight;
      canvas.drawRect(
        Rect.fromLTWH(0, i * stripeH, size.width, stripeH + 0.5),
        paint,
      );
    }

    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const pad = 8.0;
    final field = Rect.fromLTWH(
      pad,
      pad,
      size.width - pad * 2,
      size.height - pad * 2,
    );
    canvas.drawRect(field, linePaint);

    // Halfway line & center circle
    canvas.drawLine(
      Offset(field.left, field.center.dy),
      Offset(field.right, field.center.dy),
      linePaint,
    );
    canvas.drawCircle(field.center, field.width * 0.14, linePaint);

    // Top & bottom penalty boxes
    final boxW = field.width * 0.52;
    final boxH = field.height * 0.15;
    canvas.drawRect(
      Rect.fromLTWH(field.center.dx - boxW / 2, field.top, boxW, boxH),
      linePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        field.center.dx - boxW / 2,
        field.bottom - boxH,
        boxW,
        boxH,
      ),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
