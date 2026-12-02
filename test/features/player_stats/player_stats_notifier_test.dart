import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/data/local_player_stats_store.dart';
import 'package:captain/features/player_stats/data/supabase_player_stats_sync.dart';
import 'package:captain/features/player_stats/data/weekly_stats_export_service.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/player_stats/domain/player_skill.dart';
import 'package:captain/features/tactical_board/domain/player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCloudSync extends SupabasePlayerStatsSync {
  _FakeCloudSync({this.cloudPayload});

  CloudPlayerStatsPayload? cloudPayload;

  final List<String> upsertedPlayers = [];
  final List<String> upsertedSkillClicks = [];
  final List<String> upsertedMatches = [];
  final List<String> loggedWeeklyExports = [];
  var resetWeeklyClicksCount = 0;

  @override
  bool get isAuthenticated => true;

  @override
  Future<void> upsertPlayerStats(PlayerManualStats player) async {
    upsertedPlayers.add('${player.id}:${player.goals}:${player.totalSkillClicks}');
  }

  @override
  Future<void> upsertAssignedSkill({
    required String playerId,
    required PlayerSkillEntry entry,
  }) async {
    upsertedSkillClicks.add('$playerId:${entry.skillId}:${entry.count}');
  }

  @override
  Future<void> upsertMatchResult(MatchResultEntry match) async {
    upsertedMatches.add(match.opponent);
  }

  @override
  Future<void> logWeeklyExport({
    required String isoWeek,
    required String format,
    required double homeOverall,
    required double awayOverall,
    required int totalClicks,
  }) async {
    loggedWeeklyExports.add('$isoWeek:$format:$totalClicks');
  }

  @override
  Future<void> resetWeeklyClicksInCloud() async {
    resetWeeklyClicksCount++;
  }

  @override
  Future<CloudPlayerStatsPayload?> pullAllFromCloud() async => cloudPayload;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PlayerStatsNotifier — manual stats & overall results', () {
    test('updates player manual stats and recomputes overall summary', () async {
      final prefs = await SharedPreferences.getInstance();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        autoLoad: false,
      );

      final beforeGoals = notifier.state.overallSummary.totalGoals;
      final striker = notifier.state.players.first;

      notifier.incrementStat(striker.id, PlayerStatField.goals, 2);
      notifier.incrementStat(striker.id, PlayerStatField.assists, 1);
      notifier.incrementStat(striker.id, PlayerStatField.shotsOnTarget, 3);
      notifier.setManualRating(striker.id, 9.2);

      final updated =
          notifier.state.players.firstWhere((p) => p.id == striker.id);
      expect(updated.goals, striker.goals + 2);
      expect(updated.assists, striker.assists + 1);
      expect(updated.shotsOnTarget, striker.shotsOnTarget + 3);
      expect(updated.shots, greaterThanOrEqualTo(updated.shotsOnTarget));
      expect(updated.manualRating, 9.2);
      expect(notifier.state.overallSummary.totalGoals, beforeGoals + 2);
    });

    test('logs match results and calculates W/D/L, GD, points, and win rate',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        autoLoad: false,
      );

      final initialMatches = notifier.state.overallSummary.matchesPlayed;
      notifier.addMatchResult(
        opponent: 'Al-Talaba',
        goalsFor: 2,
        goalsAgainst: 2,
        date: DateTime(2026, 12, 1),
      );
      notifier.addMatchResult(
        opponent: 'Erbil SC',
        goalsFor: 0,
        goalsAgainst: 1,
        date: DateTime(2026, 12, 2),
      );

      final summary = notifier.state.overallSummary;
      expect(summary.matchesPlayed, initialMatches + 2);
      expect(summary.wins, 1);
      expect(summary.draws, 1);
      expect(summary.losses, 1);
      expect(summary.points, 4);
      expect(summary.teamGoalsFor, 6);
      expect(summary.teamGoalsAgainst, 4);
      expect(summary.goalDifference, 2);
    });

    test('syncs new players from the Tactical Board without duplicating',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        autoLoad: false,
      );

      final added = notifier.syncFromTacticalBoard(const [
        Player(id: 'b1', number: 99, x: 0.5, y: 0.5, label: 'CF'),
        Player(id: 'b2', number: 1, x: 0.5, y: 0.9, label: 'GK'), // already exists
      ]);

      expect(added, 1);
      expect(notifier.state.players.any((p) => p.jerseyNumber == 99), isTrue);
    });
  });

  group('PlayerStatsNotifier — feature counter & Skills Board', () {
    test('adds skill to board, assigns to player, counts features, and removes cleanly',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        autoLoad: false,
      );

      final player = notifier.addPlayer(
        name: 'Mohanad Ali',
        jerseyNumber: 18,
        position: 'ST',
      );
      expect(notifier.countFeaturesForPlayer(player.id), 0);

      final customSkill = notifier.addSkillToBoard(
        name: 'Trivela Pass',
        category: SkillCategory.technical,
        description: 'Outside-foot curving pass',
      );
      expect(
        notifier.state.skillsBoard.any((s) => s.id == customSkill.id),
        isTrue,
      );

      notifier.togglePlayerSkill(player.id, customSkill.id, defaultRating: 91);
      notifier.togglePlayerSkill(player.id, 'skill_pace', defaultRating: 88);

      expect(notifier.countFeaturesForPlayer(player.id), 2);
      expect(notifier.state.playersCountForSkill(customSkill.id), 1);

      final updatedPlayer =
          notifier.state.players.firstWhere((p) => p.id == player.id);
      final categoryCounts =
          updatedPlayer.featureCountByCategory(notifier.state.skillCatalog);
      expect(categoryCounts[SkillCategory.technical], 1);
      expect(categoryCounts[SkillCategory.physical], 1);

      // Removing a skill from the board also removes it from players
      notifier.removeSkillFromBoard(customSkill.id);
      expect(notifier.countFeaturesForPlayer(player.id), 1);
      expect(
        notifier.state.skillsBoard.any((s) => s.id == customSkill.id),
        isFalse,
      );
    });

    test('persists and restores players, stats, matches, and skills board',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final store = LocalPlayerStatsStore(prefs);
      final writer = PlayerStatsNotifier(store, autoLoad: false);

      final created = writer.addPlayer(
        name: 'Ali Adnan',
        jerseyNumber: 53,
        position: 'LB',
      );
      writer.incrementStat(created.id, PlayerStatField.goals, 3);
      final skill = writer.addSkillToBoard(
        name: 'Knuckleball Free Kick',
        category: SkillCategory.custom,
      );
      writer.togglePlayerSkill(created.id, skill.id, defaultRating: 94);

      // Allow fire-and-forget SharedPreferences write to flush
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final reader = PlayerStatsNotifier(store, autoLoad: false);
      await reader.load();

      final restored =
          reader.state.players.firstWhere((p) => p.id == created.id);
      expect(restored.goals, 3);
      expect(restored.featureCount, 1);
      expect(restored.skillEntry(skill.id)?.rating, 94);
    });
  });

  group('Dual-Team Playground skill clicks, overalls & Weekly Export', () {
    test('records skill clicks on Home & Away players, updates overalls, and supports undo',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        autoLoad: false,
      );

      final homePlayer = notifier.state.homePlayers.first;
      final awayPlayer = notifier.state.awayPlayers.first;
      final initialHomeClicks = notifier.state.homeTeamSummary.totalSkillClicks;
      final initialAwayClicks = notifier.state.awayTeamSummary.totalSkillClicks;
      final initialHomeOverall = homePlayer.computedOverall;

      notifier.recordSkillClick(homePlayer.id, 'skill_dribbling');
      notifier.recordSkillClick(homePlayer.id, 'skill_dribbling');
      notifier.recordSkillClick(awayPlayer.id, 'skill_pressing');

      final updatedHome =
          notifier.state.players.firstWhere((p) => p.id == homePlayer.id);
      expect(updatedHome.countForSkill('skill_dribbling'), 2);
      expect(updatedHome.computedOverall, greaterThan(initialHomeOverall));
      expect(
        notifier.state.homeTeamSummary.totalSkillClicks,
        initialHomeClicks + 2,
      );
      expect(
        notifier.state.awayTeamSummary.totalSkillClicks,
        initialAwayClicks + 1,
      );

      // Undo reverses the last click (awayPlayer pressing)
      notifier.undoLastSkillClick();
      expect(
        notifier.state.awayTeamSummary.totalSkillClicks,
        initialAwayClicks,
      );
    });

    test('generates weekly CSV, JSON, and PDF reports and tracks weekly export cadence',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        autoLoad: false,
      );
      const exportService = WeeklyStatsExportService();

      expect(notifier.state.isWeeklyExportDue, isTrue);

      final csv = exportService.buildCsv(notifier.state);
      expect(csv, contains('TEAM OVERALL SUMMARY'));
      expect(csv, contains('Home Team'));
      expect(csv, contains('Away Team'));
      expect(csv, contains('1v1 Dribbling'));

      final json = exportService.buildJson(notifier.state);
      expect(json, contains('captain_weekly_stats_and_skills'));
      expect(json, contains('teamOveralls'));

      final pdfBytes = await exportService.buildPdf(notifier.state);
      expect(pdfBytes.length, greaterThan(500));

      notifier.recordWeeklyExport(
        WeeklyExportRecord(
          id: 'exp_1',
          weekLabel: WeeklyStatsExportService.weekLabelFor(DateTime.now()),
          exportedAt: DateTime.now(),
          format: 'PDF',
          filePath: '/tmp/test.pdf',
          totalPlayers: notifier.state.players.length,
          totalSkillClicks: notifier.state.totalSkillClicksAllPlayers,
        ),
      );

      expect(notifier.state.isWeeklyExportDue, isFalse);
      expect(notifier.state.weeklyExports.length, 1);
    });
  });

  group('Offline-First Supabase Cloud Sync', () {
    test('debounces rapid skill clicks and fires background cloud upserts', () async {
      final prefs = await SharedPreferences.getInstance();
      final fakeCloud = _FakeCloudSync();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        cloudSync: fakeCloud,
        autoLoad: false,
        cloudSyncDebounce: const Duration(milliseconds: 40),
      );

      final player = notifier.state.homePlayers.first;
      notifier.incrementStat(player.id, PlayerStatField.goals, 1);

      // 4 rapid clicks should collapse into 1 debounced cloud sync call
      notifier.recordSkillClick(player.id, 'skill_vision');
      notifier.recordSkillClick(player.id, 'skill_vision');
      notifier.recordSkillClick(player.id, 'skill_vision');
      notifier.recordSkillClick(player.id, 'skill_vision');

      notifier.addMatchResult(
        opponent: 'Al-Najaf',
        goalsFor: 3,
        goalsAgainst: 0,
        date: DateTime(2026, 12, 2),
      );

      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(fakeCloud.upsertedSkillClicks.length, 1);
      expect(fakeCloud.upsertedSkillClicks.single, '${player.id}:skill_vision:4');
      expect(fakeCloud.upsertedMatches, contains('Al-Najaf'));

      notifier.resetWeeklySkillClicks();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(fakeCloud.resetWeeklyClicksCount, 1);
    });

    test('parses PlayerManualStats.fromCloudMap with team_side and JSONB skill_clicks',
        () {
      final parsed = PlayerManualStats.fromCloudMap({
        'player_id': 'away_9',
        'player_name': 'Mohanad Ali',
        'jersey_number': 9,
        'position': 'ST',
        'team_side': 'away',
        'goals': 4,
        'manual_rating': 8.5,
        'skill_clicks': {'skill_finishing': 6, 'skill_pace': 3},
      });

      expect(parsed.isHomeTeam, isFalse);
      expect(parsed.teamSide, 'away');
      expect(parsed.goals, 4);
      expect(parsed.countForSkill('skill_finishing'), 6);
      expect(parsed.countForSkill('skill_pace'), 3);
      expect(parsed.totalSkillClicks, 9);
    });

    test('pulls cloud snapshot and caches it locally on a new device', () async {
      final prefs = await SharedPreferences.getInstance();
      final fakeCloud = _FakeCloudSync(
        cloudPayload: const CloudPlayerStatsPayload(
          players: [
            PlayerManualStats(
              id: 'cloud_p1',
              name: 'Cloud Captain',
              jerseyNumber: 10,
              position: 'CAM',
              goals: 7,
              skills: [
                PlayerSkillEntry(skillId: 'skill_vision', rating: 92, count: 6),
              ],
            ),
          ],
          skillsBoard: kDefaultSkillsBoard,
          matches: [],
        ),
      );

      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        cloudSync: fakeCloud,
        autoLoad: false,
      );

      final ok = await notifier.syncFromCloud();
      expect(ok, isTrue);
      expect(notifier.state.players.single.name, 'Cloud Captain');
      expect(notifier.state.players.single.goals, 7);
      expect(notifier.state.players.single.countForSkill('skill_vision'), 6);
      expect(notifier.state.lastSyncedAt, isNotNull);
    });

    test('syncFrom3DBoard updates/adds players for target team side and supports quick-tap active skill',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        autoLoad: false,
      );

      final synced = notifier.syncFrom3DBoard(
        boardPlayers: const [
          Player(id: '3d_1', number: 77, x: 0.3, y: 0.4, label: 'LW', isHomeTeam: false),
        ],
        isHomeTeam: false,
      );
      expect(synced, 1);

      final added = notifier.state.awayPlayers
          .firstWhere((p) => p.jerseyNumber == 77);
      expect(added.position, 'LW');

      notifier.selectActiveSkill('skill_dribbling');
      notifier.incrementActiveSkillForPlayer(added.id);

      final updated =
          notifier.state.players.firstWhere((p) => p.id == added.id);
      expect(updated.countForSkill('skill_dribbling'), 1);
    });

    test('seedDefault11v11Squads fills empty Home/Away sides without overwriting existing ones',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final notifier = PlayerStatsNotifier(
        LocalPlayerStatsStore(prefs),
        autoLoad: false,
      );

      // Remove all away players to simulate an empty away side
      for (final p in notifier.state.awayPlayers) {
        notifier.deletePlayer(p.id);
      }
      expect(notifier.state.awayPlayers, isEmpty);
      final homeCountBefore = notifier.state.homePlayers.length;

      final seeded = notifier.seedDefault11v11Squads();
      expect(seeded, 11);
      expect(notifier.state.awayPlayers.length, 11);
      expect(notifier.state.homePlayers.length, homeCountBefore);
    });
  });
}
