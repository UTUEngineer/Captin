import 'package:captain/core/config/app_config.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/player_stats/domain/player_skill.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Parsed cloud snapshot returned by [SupabasePlayerStatsSync.pullAllFromCloud].
class CloudPlayerStatsPayload {
  const CloudPlayerStatsPayload({
    required this.players,
    required this.skillsBoard,
    required this.matches,
    this.weeklyExports = const [],
  });

  final List<PlayerManualStats> players;
  final List<SkillDefinition> skillsBoard;
  final List<MatchResultEntry> matches;
  final List<WeeklyExportRecord> weeklyExports;

  bool get isEmpty =>
      players.isEmpty &&
      skillsBoard.isEmpty &&
      matches.isEmpty &&
      weeklyExports.isEmpty;
}

/// Offline-first background cloud sync layer backed by Supabase.
///
/// Supports dual-team (`home` / `away`), JSONB `skill_clicks`, `live_overall`,
/// and `weekly_export_logs` with safe no-op fallback when offline or unauthenticated.
class SupabasePlayerStatsSync {
  SupabasePlayerStatsSync({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient? get _client {
    if (_overrideClient != null) return _overrideClient;
    if (!AppConfig.isSupabaseConfigured) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  String? get _userId => _client?.auth.currentUser?.id;

  bool get isAuthenticated => _userId != null;

  Map<String, dynamic> _playerRow(String uid, PlayerManualStats player, String now) {
    return {
      'user_id': uid,
      'player_id': player.id,
      'player_name': player.name,
      'jersey_number': player.jerseyNumber,
      'position': player.position,
      'team_side': player.teamSide,
      'is_home_team': player.isHomeTeam,
      'pitch_x': player.effectivePitchX,
      'pitch_y': player.effectivePitchY,
      'matches': player.matchesPlayed,
      'minutes': player.minutesPlayed,
      'goals': player.goals,
      'assists': player.assists,
      'shots': player.shots,
      'shots_on_target': player.shotsOnTarget,
      'passes': player.passesCompleted,
      'key_passes': player.keyPasses,
      'tackles': player.tackles,
      'interceptions': player.interceptions,
      'saves': player.saves,
      'yellow_cards': player.yellowCards,
      'red_cards': player.redCards,
      'manual_rating': player.manualRating,
      'live_overall': double.parse(player.computedOverall.toStringAsFixed(1)),
      'skill_clicks': player.skillClicksMap,
      'coach_notes': player.notes,
      'updated_at': now,
    };
  }

  /// Upserts one player's manual stats, team side, live overall, and JSONB skill clicks.
  Future<void> upsertPlayerStats(PlayerManualStats player) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client.from('player_manual_stats').upsert(
            _playerRow(uid, player, DateTime.now().toIso8601String()),
            onConflict: 'user_id,team_side,player_id',
          );
    } catch (e) {
      debugPrint('Supabase Sync Warning (PlayerStats): $e');
    }
  }

  /// Batch upserts all players' stats.
  Future<void> upsertAllPlayers(List<PlayerManualStats> players) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null || players.isEmpty) return;

