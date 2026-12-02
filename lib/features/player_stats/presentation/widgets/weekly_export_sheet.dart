import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/data/weekly_stats_export_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bottom sheet for Weekly Data Export (PDF, CSV, JSON), export history,
/// and starting a fresh week after archiving.
class WeeklyExportSheet extends ConsumerStatefulWidget {
  const WeeklyExportSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const WeeklyExportSheet(),
    );
  }

  @override
  ConsumerState<WeeklyExportSheet> createState() => _WeeklyExportSheetState();
}

class _WeeklyExportSheetState extends ConsumerState<WeeklyExportSheet> {
  final _service = const WeeklyStatsExportService();
  WeeklyExportFormat? _exportingFormat;

  Future<void> _runExport(WeeklyExportFormat format) async {
    if (_exportingFormat != null) return;
    setState(() => _exportingFormat = format);
    try {
      final state = ref.read(playerStatsProvider);
      final record = await _service.exportAndShare(
        state: state,
        format: format,
      );
      ref.read(playerStatsProvider.notifier).recordWeeklyExport(record);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Weekly ${format.label} exported for ${record.weekLabel}',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _exportingFormat = null);
    }
  }

  Future<void> _confirmStartNewWeek() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Start New Week?'),
        content: const Text(
          'This resets all players\' live skill click counters to 0 for the new week while keeping your squads, Skills Board, and past weekly export history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Start New Week'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(playerStatsProvider.notifier).resetWeeklySkillClicks();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Skill click counters reset for the new week.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerStatsProvider);
    final home = state.homeTeamSummary;
    final away = state.awayTeamSummary;
    final currentWeek = WeeklyStatsExportService.weekLabelFor(DateTime.now());

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.calendar_month_rounded, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Weekly Data Export',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          currentWeek,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: state.isWeeklyExportDue
                          ? AppColors.gold.withValues(alpha: 0.16)
                          : AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      state.isWeeklyExportDue ? 'Due this week' : 'Up to date',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: state.isWeeklyExportDue
                            ? AppColors.gold
                            : AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Snapshot summary
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _MiniSummary(
                      label: 'Home Overall',
                      value: home.averagePlayerOverall.toStringAsFixed(1),
                      color: AppColors.homeTeam,
                    ),
                    _MiniSummary(
                      label: 'Away Overall',
                      value: away.averagePlayerOverall.toStringAsFixed(1),
                      color: AppColors.awayTeam,
                    ),
                    _MiniSummary(
                      label: 'Total Clicks',
                      value: '${state.totalSkillClicksAllPlayers}',
                      color: AppColors.primary,
                    ),
                    _MiniSummary(
                      label: 'Players',
                      value: '${state.players.length}',
                      color: AppColors.textPrimary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'EXPORT FORMAT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              _ExportFormatTile(
                icon: Icons.picture_as_pdf_rounded,
                color: AppColors.danger,
                title: 'Weekly PDF Report',
                subtitle:
                    'Printable Home vs Away overalls & full per-player skill tables',
                loading: _exportingFormat == WeeklyExportFormat.pdf,
                onTap: () => _runExport(WeeklyExportFormat.pdf),
              ),
              const SizedBox(height: 8),
              _ExportFormatTile(
                icon: Icons.table_chart_rounded,
                color: AppColors.success,
                title: 'Weekly CSV Spreadsheet',
                subtitle:
                    'Excel / Google Sheets compatible with every skill click column',
                loading: _exportingFormat == WeeklyExportFormat.csv,
                onTap: () => _runExport(WeeklyExportFormat.csv),
              ),
              const SizedBox(height: 8),
              _ExportFormatTile(
                icon: Icons.data_object_rounded,
                color: AppColors.info,
                title: 'Weekly JSON Backup',
                subtitle:
                    'Full raw backup of players, skills board, clicks & match results',
                loading: _exportingFormat == WeeklyExportFormat.json,
                onTap: () => _runExport(WeeklyExportFormat.json),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _confirmStartNewWeek,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Start New Week (Reset Skill Clicks)'),
              ),
              if (state.weeklyExports.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'RECENT WEEKLY EXPORTS (${state.weeklyExports.length})',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                ...state.weeklyExports.take(4).map((record) {
                  final d = record.exportedAt;
                  final dateStr =
                      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            record.format,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.weekLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                '$dateStr • ${record.totalPlayers} players • ${record.totalSkillClicks} clicks',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniSummary extends StatelessWidget {
  const _MiniSummary({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _ExportFormatTile extends StatelessWidget {
  const _ExportFormatTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.loading,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: loading ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (loading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(Icons.ios_share_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
