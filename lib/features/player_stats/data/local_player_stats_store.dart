import 'dart:convert';

import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/player_stats/domain/player_skill.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlayerStatsSnapshot {
  const PlayerStatsSnapshot({
    required this.players,
    required this.skillsBoard,
    required this.matches,
    this.weeklyExports = const [],
  });

  final List<PlayerManualStats> players;
  final List<SkillDefinition> skillsBoard;
  final List<MatchResultEntry> matches;
  final List<WeeklyExportRecord> weeklyExports;
}

class LocalPlayerStatsStore {
  LocalPlayerStatsStore([this._prefs]);

  static const _storageKey = 'captain_player_stats_and_skills_v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<PlayerStatsSnapshot?> load() async {
    try {
      final prefs = await _ensurePrefs();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final playersRaw = (decoded['players'] as List<dynamic>?) ?? const [];
      final skillsRaw = (decoded['skillsBoard'] as List<dynamic>?) ?? const [];
      final matchesRaw = (decoded['matches'] as List<dynamic>?) ?? const [];
      final exportsRaw =
          (decoded['weeklyExports'] as List<dynamic>?) ?? const [];

      return PlayerStatsSnapshot(
        players: playersRaw
            .whereType<Map<String, dynamic>>()
            .map(PlayerManualStats.fromJson)
            .toList(),
        skillsBoard: skillsRaw
            .whereType<Map<String, dynamic>>()
            .map(SkillDefinition.fromJson)
            .toList(),
        matches: matchesRaw
            .whereType<Map<String, dynamic>>()
            .map(MatchResultEntry.fromJson)
            .toList(),
        weeklyExports: exportsRaw
            .whereType<Map<String, dynamic>>()
            .map(WeeklyExportRecord.fromJson)
            .toList(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(PlayerStatsSnapshot snapshot) async {
    try {
      final prefs = await _ensurePrefs();
      final payload = {
        'players': snapshot.players.map((p) => p.toJson()).toList(),
        'skillsBoard': snapshot.skillsBoard.map((s) => s.toJson()).toList(),
        'matches': snapshot.matches.map((m) => m.toJson()).toList(),
        'weeklyExports': snapshot.weeklyExports.map((e) => e.toJson()).toList(),
      };
      await prefs.setString(_storageKey, jsonEncode(payload));
    } catch (_) {
      // Non-fatal persistence error; keep in-memory state intact.
    }
  }
}

/// Starter Home (11) + Away (11) squads positioned on 4-3-3 playgrounds
/// so both split playgrounds are immediately ready for live skill clicking.
List<PlayerManualStats> buildStarterSquad() => const [
      // ── HOME TEAM (11) ──────────────────────────────────────────────────
      PlayerManualStats(
        id: 'p_gk_1',
        name: 'Jalal Hassan',
        jerseyNumber: 1,
        position: 'GK',
        isHomeTeam: true,
        pitchX: 0.50,
        pitchY: 0.88,
        matchesPlayed: 1,
        minutesPlayed: 90,
        saves: 4,
        passesCompleted: 26,
        manualRating: 7.4,
        skills: [
          PlayerSkillEntry(skillId: 'skill_leadership', rating: 86, count: 2),
          PlayerSkillEntry(skillId: 'skill_composure', rating: 82, count: 3),
        ],
      ),
      PlayerManualStats(
        id: 'p_rb_2',
        name: 'Mustafa Nadhim',
        jerseyNumber: 2,
        position: 'RB',
        isHomeTeam: true,
        pitchX: 0.84,
        pitchY: 0.70,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 44,
        tackles: 3,
        interceptions: 2,
        manualRating: 7.1,
        skills: [
          PlayerSkillEntry(skillId: 'skill_stamina', rating: 84, count: 2),
          PlayerSkillEntry(skillId: 'skill_pressing', rating: 78, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'p_cb_4',
        name: 'Saad Natiq',
        jerseyNumber: 4,
        position: 'CB',
        isHomeTeam: true,
        pitchX: 0.62,
        pitchY: 0.73,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 58,
        tackles: 4,
        interceptions: 4,
        manualRating: 7.6,
        skills: [
          PlayerSkillEntry(skillId: 'skill_aerial', rating: 88, count: 4),
          PlayerSkillEntry(skillId: 'skill_positioning', rating: 85, count: 3),
          PlayerSkillEntry(skillId: 'skill_leadership', rating: 83, count: 1),
        ],
      ),
      PlayerManualStats(
        id: 'p_cb_5',
        name: 'Rebin Sulaka',
        jerseyNumber: 5,
        position: 'CB',
        isHomeTeam: true,
        pitchX: 0.38,
        pitchY: 0.73,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 52,
        tackles: 3,
        interceptions: 3,
        manualRating: 7.3,
        skills: [
          PlayerSkillEntry(skillId: 'skill_aerial', rating: 84, count: 3),
          PlayerSkillEntry(skillId: 'skill_long_pass', rating: 79, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'p_lb_3',
        name: 'Merchas Doski',
        jerseyNumber: 3,
        position: 'LB',
        isHomeTeam: true,
        pitchX: 0.16,
        pitchY: 0.70,
        matchesPlayed: 1,
        minutesPlayed: 90,
        assists: 1,
        passesCompleted: 47,
        keyPasses: 2,
        tackles: 3,
        manualRating: 7.5,
        skills: [
          PlayerSkillEntry(skillId: 'skill_pace', rating: 85, count: 3),
          PlayerSkillEntry(skillId: 'skill_stamina', rating: 86, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'p_cdm_6',
        name: 'Amir Al-Ammari',
        jerseyNumber: 6,
        position: 'CDM',
        isHomeTeam: true,
        pitchX: 0.50,
        pitchY: 0.56,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 69,
        keyPasses: 2,
        tackles: 5,
        interceptions: 3,
        manualRating: 7.8,
        skills: [
          PlayerSkillEntry(skillId: 'skill_long_pass', rating: 87, count: 5),
          PlayerSkillEntry(skillId: 'skill_vision', rating: 84, count: 3),
          PlayerSkillEntry(skillId: 'skill_composure', rating: 85, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'p_cm_8',
        name: 'Ibrahim Bayesh',
        jerseyNumber: 8,
        position: 'CM',
        isHomeTeam: true,
        pitchX: 0.28,
        pitchY: 0.44,
        matchesPlayed: 1,
        minutesPlayed: 90,
        assists: 1,
        shots: 2,
        shotsOnTarget: 1,
        passesCompleted: 54,
        keyPasses: 3,
        tackles: 2,
        manualRating: 7.7,
        skills: [
          PlayerSkillEntry(skillId: 'skill_stamina', rating: 88, count: 3),
          PlayerSkillEntry(skillId: 'skill_pressing', rating: 85, count: 4),
          PlayerSkillEntry(skillId: 'skill_first_touch', rating: 81, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'p_cam_10',
        name: 'Zidane Iqbal',
        jerseyNumber: 10,
        position: 'CAM',
        isHomeTeam: true,
        pitchX: 0.72,
        pitchY: 0.44,
        matchesPlayed: 1,
        minutesPlayed: 85,
        goals: 1,
        assists: 1,
        shots: 3,
        shotsOnTarget: 2,
        passesCompleted: 61,
        keyPasses: 4,
        manualRating: 8.4,
        skills: [
          PlayerSkillEntry(skillId: 'skill_dribbling', rating: 89, count: 5),
          PlayerSkillEntry(skillId: 'skill_vision', rating: 88, count: 4),
          PlayerSkillEntry(skillId: 'skill_first_touch', rating: 90, count: 3),
          PlayerSkillEntry(skillId: 'skill_composure', rating: 86, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'p_rw_7',
        name: 'Youssef Amyn',
        jerseyNumber: 7,
        position: 'RW',
        isHomeTeam: true,
        pitchX: 0.80,
        pitchY: 0.22,
        matchesPlayed: 1,
        minutesPlayed: 80,
        shots: 3,
        shotsOnTarget: 2,
        passesCompleted: 31,
        keyPasses: 2,
        manualRating: 7.4,
        skills: [
          PlayerSkillEntry(skillId: 'skill_pace', rating: 89, count: 4),
          PlayerSkillEntry(skillId: 'skill_dribbling', rating: 85, count: 3),
        ],
      ),
      PlayerManualStats(
        id: 'p_lw_11',
        name: 'Ali Jasim',
        jerseyNumber: 11,
        position: 'LW',
        isHomeTeam: true,
        pitchX: 0.20,
        pitchY: 0.22,
        matchesPlayed: 1,
        minutesPlayed: 90,
        goals: 1,
        shots: 4,
        shotsOnTarget: 2,
        passesCompleted: 35,
        keyPasses: 3,
        manualRating: 8.1,
        skills: [
          PlayerSkillEntry(skillId: 'skill_dribbling', rating: 88, count: 4),
          PlayerSkillEntry(skillId: 'skill_pace', rating: 87, count: 3),
          PlayerSkillEntry(skillId: 'skill_set_pieces', rating: 83, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'p_st_9',
        name: 'Aymen Hussein',
        jerseyNumber: 9,
        position: 'ST',
        isHomeTeam: true,
        pitchX: 0.50,
        pitchY: 0.15,
        matchesPlayed: 1,
        minutesPlayed: 90,
        goals: 2,
        shots: 5,
        shotsOnTarget: 4,
        passesCompleted: 19,
        manualRating: 8.7,
        skills: [
          PlayerSkillEntry(skillId: 'skill_finishing', rating: 89, count: 4),
          PlayerSkillEntry(skillId: 'skill_aerial', rating: 91, count: 5),
          PlayerSkillEntry(skillId: 'skill_positioning', rating: 86, count: 3),
        ],
      ),

      // ── AWAY TEAM (11) ──────────────────────────────────────────────────
      PlayerManualStats(
        id: 'a_gk_1',
        name: 'Ahmed Basil',
        jerseyNumber: 1,
        position: 'GK',
        isHomeTeam: false,
        pitchX: 0.50,
        pitchY: 0.88,
        matchesPlayed: 1,
        minutesPlayed: 90,
        saves: 5,
        passesCompleted: 22,
        manualRating: 7.2,
        skills: [
          PlayerSkillEntry(skillId: 'skill_composure', rating: 80, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_rb_2',
        name: 'Faisal Jassim',
        jerseyNumber: 2,
        position: 'RB',
        isHomeTeam: false,
        pitchX: 0.84,
        pitchY: 0.70,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 34,
        tackles: 3,
        manualRating: 6.9,
        skills: [
          PlayerSkillEntry(skillId: 'skill_stamina', rating: 80, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_cb_4',
        name: 'Manaf Younis',
        jerseyNumber: 4,
        position: 'CB',
        isHomeTeam: false,
        pitchX: 0.62,
        pitchY: 0.73,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 42,
        tackles: 4,
        interceptions: 3,
        manualRating: 7.1,
        skills: [
          PlayerSkillEntry(skillId: 'skill_aerial', rating: 83, count: 3),
          PlayerSkillEntry(skillId: 'skill_positioning', rating: 81, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_cb_5',
        name: 'Karrar Amer',
        jerseyNumber: 5,
        position: 'CB',
        isHomeTeam: false,
        pitchX: 0.38,
        pitchY: 0.73,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 39,
        tackles: 2,
        interceptions: 2,
        manualRating: 6.8,
        skills: [
          PlayerSkillEntry(skillId: 'skill_aerial', rating: 79, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_lb_3',
        name: 'Ahmed Yahya',
        jerseyNumber: 3,
        position: 'LB',
        isHomeTeam: false,
        pitchX: 0.16,
        pitchY: 0.70,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 36,
        tackles: 2,
        manualRating: 7.0,
        skills: [
          PlayerSkillEntry(skillId: 'skill_pace', rating: 82, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_cdm_6',
        name: 'Abdul-Razzaq Qasim',
        jerseyNumber: 6,
        position: 'CDM',
        isHomeTeam: false,
        pitchX: 0.50,
        pitchY: 0.56,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 51,
        tackles: 4,
        manualRating: 7.2,
        skills: [
          PlayerSkillEntry(skillId: 'skill_pressing', rating: 82, count: 3),
          PlayerSkillEntry(skillId: 'skill_long_pass', rating: 78, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_cm_8',
        name: 'Bassam Shakir',
        jerseyNumber: 8,
        position: 'CM',
        isHomeTeam: false,
        pitchX: 0.28,
        pitchY: 0.44,
        matchesPlayed: 1,
        minutesPlayed: 90,
        passesCompleted: 46,
        keyPasses: 2,
        manualRating: 7.1,
        skills: [
          PlayerSkillEntry(skillId: 'skill_vision', rating: 80, count: 2),
          PlayerSkillEntry(skillId: 'skill_first_touch', rating: 79, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_cam_10',
        name: 'Alaa Al-Mawi',
        jerseyNumber: 10,
        position: 'CAM',
        isHomeTeam: false,
        pitchX: 0.72,
        pitchY: 0.44,
        matchesPlayed: 1,
        minutesPlayed: 90,
        assists: 1,
        passesCompleted: 49,
        keyPasses: 3,
        manualRating: 7.5,
        skills: [
          PlayerSkillEntry(skillId: 'skill_dribbling', rating: 84, count: 3),
          PlayerSkillEntry(skillId: 'skill_vision', rating: 83, count: 3),
        ],
      ),
      PlayerManualStats(
        id: 'a_rw_7',
        name: 'Mahmoud Al-Mawas',
        jerseyNumber: 7,
        position: 'RW',
        isHomeTeam: false,
        pitchX: 0.80,
        pitchY: 0.22,
        matchesPlayed: 1,
        minutesPlayed: 90,
        shots: 3,
        shotsOnTarget: 1,
        manualRating: 7.3,
        skills: [
          PlayerSkillEntry(skillId: 'skill_pace', rating: 85, count: 3),
          PlayerSkillEntry(skillId: 'skill_set_pieces', rating: 82, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_lw_11',
        name: 'Hussein Ali',
        jerseyNumber: 11,
        position: 'LW',
        isHomeTeam: false,
        pitchX: 0.20,
        pitchY: 0.22,
        matchesPlayed: 1,
        minutesPlayed: 82,
        shots: 2,
        shotsOnTarget: 1,
        manualRating: 7.0,
        skills: [
          PlayerSkillEntry(skillId: 'skill_dribbling', rating: 82, count: 2),
        ],
      ),
      PlayerManualStats(
        id: 'a_st_9',
        name: 'Mohanad Ali',
        jerseyNumber: 9,
        position: 'ST',
        isHomeTeam: false,
        pitchX: 0.50,
        pitchY: 0.15,
        matchesPlayed: 1,
        minutesPlayed: 90,
        goals: 1,
        shots: 4,
        shotsOnTarget: 2,
        manualRating: 7.6,
        skills: [
          PlayerSkillEntry(skillId: 'skill_finishing', rating: 84, count: 3),
          PlayerSkillEntry(skillId: 'skill_pace', rating: 86, count: 2),
        ],
      ),
    ];
