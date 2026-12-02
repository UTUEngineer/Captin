import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/player_stats/presentation/widgets/player_stats_editor_sheet.dart';
import 'package:captain/features/tactical_board/application/tactical_board_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _PlayerSortMode {
  rating('Rating'),
  goals('Goals'),
  assists('Assists'),
  features('Features'),
  number('Number');

  const _PlayerSortMode(this.label);
  final String label;
}

class PlayerStatsTab extends ConsumerStatefulWidget {
  const PlayerStatsTab({
    super.key,
    required this.onOpenPlayerSkills,
  });

  final ValueChanged<String> onOpenPlayerSkills;

  @override
  ConsumerState<PlayerStatsTab> createState() => _PlayerStatsTabState();
}

class _PlayerStatsTabState extends ConsumerState<PlayerStatsTab> {
  final _searchController = TextEditingController();
  var _query = '';
  var _sortMode = _PlayerSortMode.rating;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<PlayerManualStats> _filteredAndSorted(List<PlayerManualStats> players) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<PlayerManualStats>.from(players)
        : players.where((p) {
            return p.name.toLowerCase().contains(q) ||
                p.position.toLowerCase().contains(q) ||
                '${p.jerseyNumber}'.contains(q);
          }).toList();

    filtered.sort((a, b) {
      return switch (_sortMode) {
        _PlayerSortMode.rating => b.manualRating.compareTo(a.manualRating),
        _PlayerSortMode.goals => b.goals != a.goals
            ? b.goals.compareTo(a.goals)
            : b.assists.compareTo(a.assists),
        _PlayerSortMode.assists => b.assists != a.assists
            ? b.assists.compareTo(a.assists)
            : b.goals.compareTo(a.goals),
        _PlayerSortMode.features => b.featureCount != a.featureCount
            ? b.featureCount.compareTo(a.featureCount)
            : b.averageSkillRating.compareTo(a.averageSkillRating),
        _PlayerSortMode.number => a.jerseyNumber.compareTo(b.jerseyNumber),
      };
    });
    return filtered;
  }

  void _syncFromTacticalBoard() {
    final boardPlayers = ref.read(tacticalBoardProvider).players;
    final added = ref
        .read(playerStatsProvider.notifier)
        .syncFromTacticalBoard(boardPlayers);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added > 0
              ? 'Imported $added player(s) from the active Tactical Board.'
              : 'All Tactical Board players are already in the stats roster.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerStatsProvider);
    final players = _filteredAndSorted(state.players);
    final notifier = ref.read(playerStatsProvider.notifier);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: const Icon(Icons.search, size: 20),
                        hintText: 'Search player, position, or #',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Sync players from Tactical Board',
                    child: OutlinedButton.icon(
                      onPressed: _syncFromTacticalBoard,
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Sync'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    onPressed: () => AddPlayerDialog.show(context),
                    icon: const Icon(Icons.person_add_alt_1, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: _PlayerSortMode.values.map((mode) {
                    final selected = _sortMode == mode;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('Sort: ${mode.label}'),
                        selected: selected,
                        onSelected: (_) => setState(() => _sortMode = mode),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: players.isEmpty
              ? Center(
                  child: Text(
                    'No players match your search.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  itemCount: players.length,
                  itemBuilder: (context, index) {
                    final player = players[index];
                    return _PlayerManualStatCard(
                      player: player,
                      onDelta: (field, delta) =>
                          notifier.incrementStat(player.id, field, delta),
                      onOpenFullEditor: () => PlayerStatsEditorSheet.show(
                        context,
                        playerId: player.id,
                        onOpenSkillsBoard: () =>
                            widget.onOpenPlayerSkills(player.id),
                      ),
                      onOpenSkills: () => widget.onOpenPlayerSkills(player.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _PlayerManualStatCard extends StatelessWidget {
  const _PlayerManualStatCard({
    required this.player,
    required this.onDelta,
    required this.onOpenFullEditor,
    required this.onOpenSkills,
  });

  final PlayerManualStats player;
  final void Function(PlayerStatField field, int delta) onDelta;
  final VoidCallback onOpenFullEditor;
  final VoidCallback onOpenSkills;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
                radius: 20,
                backgroundColor: player.isHomeTeam
                    ? AppColors.homeTeam
                    : AppColors.awayTeam,
                child: Text(
                  '${player.jerseyNumber}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${player.position} • ${player.matchesPlayed} MP • ${player.minutesPlayed} min',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onOpenSkills,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFA855F7).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 13,
                        color: Color(0xFFA855F7),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${player.featureCount}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Color(0xFFA855F7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  player.manualRating.toStringAsFixed(1),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Quick inline manual stat steppers
          Row(
            children: [
              Expanded(
                child: _QuickStatStepper(
                  label: 'Goals',
                  value: player.goals,
                  color: AppColors.primary,
                  onMinus: () => onDelta(PlayerStatField.goals, -1),
                  onPlus: () => onDelta(PlayerStatField.goals, 1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickStatStepper(
                  label: 'Assists',
                  value: player.assists,
                  color: AppColors.info,
                  onMinus: () => onDelta(PlayerStatField.assists, -1),
                  onPlus: () => onDelta(PlayerStatField.assists, 1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickStatStepper(
                  label: 'Tackles',
                  value: player.tackles,
                  color: AppColors.gold,
                  onMinus: () => onDelta(PlayerStatField.tackles, -1),
                  onPlus: () => onDelta(PlayerStatField.tackles, 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Shots ${player.shots} (${player.shotsOnTarget} OT) • Passes ${player.passesCompleted} • Y:${player.yellowCards} R:${player.redCards}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton.icon(
                onPressed: onOpenFullEditor,
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text('All Stats'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickStatStepper extends StatelessWidget {
  const _QuickStatStepper({
    required this.label,
    required this.value,
    required this.color,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final int value;
  final Color color;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: value > 0 ? onMinus : null,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.remove_circle_outline,
                    size: 18,
                    color: value > 0
                        ? AppColors.textSecondary
                        : AppColors.border,
                  ),
                ),
              ),
              Text(
                '$value',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: color,
                ),
              ),
              InkWell(
                onTap: onPlus,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.add_circle_outline,
                    size: 18,
                    color: color,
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
