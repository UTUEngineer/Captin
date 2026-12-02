import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Standard international football position abbreviations.
const List<String> kInternationalPositions = [
  'GK',
  'RB',
  'RWB',
  'CB',
  'LB',
  'LWB',
  'CDM',
  'CM',
  'CAM',
  'RM',
  'LM',
  'RW',
  'LW',
  'CF',
  'ST',
];

/// Full manual statistics editor + player profile & feature count summary sheet.
class PlayerStatsEditorSheet extends ConsumerStatefulWidget {
  const PlayerStatsEditorSheet({
    super.key,
    required this.playerId,
    this.onOpenSkillsBoard,
  });

  final String playerId;
  final VoidCallback? onOpenSkillsBoard;

  static Future<void> show(
    BuildContext context, {
    required String playerId,
    VoidCallback? onOpenSkillsBoard,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => PlayerStatsEditorSheet(
          playerId: playerId,
          onOpenSkillsBoard: onOpenSkillsBoard,
        ),
      ),
    );
  }

  @override
  ConsumerState<PlayerStatsEditorSheet> createState() =>
      _PlayerStatsEditorSheetState();
}

class _PlayerStatsEditorSheetState
    extends ConsumerState<PlayerStatsEditorSheet> {
  late TextEditingController _notesController;
  var _notesInitialized = false;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerStatsProvider);
    final player = state.players.cast<PlayerManualStats?>().firstWhere(
          (p) => p?.id == widget.playerId,
          orElse: () => null,
        );

    if (player == null) {
      return const Center(child: Text('Player not found'));
    }

    if (!_notesInitialized) {
      _notesInitialized = true;
      _notesController.text = player.notes;
    }

    final notifier = ref.read(playerStatsProvider.notifier);

    return SafeArea(
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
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
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${player.position} • ${player.featureCount} Features Assigned',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onOpenSkillsBoard != null)
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onOpenSkillsBoard!();
                    },
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: Text('Skills (${player.featureCount})'),
                  ),
                IconButton(
                  tooltip: 'Delete player',
                  onPressed: () {
                    notifier.deletePlayer(player.id);
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // International Position Selector Dropdown
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.sports_soccer_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Position (International)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: kInternationalPositions
                                  .contains(player.position.toUpperCase())
                              ? player.position.toUpperCase()
                              : 'CM',
                          dropdownColor: AppColors.surface,
                          items: kInternationalPositions
                              .map(
                                (pos) => DropdownMenuItem(
                                  value: pos,
                                  child: Text(
                                    pos,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.gold,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (nextPos) {
                            if (nextPos == null) return;
                            notifier.updatePlayer(
                              player.copyWith(position: nextPos),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Manual Rating Slider
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Manual Match Rating',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              player.manualRating.toStringAsFixed(1),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: player.manualRating,
                        min: 0.0,
                        max: 10.0,
                        divisions: 100,
                        label: player.manualRating.toStringAsFixed(1),
                        onChanged: (v) => notifier.setManualRating(
                          player.id,
                          double.parse(v.toStringAsFixed(1)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: 'Appearance & Attacking'),
                _StatStepperRow(
                  label: 'Matches Played',
                  value: player.matchesPlayed,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.matchesPlayed,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Minutes Played',
                  value: player.minutesPlayed,
                  step: 15,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.minutesPlayed,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Goals',
                  value: player.goals,
                  accent: AppColors.primary,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.goals,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Assists',
                  value: player.assists,
                  accent: AppColors.info,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.assists,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Total Shots',
                  value: player.shots,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.shots,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Shots on Target',
                  value: player.shotsOnTarget,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.shotsOnTarget,
                    d,
                  ),
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: 'Passing & Defending'),
                _StatStepperRow(
                  label: 'Passes Completed',
                  value: player.passesCompleted,
                  step: 5,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.passesCompleted,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Key Passes',
                  value: player.keyPasses,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.keyPasses,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Tackles Won',
                  value: player.tackles,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.tackles,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Interceptions',
                  value: player.interceptions,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.interceptions,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Saves (GK)',
                  value: player.saves,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.saves,
                    d,
                  ),
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: 'Discipline'),
                _StatStepperRow(
                  label: 'Yellow Cards',
                  value: player.yellowCards,
                  accent: AppColors.gold,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.yellowCards,
                    d,
                  ),
                ),
                _StatStepperRow(
                  label: 'Red Cards',
                  value: player.redCards,
                  accent: AppColors.danger,
                  onDelta: (d) => notifier.incrementStat(
                    player.id,
                    PlayerStatField.redCards,
                    d,
                  ),
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: 'Coach Notes'),
                TextField(
                  controller: _notesController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Add tactical notes or performance observations...',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => notifier.updatePlayer(
                    player.copyWith(notes: value),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _StatStepperRow extends StatelessWidget {
  const _StatStepperRow({
    required this.label,
    required this.value,
    required this.onDelta,
    this.step = 1,
    this.accent,
  });

  final String label;
  final int value;
  final int step;
  final Color? accent;
  final ValueChanged<int> onDelta;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: value > 0 ? () => onDelta(-step) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 44,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: accent ?? AppColors.textPrimary,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => onDelta(step),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}

/// Dialog to add a new player to the manual stats & skills roster.
class AddPlayerDialog extends ConsumerStatefulWidget {
  const AddPlayerDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const AddPlayerDialog(),
    );
  }

  @override
  ConsumerState<AddPlayerDialog> createState() => _AddPlayerDialogState();
}

class _AddPlayerDialogState extends ConsumerState<AddPlayerDialog> {
  final _nameController = TextEditingController();
  final _numberController = TextEditingController(text: '14');
  String _position = 'CM';
  bool _isHomeTeam = true;

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final numVal = int.tryParse(_numberController.text.trim()) ?? 0;

    ref.read(playerStatsProvider.notifier).addPlayer(
          name: name,
          jerseyNumber: numVal.clamp(0, 99),
          position: _position,
          isHomeTeam: _isHomeTeam,
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        'Add Player',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Player Name',
                hintText: 'e.g. Mohanad Ali',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _numberController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Jersey #'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _position,
                    decoration: const InputDecoration(labelText: 'Position'),
                    items: kInternationalPositions
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _position = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Home Squad')),
                ButtonSegment(value: false, label: Text('Away / Opponent')),
              ],
              selected: {_isHomeTeam},
              onSelectionChanged: (v) => setState(() => _isHomeTeam = v.first),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Add Player'),
        ),
      ],
    );
  }
}
