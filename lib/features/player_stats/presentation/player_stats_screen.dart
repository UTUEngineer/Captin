import 'package:captain/core/theme/app_colors.dart';
import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/presentation/widgets/add_match_result_dialog.dart';
import 'package:captain/features/player_stats/presentation/widgets/add_skill_dialog.dart';
import 'package:captain/features/player_stats/presentation/widgets/dual_playground_tab.dart';
import 'package:captain/features/player_stats/presentation/widgets/overall_results_tab.dart';
import 'package:captain/features/player_stats/presentation/widgets/player_stats_editor_sheet.dart';
import 'package:captain/features/player_stats/presentation/widgets/player_stats_tab.dart';
import 'package:captain/features/player_stats/presentation/widgets/skills_board_tab.dart';
import 'package:captain/features/player_stats/presentation/widgets/weekly_export_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hub screen for:
/// 0. Dual Pitch (Split 2-Team Playgrounds with live 1-click skill counting & overalls)
/// 1. Overall Results (team record + squad aggregate stats + leaders)
/// 2. Player Stats (all players with manual stats steppers & full editor)
/// 3. Skills Board (add/contain skills & count features for any player)
class PlayerStatsScreen extends ConsumerStatefulWidget {
  const PlayerStatsScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  final int initialTabIndex;

  @override
  ConsumerState<PlayerStatsScreen> createState() => _PlayerStatsScreenState();
}

class _PlayerStatsScreenState extends ConsumerState<PlayerStatsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openPlayerSkills(String playerId) {
    ref.read(playerStatsProvider.notifier).selectPlayer(playerId);
    _tabController.animateTo(3);
  }

  Future<void> _confirmResetStats() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Reset Manual Statistics?'),
        content: const Text(
          'This resets all players\' manual match stats (goals, assists, passes, tackles, cards) to zero while keeping your squad and Skills Board intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset Stats'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(playerStatsProvider.notifier).resetAllPlayerStats();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerStatsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Stats & Skills Suite'),
        actions: [
          IconButton(
            tooltip: state.isSyncing
                ? 'Syncing with Supabase...'
                : 'Cloud Sync (Supabase)',
            onPressed: state.isSyncing
                ? null
                : () async {
                    final synced = await ref
                        .read(playerStatsProvider.notifier)
                        .pushAllToCloud();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          synced
                              ? 'Synced players, skills & results to Supabase.'
                              : 'Working Offline-First (sign in to sync with Supabase).',
                        ),
                      ),
                    );
                  },
            icon: state.isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    state.lastSyncedAt != null
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_sync_outlined,
                    color: state.lastSyncedAt != null
                        ? AppColors.primary
                        : null,
                  ),
          ),
          IconButton(
            tooltip: 'Weekly Export (PDF / CSV / JSON)',
            onPressed: () => WeeklyExportSheet.show(context),
            icon: Badge(
              isLabelVisible: state.isWeeklyExportDue,
              smallSize: 8,
              child: const Icon(Icons.ios_share_rounded),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Quick actions',
            onSelected: (action) {
              switch (action) {
                case 'weekly_export':
                  WeeklyExportSheet.show(context);
                case 'add_player':
                  AddPlayerDialog.show(context);
                case 'log_match':
                  AddMatchResultDialog.show(context);
                case 'add_skill':
                  AddSkillDialog.show(
                    context,
                    assignToPlayerId: state.selectedPlayer?.id,
                  );
                case 'reset_stats':
                  _confirmResetStats();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'weekly_export',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.calendar_month_outlined),
                  title: Text('Weekly Data Export'),
                ),
              ),
              PopupMenuItem(
                value: 'add_player',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.person_add_outlined),
                  title: Text('Add Player'),
                ),
              ),
              PopupMenuItem(
                value: 'log_match',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.emoji_events_outlined),
                  title: Text('Log Match Result'),
                ),
              ),
              PopupMenuItem(
                value: 'add_skill',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.auto_awesome_outlined),
                  title: Text('Add Skill to Board'),
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'reset_stats',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.restart_alt, color: AppColors.danger),
                  title: Text(
                    'Reset All Player Stats',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(
              icon: Icon(Icons.sports_soccer_rounded, size: 19),
              text: '2-Team Pitch',
            ),
            Tab(
              icon: Icon(Icons.leaderboard_outlined, size: 19),
              text: 'Overall Results',
            ),
            Tab(
              icon: Icon(Icons.groups_outlined, size: 19),
              text: 'Player Stats',
            ),
            Tab(
              icon: Icon(Icons.dashboard_customize_outlined, size: 19),
              text: 'Skills Board',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const DualPlaygroundTab(),
          OverallResultsTab(onOpenPlayerSkills: _openPlayerSkills),
          PlayerStatsTab(onOpenPlayerSkills: _openPlayerSkills),
          const SkillsBoardTab(),
        ],
      ),
    );
  }
}
