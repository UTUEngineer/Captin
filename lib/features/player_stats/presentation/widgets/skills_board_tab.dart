import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/player_stats/domain/player_skill.dart';
import 'package:captain/features/player_stats/presentation/widgets/add_skill_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Interactive Skills Board & Player Feature Counter.
///
/// 1. Select any player to see their exact Feature Count & category breakdown.
/// 2. Add new skills onto the Skills Board and tap any skill card to assign
///    or remove it from the selected player, plus rate proficiency (1..100).
class SkillsBoardTab extends ConsumerStatefulWidget {
  const SkillsBoardTab({super.key});

  @override
  ConsumerState<SkillsBoardTab> createState() => _SkillsBoardTabState();
}

class _SkillsBoardTabState extends ConsumerState<SkillsBoardTab> {
  SkillCategory? _filterCategory;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerStatsProvider);
    final notifier = ref.read(playerStatsProvider.notifier);
    final selectedPlayer = state.selectedPlayer;
    final catalog = state.skillCatalog;

    final filteredSkills = _filterCategory == null
        ? state.skillsBoard
        : state.skillsBoard
            .where((s) => s.category == _filterCategory)
            .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
      children: [
        // ── 1. Player Picker Strip (shows live feature count on each pill) ──
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'SELECT PLAYER TO COUNT FEATURES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: AppColors.textMuted,
              ),
            ),
            Text(
              '${state.players.length} Players',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: state.players.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final player = state.players[index];
              final isSelected = selectedPlayer?.id == player.id;
              return ChoiceChip(
                selected: isSelected,
                onSelected: (_) => notifier.selectPlayer(player.id),
                avatar: CircleAvatar(
                  backgroundColor: player.isHomeTeam
                      ? AppColors.homeTeam
                      : AppColors.awayTeam,
                  child: Text(
                    '${player.jerseyNumber}',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                label: Text('${player.name} (${player.featureCount})'),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // ── 2. Selected Player Feature Counter Summary Card ────────────────
        if (selectedPlayer != null) ...[
          _PlayerFeatureCounterCard(
            player: selectedPlayer,
            catalog: catalog,
            onRemoveSkill: (skillId) =>
                notifier.togglePlayerSkill(selectedPlayer.id, skillId),
            onRatingChanged: (skillId, rating) => notifier.setPlayerSkillRating(
              selectedPlayer.id,
              skillId,
              rating,
            ),
          ),
          const SizedBox(height: 18),
        ],

        // ── 3. The Skills Board (Add & Contain Skills) ─────────────────────
        Row(
          children: [
            Icon(Icons.dashboard_customize_rounded, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Skills Board (${state.skillsBoard.length} Skills)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    selectedPlayer != null
                        ? 'Tap any skill card to assign or remove for ${selectedPlayer.name}'
                        : 'Create and organize skills for your squad',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => AddSkillDialog.show(
                context,
                assignToPlayerId: selectedPlayer?.id,
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Skill'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Category filter chips
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text('All (${state.skillsBoard.length})'),
                  selected: _filterCategory == null,
                  onSelected: (_) => setState(() => _filterCategory = null),
                ),
              ),
              ...SkillCategory.values.map((category) {
                final count = state.skillsBoard
                    .where((s) => s.category == category)
                    .length;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(category.icon, size: 16, color: category.color),
                    label: Text('${category.label} ($count)'),
                    selected: _filterCategory == category,
                    onSelected: (_) => setState(
                      () => _filterCategory =
                          _filterCategory == category ? null : category,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Visual Skills Board Grid
        if (filteredSkills.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Text(
                'No skills in this category yet. Tap "Add Skill" to add one to the board.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 760 ? 3 : 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.25,
            ),
            itemCount: filteredSkills.length,
            itemBuilder: (context, index) {
              final skill = filteredSkills[index];
              final isAssigned =
                  selectedPlayer?.hasSkill(skill.id) ?? false;
              final playerEntry = selectedPlayer?.skillEntry(skill.id);
              final holdersCount = state.playersCountForSkill(skill.id);

              return _SkillBoardCard(
                skill: skill,
                isAssigned: isAssigned,
                assignedRating: playerEntry?.rating,
                holdersCount: holdersCount,
                onToggleAssign: selectedPlayer == null
                    ? null
                    : () => notifier.togglePlayerSkill(
                          selectedPlayer.id,
                          skill.id,
                        ),
                onEdit: () => AddSkillDialog.show(context, existing: skill),
                onDelete: () => notifier.removeSkillFromBoard(skill.id),
              );
            },
          ),
      ],
    );
  }
}

class _PlayerFeatureCounterCard extends StatelessWidget {
  const _PlayerFeatureCounterCard({
    required this.player,
    required this.catalog,
    required this.onRemoveSkill,
    required this.onRatingChanged,
  });

  final PlayerManualStats player;
  final Map<String, SkillDefinition> catalog;
  final ValueChanged<String> onRemoveSkill;
  final void Function(String skillId, int rating) onRatingChanged;

  @override
  Widget build(BuildContext context) {
    final counts = player.featureCountByCategory(catalog);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: player.isHomeTeam
                    ? AppColors.homeTeam
                    : AppColors.awayTeam,
                child: Text(
                  '#${player.jerseyNumber}',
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
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${player.position} • Avg Skill Power: ${player.averageSkillRating.toStringAsFixed(0)}/100',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              // Total Feature Count Badge
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      '${player.featureCount}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      'FEATURES',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Category counts breakdown
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: SkillCategory.values.map((category) {
              final count = counts[category] ?? 0;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: category.color.withValues(alpha: count > 0 ? 0.16 : 0.06),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(category.icon, size: 13, color: category.color),
                    const SizedBox(width: 4),
                    Text(
                      '${category.label}: $count',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: count > 0
                            ? category.color
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          if (player.skills.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            ...player.skills.map((entry) {
              final def = catalog[entry.skillId];
              if (def == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(def.category.icon, size: 16, color: def.category.color),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 110,
                      child: Text(
                        def.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                        ),
                        child: Slider(
                          value: entry.rating.toDouble(),
                          min: 1,
                          max: 100,
                          activeColor: def.category.color,
                          onChanged: (v) =>
                              onRatingChanged(entry.skillId, v.round()),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${entry.rating}',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: def.category.color,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Remove feature',
                      onPressed: () => onRemoveSkill(entry.skillId),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _SkillBoardCard extends StatelessWidget {
  const _SkillBoardCard({
    required this.skill,
    required this.isAssigned,
    required this.assignedRating,
    required this.holdersCount,
    required this.onToggleAssign,
    required this.onEdit,
    required this.onDelete,
  });

  final SkillDefinition skill;
  final bool isAssigned;
  final int? assignedRating;
  final int holdersCount;
  final VoidCallback? onToggleAssign;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final accent = skill.category.color;
    return InkWell(
      onTap: onToggleAssign,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isAssigned
              ? accent.withValues(alpha: 0.14)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isAssigned ? accent : AppColors.border,
            width: isAssigned ? 1.6 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(skill.category.icon, size: 16, color: accent),
                ),
                const Spacer(),
                if (isAssigned)
                  Icon(Icons.check_circle_rounded, size: 18, color: accent),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  iconColor: AppColors.textMuted,
                  onSelected: (v) {
                    if (v == 'edit') onEdit();
                    if (v == 'delete') onDelete();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit skill')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete from board'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              skill.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
            if (skill.description.isNotEmpty) ...[
              const SizedBox(height: 2),
              Expanded(
                child: Text(
                  skill.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ] else
              const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$holdersCount ${holdersCount == 1 ? 'player' : 'players'}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                Text(
                  isAssigned
                      ? 'Rated ${assignedRating ?? 80}'
                      : '+ Assign',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isAssigned ? accent : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
