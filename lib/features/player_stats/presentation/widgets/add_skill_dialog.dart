import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/domain/player_skill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Dialog to create or edit a skill/feature on the Skills Board.
class AddSkillDialog extends ConsumerStatefulWidget {
  const AddSkillDialog({
    super.key,
    this.existing,
    this.assignToPlayerId,
  });

  final SkillDefinition? existing;
  final String? assignToPlayerId;

  static Future<void> show(
    BuildContext context, {
    SkillDefinition? existing,
    String? assignToPlayerId,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => AddSkillDialog(
        existing: existing,
        assignToPlayerId: assignToPlayerId,
      ),
    );
  }

  @override
  ConsumerState<AddSkillDialog> createState() => _AddSkillDialogState();
}

class _AddSkillDialogState extends ConsumerState<AddSkillDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late SkillCategory _category;
  var _assignImmediately = true;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _descController =
        TextEditingController(text: widget.existing?.description ?? '');
    _category = widget.existing?.category ?? SkillCategory.technical;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final notifier = ref.read(playerStatsProvider.notifier);
    if (widget.existing != null) {
      notifier.updateSkillOnBoard(
        widget.existing!.copyWith(
          name: name,
          category: _category,
          description: _descController.text.trim(),
        ),
      );
    } else {
      final created = notifier.addSkillToBoard(
        name: name,
        category: _category,
        description: _descController.text.trim(),
      );
      if (_assignImmediately && widget.assignToPlayerId != null) {
        notifier.togglePlayerSkill(widget.assignToPlayerId!, created.id);
      }
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        isEdit ? 'Edit Skill on Board' : 'Add Skill to Board',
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
                labelText: 'Skill / Feature Name',
                hintText: 'e.g. Trivela Pass, Weak Foot, Box-to-Box',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<SkillCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: SkillCategory.values.map((c) {
                return DropdownMenuItem(
                  value: c,
                  child: Row(
                    children: [
                      Icon(c.icon, size: 18, color: c.color),
                      const SizedBox(width: 8),
                      Text(c.label),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                hintText: 'How this skill impacts match play',
              ),
            ),
            if (!isEdit && widget.assignToPlayerId != null) ...[
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _assignImmediately,
                onChanged: (v) =>
                    setState(() => _assignImmediately = v ?? true),
                title: const Text(
                  'Assign to selected player immediately',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ],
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
          child: Text(isEdit ? 'Save Changes' : 'Add to Board'),
        ),
      ],
    );
  }
}
