import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AddMatchResultDialog extends ConsumerStatefulWidget {
  const AddMatchResultDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const AddMatchResultDialog(),
    );
  }

  @override
  ConsumerState<AddMatchResultDialog> createState() =>
      _AddMatchResultDialogState();
}

class _AddMatchResultDialogState extends ConsumerState<AddMatchResultDialog> {
  final _opponentController = TextEditingController();
  final _competitionController = TextEditingController(text: 'League');
  final _notesController = TextEditingController();
  var _goalsFor = 2;
  var _goalsAgainst = 1;
  var _isHome = true;

  @override
  void dispose() {
    _opponentController.dispose();
    _competitionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _save() {
    final opponent = _opponentController.text.trim();
    if (opponent.isEmpty) return;

    ref.read(playerStatsProvider.notifier).addMatchResult(
          opponent: opponent,
          goalsFor: _goalsFor,
          goalsAgainst: _goalsAgainst,
          date: DateTime.now(),
          isHome: _isHome,
          competition: _competitionController.text.trim(),
          notes: _notesController.text.trim(),
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        'Log Match Result',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _opponentController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Opponent Team',
                hintText: 'e.g. Al-Quwa Al-Jawiya',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _competitionController,
              decoration: const InputDecoration(
                labelText: 'Competition',
                hintText: 'League, Cup, Friendly',
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Home')),
                ButtonSegment(value: false, label: Text('Away')),
              ],
              selected: {_isHome},
              onSelectionChanged: (v) => setState(() => _isHome = v.first),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _ScoreCounter(
                    label: 'Goals For',
                    value: _goalsFor,
                    color: AppColors.primary,
                    onChanged: (v) => setState(() => _goalsFor = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '-',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  child: _ScoreCounter(
                    label: 'Goals Against',
                    value: _goalsAgainst,
                    color: AppColors.danger,
                    onChanged: (v) => setState(() => _goalsAgainst = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Match Notes (optional)',
              ),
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
          onPressed: _save,
          child: const Text('Save Result'),
        ),
      ],
    );
  }
}

class _ScoreCounter extends StatelessWidget {
  const _ScoreCounter({
    required this.label,
    required this.value,
    required this.color,
    required this.onChanged,
  });

  final String label;
  final int value;
  final Color color;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: value > 0 ? () => onChanged(value - 1) : null,
                icon: const Icon(Icons.remove_circle_outline, size: 20),
              ),
              Text(
                '$value',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => onChanged(value + 1),
                icon: const Icon(Icons.add_circle_outline, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
