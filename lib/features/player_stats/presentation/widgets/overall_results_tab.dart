import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/player_stats/presentation/widgets/add_match_result_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OverallResultsTab extends ConsumerWidget {
  const OverallResultsTab({
    super.key,
    required this.onOpenPlayerSkills,
  });

  final ValueChanged<String> onOpenPlayerSkills;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playerStatsProvider);
    final summary = state.overallSummary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        // ── Overall Team Match Record ──────────────────────────────────────
        _CardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.emoji_events_rounded, color: AppColors.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Overall Match Results',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => AddMatchResultDialog.show(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Log Match'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _RecordPill(
                    label: 'MP',
                    value: '${summary.matchesPlayed}',
                    color: AppColors.textPrimary,
                  ),
                  const SizedBox(width: 8),
                  _RecordPill(
                    label: 'W',
                    value: '${summary.wins}',
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 8),
                  _RecordPill(
                    label: 'D',
                    value: '${summary.draws}',
                    color: AppColors.gold,
                  ),
                  const SizedBox(width: 8),
                  _RecordPill(
                    label: 'L',
                    value: '${summary.losses}',
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: 8),
                  _RecordPill(
                    label: 'PTS',
                    value: '${summary.points}',
                    color: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'GF ${summary.teamGoalsFor} • GA ${summary.teamGoalsAgainst} • GD ${summary.goalDifference >= 0 ? '+' : ''}${summary.goalDifference}',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    'Win Rate ${summary.winRatePercent.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ── Squad Aggregate Statistics Grid ───────────────────────────────
        Text(
          'SQUAD OVERALL STATISTICS (${summary.totalPlayers} PLAYERS)',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width >= 720 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.75,
          children: [
            _MetricTile(
              label: 'Total Goals',
              value: '${summary.totalGoals}',
              icon: Icons.sports_soccer,
              color: AppColors.primary,
            ),
            _MetricTile(
              label: 'Total Assists',
              value: '${summary.totalAssists}',
              icon: Icons.handshake_outlined,
              color: AppColors.info,
            ),
            _MetricTile(
              label: 'Avg Rating',
              value: summary.averageRating.toStringAsFixed(2),
              icon: Icons.star_rounded,
              color: AppColors.gold,
            ),
            _MetricTile(
              label: 'Total Features',
              value: '${summary.totalAssignedFeatures}',
              subtitle:
                  '${summary.averageFeaturesPerPlayer.toStringAsFixed(1)} / player',
              icon: Icons.auto_awesome,
              color: const Color(0xFFA855F7),
            ),
            _MetricTile(
              label: 'Shots (On Target)',
              value: '${summary.totalShots} (${summary.totalShotsOnTarget})',
              icon: Icons.gps_fixed_rounded,
              color: AppColors.accentOrange,
            ),
            _MetricTile(
              label: 'Passes (Key)',
              value: '${summary.totalPasses} (${summary.totalKeyPasses})',
              icon: Icons.timeline_rounded,
              color: AppColors.secondary,
            ),
            _MetricTile(
              label: 'Tackles + Int.',
              value: '${summary.totalTackles + summary.totalInterceptions}',
              icon: Icons.shield_outlined,
              color: AppColors.success,
            ),
            _MetricTile(
              label: 'Cards (Y / R)',
              value: '${summary.totalYellowCards} / ${summary.totalRedCards}',
              icon: Icons.style_rounded,
              color: AppColors.danger,
            ),
          ],
        ),
        const SizedBox(height: 18),

        // ── Top Performers ────────────────────────────────────────────────
        Text(
          'SQUAD LEADERS',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        if (summary.topScorer != null) ...[
          _LeaderRow(
            title: 'Top Scorer',
            player: summary.topScorer!,
            statBadge: '${summary.topScorer!.goals} Goals',
            color: AppColors.primary,
            onTap: () => onOpenPlayerSkills(summary.topScorer!.id),
          ),
          const SizedBox(height: 8),
        ],
        if (summary.topAssister != null) ...[
          _LeaderRow(
            title: 'Top Playmaker',
            player: summary.topAssister!,
            statBadge: '${summary.topAssister!.assists} Assists',
            color: AppColors.info,
            onTap: () => onOpenPlayerSkills(summary.topAssister!.id),
          ),
          const SizedBox(height: 8),
        ],
        if (summary.topRated != null) ...[
          _LeaderRow(
            title: 'Highest Rated MVP',
            player: summary.topRated!,
            statBadge: '${summary.topRated!.manualRating.toStringAsFixed(1)} ★',
            color: AppColors.gold,
            onTap: () => onOpenPlayerSkills(summary.topRated!.id),
          ),
          const SizedBox(height: 8),
        ],
        if (summary.mostSkilled != null) ...[
          _LeaderRow(
            title: 'Most Features / Skills',
            player: summary.mostSkilled!,
            statBadge: '${summary.mostSkilled!.featureCount} Features',
            color: const Color(0xFFA855F7),
            onTap: () => onOpenPlayerSkills(summary.mostSkilled!.id),
          ),
        ],
        const SizedBox(height: 18),

        // ── Match Results Log ─────────────────────────────────────────────
        Text(
          'RECENT MATCH RESULTS',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        if (state.matches.isEmpty)
          _CardContainer(
            child: Text(
              'No match results recorded yet. Tap "Log Match" to track your overall team record.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          ...state.matches.map(
            (match) => _MatchResultCard(
              match: match,
              onDelete: () => ref
                  .read(playerStatsProvider.notifier)
                  .deleteMatchResult(match.id),
            ),
          ),
      ],
    );
  }
}

class _CardContainer extends StatelessWidget {
  const _CardContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _RecordPill extends StatelessWidget {
  const _RecordPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }
}

class _LeaderRow extends StatelessWidget {
  const _LeaderRow({
    required this.title,
    required this.player,
    required this.statBadge,
    required this.color,
    required this.onTap,
  });

  final String title;
  final PlayerManualStats player;
  final String statBadge;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withValues(alpha: 0.16),
              child: Text(
                '#${player.jerseyNumber}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    '${player.name} (${player.position})',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                statBadge,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchResultCard extends StatelessWidget {
  const _MatchResultCard({
    required this.match,
    required this.onDelete,
  });

  final MatchResultEntry match;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final badgeColor = switch (match.outcome) {
      MatchOutcome.win => AppColors.success,
      MatchOutcome.draw => AppColors.gold,
      MatchOutcome.loss => AppColors.danger,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              match.outcomeCode,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: badgeColor,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${match.isHome ? 'vs' : '@'} ${match.opponent}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${match.competition} • ${match.date.year}-${match.date.month.toString().padLeft(2, '0')}-${match.date.day.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (match.notes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    match.notes,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            '${match.goalsFor} - ${match.goalsAgainst}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          IconButton(
            tooltip: 'Remove match',
            onPressed: onDelete,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