    try {
      final now = DateTime.now().toIso8601String();
      final rows = players.map((p) => _playerRow(uid, p, now)).toList();

      await client
          .from('player_manual_stats')
          .upsert(rows, onConflict: 'user_id,team_side,player_id');
    } catch (e) {
      debugPrint('Supabase Sync Warning (AllPlayers): $e');
    }
  }

  /// Deletes a player and their assigned skills from Supabase.
  Future<void> deletePlayerStats(String playerId) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client
          .from('player_manual_stats')
          .delete()
          .match({'user_id': uid, 'player_id': playerId});

      await client
          .from('player_assigned_skills')
          .delete()
          .match({'user_id': uid, 'player_id': playerId});
    } catch (e) {
      debugPrint('Supabase Sync Warning (DeletePlayer): $e');
    }
  }

  /// Upserts a skill definition on the coach's Skills Board catalog.
  Future<void> upsertSkillDefinition(SkillDefinition skill) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client.from('player_skills_catalog').upsert(
        {
          'user_id': uid,
          'skill_id': skill.id,
          'name': skill.name,
          'category': skill.category.name,
          'description': skill.description,
          'is_custom': skill.category == SkillCategory.custom,
          'updated_at': DateTime.now().toIso8601String(),
        },
        onConflict: 'user_id,skill_id',
      );
    } catch (e) {
      debugPrint('Supabase Sync Warning (SkillCatalog): $e');
    }
  }

  /// Deletes a skill from the catalog and all player assignments.
  Future<void> deleteSkillDefinition(String skillId) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client
          .from('player_skills_catalog')
          .delete()
          .match({'user_id': uid, 'skill_id': skillId});

      await client
          .from('player_assigned_skills')
          .delete()
          .match({'user_id': uid, 'skill_id': skillId});
    } catch (e) {
      debugPrint('Supabase Sync Warning (DeleteSkill): $e');
    }
  }

  /// Upserts a single player-skill assignment (proficiency + live click count).
  Future<void> upsertAssignedSkill({
    required String playerId,
    required PlayerSkillEntry entry,
  }) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client.from('player_assigned_skills').upsert(
        {
          'user_id': uid,
          'player_id': playerId,
          'skill_id': entry.skillId,
          'proficiency': entry.rating,
          'click_count': entry.count,
          'notes': entry.notes,
          'updated_at': DateTime.now().toIso8601String(),
        },
        onConflict: 'user_id,player_id,skill_id',
      );
    } catch (e) {
      debugPrint('Supabase Sync Warning (AssignedSkill): $e');
    }
  }

  /// Removes a skill assignment from a player in Supabase.
  Future<void> deleteAssignedSkill({
    required String playerId,
    required String skillId,
  }) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client
          .from('player_assigned_skills')
          .delete()
          .match({'user_id': uid, 'player_id': playerId, 'skill_id': skillId});
    } catch (e) {
      debugPrint('Supabase Sync Warning (DeleteAssignedSkill): $e');
    }
  }

  /// Upserts a team match result.
  Future<void> upsertMatchResult(MatchResultEntry match) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client.from('team_match_results').upsert(
        {
          'user_id': uid,
          'match_id': match.id,
          'opponent': match.opponent,
          'is_home': match.isHome,
          'goals_for': match.goalsFor,
          'goals_against': match.goalsAgainst,
          'competition': match.competition,
          'notes': match.notes,
          'match_date': match.date.toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        onConflict: 'user_id,match_id',
      );
    } catch (e) {
      debugPrint('Supabase Sync Warning (MatchResult): $e');
    }
  }

  /// Deletes a team match result from Supabase.
  Future<void> deleteMatchResult(String matchId) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client
          .from('team_match_results')
          .delete()
          .match({'user_id': uid, 'match_id': matchId});
    } catch (e) {
      debugPrint('Supabase Sync Warning (DeleteMatch): $e');
    }
  }

  /// Logs a completed weekly export to `weekly_export_logs` in Supabase.
  Future<void> logWeeklyExport({
    required String isoWeek,
    required String format,
    required double homeOverall,
    required double awayOverall,
    required int totalClicks,
  }) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      await client.from('weekly_export_logs').insert({
        'user_id': uid,
        'iso_week': isoWeek,
        'export_format': format,
        'home_overall': double.parse(homeOverall.toStringAsFixed(1)),
        'away_overall': double.parse(awayOverall.toStringAsFixed(1)),
        'total_clicks': totalClicks,
        'exported_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('Supabase Sync Warning (WeeklyExportLog): $e');
    }
  }

  /// Resets all weekly skill click counts in Supabase when starting a new week.
  Future<void> resetWeeklyClicksInCloud() async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return;

    try {
      final now = DateTime.now().toIso8601String();
      await client
          .from('player_manual_stats')
          .update({
            'skill_clicks': <String, int>{},
            'updated_at': now,
          })
          .eq('user_id', uid);

      await client
          .from('player_assigned_skills')
          .update({
            'click_count': 0,
            'updated_at': now,
          })
          .eq('user_id', uid);
    } catch (e) {
      debugPrint('Supabase Sync Warning (ResetWeeklyClicks): $e');
    }
  }

  /// Pushes the entire local state to Supabase (manual "Sync Now").
  Future<bool> pushFullSnapshot({
    required List<PlayerManualStats> players,
    required List<SkillDefinition> skillsBoard,
    required List<MatchResultEntry> matches,
  }) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return false;

    try {
      await upsertAllPlayers(players);

      final now = DateTime.now().toIso8601String();
      if (skillsBoard.isNotEmpty) {
        await client.from('player_skills_catalog').upsert(
              skillsBoard
                  .map(
                    (s) => {
                      'user_id': uid,
                      'skill_id': s.id,
                      'name': s.name,
                      'category': s.category.name,
                      'description': s.description,
                      'is_custom': s.category == SkillCategory.custom,
                      'updated_at': now,
                    },
                  )
                  .toList(),
              onConflict: 'user_id,skill_id',
            );
      }

      final assignedRows = <Map<String, dynamic>>[];
      for (final p in players) {
        for (final entry in p.skills) {
          assignedRows.add({
            'user_id': uid,
            'player_id': p.id,
            'skill_id': entry.skillId,
            'proficiency': entry.rating,
            'click_count': entry.count,
            'notes': entry.notes,
            'updated_at': now,
          });
        }
      }
      if (assignedRows.isNotEmpty) {
        await client
            .from('player_assigned_skills')
            .upsert(assignedRows, onConflict: 'user_id,player_id,skill_id');
      }

      if (matches.isNotEmpty) {
        await client.from('team_match_results').upsert(
              matches
                  .map(
                    (m) => {
                      'user_id': uid,
                      'match_id': m.id,
                      'opponent': m.opponent,
                      'is_home': m.isHome,
                      'goals_for': m.goalsFor,
                      'goals_against': m.goalsAgainst,
                      'competition': m.competition,
                      'notes': m.notes,
                      'match_date': m.date.toIso8601String(),
                      'updated_at': now,
                    },
                  )
                  .toList(),
              onConflict: 'user_id,match_id',
            );
      }
      return true;
    } catch (e) {
      debugPrint('Supabase Sync Warning (PushFullSnapshot): $e');
      return false;
    }
  }

  /// Pulls all player stats, skills catalog, assigned skills, match results,
  /// and weekly export logs from Supabase.
  Future<CloudPlayerStatsPayload?> pullAllFromCloud() async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return null;

    try {
      final statsRows = await client
          .from('player_manual_stats')
          .select()
          .eq('user_id', uid);
      final skillRows = await client
          .from('player_skills_catalog')
          .select()
          .eq('user_id', uid);
      final assignedRows = await client
          .from('player_assigned_skills')
          .select()
          .eq('user_id', uid);
      final matchRows = await client
          .from('team_match_results')
          .select()
          .eq('user_id', uid);
      final exportRows = await client
          .from('weekly_export_logs')
          .select()
          .eq('user_id', uid)
          .order('exported_at', ascending: false)
          .limit(52);

      final skillsByPlayer = <String, List<PlayerSkillEntry>>{};
      for (final raw in assignedRows) {
        final pid = raw['player_id'] as String? ?? '';
        final sid = raw['skill_id'] as String? ?? '';
        if (pid.isEmpty || sid.isEmpty) continue;
        skillsByPlayer.putIfAbsent(pid, () => []).add(
              PlayerSkillEntry(
                skillId: sid,
                rating: ((raw['proficiency'] as num?)?.toInt() ?? 75)
                    .clamp(1, 100),
                count: ((raw['click_count'] as num?)?.toInt() ?? 0)
                    .clamp(0, 9999),
                notes: raw['notes'] as String? ?? '',
              ),
            );
      }

      final players = <PlayerManualStats>[];
      for (final raw in statsRows) {
        final pid = raw['player_id']?.toString() ?? '';
        if (pid.isEmpty) continue;
        players.add(
          PlayerManualStats.fromCloudMap(
            raw,
            assignedSkills: skillsByPlayer[pid] ?? const [],
          ),
        );
      }

      final skillsBoard = <SkillDefinition>[];
      for (final raw in skillRows) {
        final sid = raw['skill_id'] as String? ?? '';
        if (sid.isEmpty) continue;
        skillsBoard.add(
          SkillDefinition(
            id: sid,
            name: raw['name'] as String? ?? '',
            category: SkillCategory.fromName(raw['category'] as String?),
            description: raw['description'] as String? ?? '',
          ),
        );
      }

      final matches = <MatchResultEntry>[];
      for (final raw in matchRows) {
        final mid = raw['match_id'] as String? ?? '';
        if (mid.isEmpty) continue;
        matches.add(
          MatchResultEntry(
            id: mid,
            opponent: raw['opponent'] as String? ?? 'Opponent',
            isHome: raw['is_home'] as bool? ?? true,
            goalsFor: (raw['goals_for'] as num?)?.toInt() ?? 0,
            goalsAgainst: (raw['goals_against'] as num?)?.toInt() ?? 0,
            competition: raw['competition'] as String? ?? 'League',
            notes: raw['notes'] as String? ?? '',
            date: DateTime.tryParse(raw['match_date'] as String? ?? '') ??
                DateTime.now(),
          ),
        );
      }
      matches.sort((a, b) => b.date.compareTo(a.date));

      final weeklyExports = <WeeklyExportRecord>[];
      for (final raw in exportRows) {
        weeklyExports.add(
          WeeklyExportRecord(
            id: raw['id']?.toString() ?? '',
            weekLabel: raw['iso_week']?.toString() ?? '',
            exportedAt: DateTime.tryParse(raw['exported_at'] as String? ?? '') ??
                DateTime.now(),
            format: (raw['export_format']?.toString() ?? 'PDF').toUpperCase(),
            filePath: '',
            totalPlayers: players.length,
            totalSkillClicks: (raw['total_clicks'] as num?)?.toInt() ?? 0,
          ),
        );
      }

      return CloudPlayerStatsPayload(
        players: players,
        skillsBoard: skillsBoard,
        matches: matches,
        weeklyExports: weeklyExports,
      );
    } catch (e) {
      debugPrint('Supabase Pull Error: $e');
      return null;
    }
  }
}
