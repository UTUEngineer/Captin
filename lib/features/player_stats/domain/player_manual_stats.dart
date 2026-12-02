import 'package:captain/features/player_stats/domain/player_skill.dart';
import 'package:flutter/foundation.dart';

/// Manual match/season statistics + assigned skills/features for one player.
@immutable
class PlayerManualStats {
  const PlayerManualStats({
    required this.id,
    required this.name,
    required this.jerseyNumber,
    required this.position,
    this.isHomeTeam = true,
    this.matchesPlayed = 0,
    this.minutesPlayed = 0,
    this.goals = 0,
    this.assists = 0,
    this.shots = 0,
    this.shotsOnTarget = 0,
    this.passesCompleted = 0,
    this.keyPasses = 0,
    this.tackles = 0,
    this.interceptions = 0,
    this.saves = 0,
    this.yellowCards = 0,
    this.redCards = 0,
    this.manualRating = 7.0,
    this.skills = const [],
    this.notes = '',
    this.pitchX,
    this.pitchY,
  });

  final String id;
  final String name;
  final int jerseyNumber;
  final String position;
  final bool isHomeTeam;

  // Manual statistics
  final int matchesPlayed;
  final int minutesPlayed;
  final int goals;
  final int assists;
  final int shots;
  final int shotsOnTarget;
  final int passesCompleted;
  final int keyPasses;
  final int tackles;
  final int interceptions;
  final int saves;
  final int yellowCards;
  final int redCards;
  final double manualRating;

  // Assigned features/skills from the Skills Board
  final List<PlayerSkillEntry> skills;
  final String notes;

  // Normalized pitch coordinates (0..1) on the team's playground
  final double? pitchX;
  final double? pitchY;

  /// Total number of distinct features/skills assigned to this player.
  int get featureCount => skills.length;

  /// Total skill clicks recorded across all skills for this player.
  int get totalSkillClicks =>
      skills.fold<int>(0, (acc, entry) => acc + entry.count);

  /// Average proficiency rating (0..100) across all assigned skills.
  double get averageSkillRating {
    if (skills.isEmpty) return 0;
    final sum = skills.fold<int>(0, (acc, s) => acc + s.rating);
    return sum / skills.length;
  }

  /// Live player overall score (0..100) combining manual match rating,
  /// assigned skill proficiency, and live skill clicks.
  double get computedOverall {
    final baseFromRating = (manualRating / 10.0) * 55.0; // up to 55 pts
    final skillPower = skills.isEmpty
        ? 0.0
        : (averageSkillRating / 100.0) * 25.0; // up to 25 pts
    // Each click boosts overall with smooth diminishing saturation up to 20 pts
    final clickBonus = (totalSkillClicks * 2.5).clamp(0.0, 20.0);
    return (baseFromRating + skillPower + clickBonus).clamp(0.0, 100.0);
  }

  /// Normalized pitch X coordinate (falls back to position default).
  double get effectivePitchX => pitchX ?? defaultPitchPositionFor(position).dx;

  /// Normalized pitch Y coordinate (falls back to position default).
  double get effectivePitchY => pitchY ?? defaultPitchPositionFor(position).dy;

  /// Cloud team side representation (`'home'` or `'away'`).
  String get teamSide => isHomeTeam ? 'home' : 'away';

  /// JSONB-compatible map of `{skillId: clickCount}` for cloud sync.
  Map<String, int> get skillClicksMap => {
        for (final s in skills)
          if (s.count > 0) s.skillId: s.count,
      };

  /// Click count for a specific skill ID.
  int countForSkill(String skillId) {
    for (final s in skills) {
      if (s.skillId == skillId) return s.count;
    }
    return 0;
  }

  /// Total goal contributions (goals + assists).
  int get goalContributions => goals + assists;

  /// Shot accuracy percentage (0..100).
  double get shotAccuracy {
    if (shots <= 0) return 0;
    return (shotsOnTarget / shots * 100).clamp(0, 100);
  }

  /// Counts how many features this player has in each [SkillCategory].
  Map<SkillCategory, int> featureCountByCategory(
    Map<String, SkillDefinition> skillCatalog,
  ) {
    final counts = <SkillCategory, int>{
      for (final c in SkillCategory.values) c: 0,
    };
    for (final entry in skills) {
      final def = skillCatalog[entry.skillId];
      if (def != null) {
        counts[def.category] = (counts[def.category] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// Sums skill clicks by [SkillCategory].
  Map<SkillCategory, int> skillClicksByCategory(
    Map<String, SkillDefinition> skillCatalog,
  ) {
    final counts = <SkillCategory, int>{
      for (final c in SkillCategory.values) c: 0,
    };
    for (final entry in skills) {
      final def = skillCatalog[entry.skillId];
      if (def != null) {
        counts[def.category] = (counts[def.category] ?? 0) + entry.count;
      }
    }
    return counts;
  }

  static ({double dx, double dy}) defaultPitchPositionFor(String pos) {
    return switch (pos.toUpperCase()) {
      'GK' => (dx: 0.50, dy: 0.88),
      'LB' || 'LWB' => (dx: 0.16, dy: 0.70),
      'CB' => (dx: 0.50, dy: 0.73),
      'RB' || 'RWB' => (dx: 0.84, dy: 0.70),
      'CDM' || 'DM' => (dx: 0.50, dy: 0.58),
      'LM' => (dx: 0.18, dy: 0.48),
      'CM' => (dx: 0.36, dy: 0.48),
      'RM' => (dx: 0.82, dy: 0.48),
      'CAM' || 'AM' => (dx: 0.50, dy: 0.36),
      'LW' => (dx: 0.20, dy: 0.22),
      'RW' => (dx: 0.80, dy: 0.22),
      'ST' || 'CF' => (dx: 0.50, dy: 0.16),
      _ => (dx: 0.50, dy: 0.50),
    };
  }

  bool hasSkill(String skillId) => skills.any((s) => s.skillId == skillId);

  PlayerSkillEntry? skillEntry(String skillId) {
    for (final s in skills) {
      if (s.skillId == skillId) return s;
    }
    return null;
  }

  PlayerManualStats copyWith({
    String? id,
    String? name,
    int? jerseyNumber,
    String? position,
    bool? isHomeTeam,
    int? matchesPlayed,
    int? minutesPlayed,
    int? goals,
    int? assists,
    int? shots,
    int? shotsOnTarget,
    int? passesCompleted,
    int? keyPasses,
    int? tackles,
    int? interceptions,
    int? saves,
    int? yellowCards,
    int? redCards,
    double? manualRating,
    List<PlayerSkillEntry>? skills,
    String? notes,
    double? pitchX,
    double? pitchY,
  }) {
    final nextShots = (shots ?? this.shots).clamp(0, 9999);
    final nextShotsOnTarget =
        (shotsOnTarget ?? this.shotsOnTarget).clamp(0, nextShots);

    return PlayerManualStats(
      id: id ?? this.id,
      name: name ?? this.name,
      jerseyNumber: jerseyNumber ?? this.jerseyNumber,
      position: position ?? this.position,
      isHomeTeam: isHomeTeam ?? this.isHomeTeam,
      matchesPlayed: (matchesPlayed ?? this.matchesPlayed).clamp(0, 999),
      minutesPlayed: (minutesPlayed ?? this.minutesPlayed).clamp(0, 99999),
      goals: (goals ?? this.goals).clamp(0, 999),
      assists: (assists ?? this.assists).clamp(0, 999),
      shots: nextShots,
      shotsOnTarget: nextShotsOnTarget,
      passesCompleted: (passesCompleted ?? this.passesCompleted).clamp(0, 99999),
      keyPasses: (keyPasses ?? this.keyPasses).clamp(0, 9999),
      tackles: (tackles ?? this.tackles).clamp(0, 9999),
      interceptions: (interceptions ?? this.interceptions).clamp(0, 9999),
      saves: (saves ?? this.saves).clamp(0, 9999),
      yellowCards: (yellowCards ?? this.yellowCards).clamp(0, 99),
      redCards: (redCards ?? this.redCards).clamp(0, 99),
      manualRating: (manualRating ?? this.manualRating).clamp(0.0, 10.0),
      skills: skills ?? this.skills,
      notes: notes ?? this.notes,
      pitchX: pitchX ?? this.pitchX,
      pitchY: pitchY ?? this.pitchY,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'jerseyNumber': jerseyNumber,
        'position': position,
        'isHomeTeam': isHomeTeam,
        'matchesPlayed': matchesPlayed,
        'minutesPlayed': minutesPlayed,
        'goals': goals,
        'assists': assists,
        'shots': shots,
        'shotsOnTarget': shotsOnTarget,
        'passesCompleted': passesCompleted,
        'keyPasses': keyPasses,
        'tackles': tackles,
        'interceptions': interceptions,
        'saves': saves,
        'yellowCards': yellowCards,
        'redCards': redCards,
        'manualRating': manualRating,
        'skills': skills.map((s) => s.toJson()).toList(),
        'notes': notes,
        if (pitchX != null) 'pitchX': pitchX,
        if (pitchY != null) 'pitchY': pitchY,
      };

  factory PlayerManualStats.fromJson(Map<String, dynamic> json) {
    final rawSkills = (json['skills'] as List<dynamic>?) ?? const [];
    return PlayerManualStats(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Player',
      jerseyNumber: (json['jerseyNumber'] as num?)?.toInt() ?? 0,
      position: json['position'] as String? ?? 'CM',
      isHomeTeam: json['isHomeTeam'] as bool? ?? true,
      matchesPlayed: (json['matchesPlayed'] as num?)?.toInt() ?? 0,
      minutesPlayed: (json['minutesPlayed'] as num?)?.toInt() ?? 0,
      goals: (json['goals'] as num?)?.toInt() ?? 0,
      assists: (json['assists'] as num?)?.toInt() ?? 0,
      shots: (json['shots'] as num?)?.toInt() ?? 0,
      shotsOnTarget: (json['shotsOnTarget'] as num?)?.toInt() ?? 0,
      passesCompleted: (json['passesCompleted'] as num?)?.toInt() ?? 0,
      keyPasses: (json['keyPasses'] as num?)?.toInt() ?? 0,
      tackles: (json['tackles'] as num?)?.toInt() ?? 0,
      interceptions: (json['interceptions'] as num?)?.toInt() ?? 0,
      saves: (json['saves'] as num?)?.toInt() ?? 0,
      yellowCards: (json['yellowCards'] as num?)?.toInt() ?? 0,
      redCards: (json['redCards'] as num?)?.toInt() ?? 0,
      manualRating: (json['manualRating'] as num?)?.toDouble() ?? 7.0,
      skills: rawSkills
          .whereType<Map<String, dynamic>>()
          .map(PlayerSkillEntry.fromJson)
          .toList(),
      notes: json['notes'] as String? ?? '',
      pitchX: (json['pitchX'] as num?)?.toDouble(),
      pitchY: (json['pitchY'] as num?)?.toDouble(),
    );
  }

  /// Hydrates a [PlayerManualStats] from a Supabase `player_manual_stats` row
  /// (including `team_side` and `skill_clicks` JSONB) merged with any
  /// `player_assigned_skills` rows.
  factory PlayerManualStats.fromCloudMap(
    Map<String, dynamic> map, {
    List<PlayerSkillEntry> assignedSkills = const [],
  }) {
    final rawClicks = map['skill_clicks'];
    final parsedClicks = <String, int>{};
    if (rawClicks is Map) {
      rawClicks.forEach((key, value) {
        if (value is num) {
          parsedClicks[key.toString()] = value.toInt().clamp(0, 9999);
        }
      });
    }

    // Merge assigned skill proficiencies with JSONB skill_clicks counts.
    final mergedById = <String, PlayerSkillEntry>{
      for (final entry in assignedSkills) entry.skillId: entry,
    };
    parsedClicks.forEach((skillId, clicks) {
      final existing = mergedById[skillId];
      if (existing != null) {
        if (clicks > existing.count) {
          mergedById[skillId] = existing.copyWith(count: clicks);
        }
      } else if (clicks > 0) {
        mergedById[skillId] = PlayerSkillEntry(
          skillId: skillId,
          rating: 75,
          count: clicks,
        );
      }
    });

    final side = map['team_side']?.toString().toLowerCase();
    final isHome = side != null
        ? side != 'away'
        : (map['is_home_team'] as bool? ?? true);

    return PlayerManualStats(
      id: map['player_id']?.toString() ?? '',
      name: map['player_name']?.toString() ?? 'Unknown Player',
      jerseyNumber: (map['jersey_number'] as num?)?.toInt() ?? 0,
      position: map['position']?.toString() ?? 'CM',
      isHomeTeam: isHome,
      pitchX: (map['pitch_x'] as num?)?.toDouble(),
      pitchY: (map['pitch_y'] as num?)?.toDouble(),
      matchesPlayed: (map['matches'] as num?)?.toInt() ?? 0,
      minutesPlayed: (map['minutes'] as num?)?.toInt() ?? 0,
      goals: (map['goals'] as num?)?.toInt() ?? 0,
      assists: (map['assists'] as num?)?.toInt() ?? 0,
      shots: (map['shots'] as num?)?.toInt() ?? 0,
      shotsOnTarget: (map['shots_on_target'] as num?)?.toInt() ?? 0,
      passesCompleted: (map['passes'] as num?)?.toInt() ?? 0,
      keyPasses: (map['key_passes'] as num?)?.toInt() ?? 0,
      tackles: (map['tackles'] as num?)?.toInt() ?? 0,
      interceptions: (map['interceptions'] as num?)?.toInt() ?? 0,
      saves: (map['saves'] as num?)?.toInt() ?? 0,
      yellowCards: (map['yellow_cards'] as num?)?.toInt() ?? 0,
      redCards: (map['red_cards'] as num?)?.toInt() ?? 0,
      manualRating: (map['manual_rating'] as num?)?.toDouble() ?? 7.0,
      skills: mergedById.values.toList(),
      notes: map['coach_notes']?.toString() ?? '',
    );
  }
}

enum MatchOutcome { win, draw, loss }

/// A manually recorded team match result for the Overall Results dashboard.
@immutable
class MatchResultEntry {
  const MatchResultEntry({
    required this.id,
    required this.opponent,
    required this.goalsFor,
    required this.goalsAgainst,
    required this.date,
    this.isHome = true,
    this.competition = 'League',
    this.notes = '',
  });

  final String id;
  final String opponent;
  final int goalsFor;
  final int goalsAgainst;
  final DateTime date;
  final bool isHome;
  final String competition;
  final String notes;

  MatchOutcome get outcome {
    if (goalsFor > goalsAgainst) return MatchOutcome.win;
    if (goalsFor < goalsAgainst) return MatchOutcome.loss;
    return MatchOutcome.draw;
  }

  String get outcomeCode => switch (outcome) {
        MatchOutcome.win => 'W',
        MatchOutcome.draw => 'D',
        MatchOutcome.loss => 'L',
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'opponent': opponent,
        'goalsFor': goalsFor,
        'goalsAgainst': goalsAgainst,
        'date': date.toIso8601String(),
        'isHome': isHome,
        'competition': competition,
        'notes': notes,
      };

  factory MatchResultEntry.fromJson(Map<String, dynamic> json) {
    return MatchResultEntry(
      id: json['id'] as String? ?? '',
      opponent: json['opponent'] as String? ?? 'Opponent',
      goalsFor: (json['goalsFor'] as num?)?.toInt() ?? 0,
      goalsAgainst: (json['goalsAgainst'] as num?)?.toInt() ?? 0,
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      isHome: json['isHome'] as bool? ?? true,
      competition: json['competition'] as String? ?? 'League',
      notes: json['notes'] as String? ?? '',
    );
  }
}

/// Aggregated overall results across all players and recorded matches.
@immutable
class SquadOverallSummary {
  const SquadOverallSummary({
    required this.totalPlayers,
    required this.totalGoals,
    required this.totalAssists,
    required this.totalShots,
    required this.totalShotsOnTarget,
    required this.totalPasses,
    required this.totalKeyPasses,
    required this.totalTackles,
    required this.totalInterceptions,
    required this.totalSaves,
    required this.totalYellowCards,
    required this.totalRedCards,
    required this.averageRating,
    required this.totalAssignedFeatures,
    required this.matchesPlayed,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.teamGoalsFor,
    required this.teamGoalsAgainst,
    this.topScorer,
    this.topAssister,
    this.topRated,
    this.mostSkilled,
  });

  final int totalPlayers;
  final int totalGoals;
  final int totalAssists;
  final int totalShots;
  final int totalShotsOnTarget;
  final int totalPasses;
  final int totalKeyPasses;
  final int totalTackles;
  final int totalInterceptions;
  final int totalSaves;
  final int totalYellowCards;
  final int totalRedCards;
  final double averageRating;
  final int totalAssignedFeatures;

  // Match record
  final int matchesPlayed;
  final int wins;
  final int draws;
  final int losses;
  final int teamGoalsFor;
  final int teamGoalsAgainst;

  // Standouts
  final PlayerManualStats? topScorer;
  final PlayerManualStats? topAssister;
  final PlayerManualStats? topRated;
  final PlayerManualStats? mostSkilled;

  int get goalDifference => teamGoalsFor - teamGoalsAgainst;

  int get points => wins * 3 + draws;

  double get winRatePercent {
    if (matchesPlayed <= 0) return 0;
    return (wins / matchesPlayed) * 100;
  }

  double get averageFeaturesPerPlayer {
    if (totalPlayers <= 0) return 0;
    return totalAssignedFeatures / totalPlayers;
  }

  factory SquadOverallSummary.compute({
    required List<PlayerManualStats> players,
    required List<MatchResultEntry> matches,
  }) {
    var totalGoals = 0;
    var totalAssists = 0;
    var totalShots = 0;
    var totalShotsOnTarget = 0;
    var totalPasses = 0;
    var totalKeyPasses = 0;
    var totalTackles = 0;
    var totalInterceptions = 0;
    var totalSaves = 0;
    var totalYellowCards = 0;
    var totalRedCards = 0;
    var ratingSum = 0.0;
    var totalAssignedFeatures = 0;

    PlayerManualStats? topScorer;
    PlayerManualStats? topAssister;
    PlayerManualStats? topRated;
    PlayerManualStats? mostSkilled;

    for (final p in players) {
      totalGoals += p.goals;
      totalAssists += p.assists;
      totalShots += p.shots;
      totalShotsOnTarget += p.shotsOnTarget;
      totalPasses += p.passesCompleted;
      totalKeyPasses += p.keyPasses;
      totalTackles += p.tackles;
      totalInterceptions += p.interceptions;
      totalSaves += p.saves;
      totalYellowCards += p.yellowCards;
      totalRedCards += p.redCards;
      ratingSum += p.manualRating;
      totalAssignedFeatures += p.featureCount;

      if (topScorer == null ||
          p.goals > topScorer.goals ||
          (p.goals == topScorer.goals && p.assists > topScorer.assists)) {
        topScorer = p;
      }
      if (topAssister == null ||
          p.assists > topAssister.assists ||
          (p.assists == topAssister.assists && p.goals > topAssister.goals)) {
        topAssister = p;
      }
      if (topRated == null || p.manualRating > topRated.manualRating) {
        topRated = p;
      }
      if (mostSkilled == null ||
          p.featureCount > mostSkilled.featureCount ||
          (p.featureCount == mostSkilled.featureCount &&
              p.averageSkillRating > mostSkilled.averageSkillRating)) {
        mostSkilled = p;
      }
    }

    var wins = 0;
    var draws = 0;
    var losses = 0;
    var teamGoalsFor = 0;
    var teamGoalsAgainst = 0;

    for (final m in matches) {
      teamGoalsFor += m.goalsFor;
      teamGoalsAgainst += m.goalsAgainst;
      switch (m.outcome) {
        case MatchOutcome.win:
          wins++;
        case MatchOutcome.draw:
          draws++;
        case MatchOutcome.loss:
          losses++;
      }
    }

    return SquadOverallSummary(
      totalPlayers: players.length,
      totalGoals: totalGoals,
      totalAssists: totalAssists,
      totalShots: totalShots,
      totalShotsOnTarget: totalShotsOnTarget,
      totalPasses: totalPasses,
      totalKeyPasses: totalKeyPasses,
      totalTackles: totalTackles,
      totalInterceptions: totalInterceptions,
      totalSaves: totalSaves,
      totalYellowCards: totalYellowCards,
      totalRedCards: totalRedCards,
      averageRating: players.isEmpty ? 0 : ratingSum / players.length,
      totalAssignedFeatures: totalAssignedFeatures,
      matchesPlayed: matches.length,
      wins: wins,
      draws: draws,
      losses: losses,
      teamGoalsFor: teamGoalsFor,
      teamGoalsAgainst: teamGoalsAgainst,
      topScorer: topScorer,
      topAssister: topAssister,
      topRated: topRated,
      mostSkilled: mostSkilled,
    );
  }
}

/// Team-level overall summary (computed separately for Home Team and Away Team).
@immutable
class TeamOverallSummary {
  const TeamOverallSummary({
    required this.isHomeTeam,
    required this.teamName,
    required this.playerCount,
    required this.totalSkillClicks,
    required this.totalAssignedFeatures,
    required this.averagePlayerOverall,
    required this.totalGoals,
    required this.totalAssists,
    required this.clicksBySkillId,
    required this.clicksByCategory,
    this.mvpPlayer,
    this.topSkillId,
  });

  final bool isHomeTeam;
  final String teamName;
  final int playerCount;
  final int totalSkillClicks;
  final int totalAssignedFeatures;
  final double averagePlayerOverall;
  final int totalGoals;
  final int totalAssists;
  final Map<String, int> clicksBySkillId;
  final Map<SkillCategory, int> clicksByCategory;
  final PlayerManualStats? mvpPlayer;
  final String? topSkillId;

  factory TeamOverallSummary.compute({
    required bool isHomeTeam,
    required String teamName,
    required List<PlayerManualStats> allPlayers,
    required Map<String, SkillDefinition> skillCatalog,
  }) {
    final teamPlayers =
        allPlayers.where((p) => p.isHomeTeam == isHomeTeam).toList();

    var totalClicks = 0;
    var totalFeatures = 0;
    var overallSum = 0.0;
    var goals = 0;
    var assists = 0;
    final clicksBySkill = <String, int>{};
    final clicksByCat = <SkillCategory, int>{
      for (final c in SkillCategory.values) c: 0,
    };
    PlayerManualStats? mvp;

    for (final p in teamPlayers) {
      totalClicks += p.totalSkillClicks;
      totalFeatures += p.featureCount;
      overallSum += p.computedOverall;
      goals += p.goals;
      assists += p.assists;

      for (final entry in p.skills) {
        if (entry.count > 0) {
          clicksBySkill[entry.skillId] =
              (clicksBySkill[entry.skillId] ?? 0) + entry.count;
          final def = skillCatalog[entry.skillId];
          if (def != null) {
            clicksByCat[def.category] =
                (clicksByCat[def.category] ?? 0) + entry.count;
          }
        }
      }

      if (mvp == null ||
          p.computedOverall > mvp.computedOverall ||
          (p.computedOverall == mvp.computedOverall &&
              p.totalSkillClicks > mvp.totalSkillClicks)) {
        mvp = p;
      }
    }

    String? topSkill;
    var topSkillCount = 0;
    clicksBySkill.forEach((skillId, count) {
      if (count > topSkillCount) {
        topSkillCount = count;
        topSkill = skillId;
      }
    });

    return TeamOverallSummary(
      isHomeTeam: isHomeTeam,
      teamName: teamName,
      playerCount: teamPlayers.length,
      totalSkillClicks: totalClicks,
      totalAssignedFeatures: totalFeatures,
      averagePlayerOverall:
          teamPlayers.isEmpty ? 0.0 : overallSum / teamPlayers.length,
      totalGoals: goals,
      totalAssists: assists,
      clicksBySkillId: clicksBySkill,
      clicksByCategory: clicksByCat,
      mvpPlayer: mvp,
      topSkillId: topSkill,
    );
  }
}

/// Record of a completed weekly data export for tracking weekly cadence.
@immutable
class WeeklyExportRecord {
  const WeeklyExportRecord({
    required this.id,
    required this.weekLabel,
    required this.exportedAt,
    required this.format,
    required this.filePath,
    required this.totalPlayers,
    required this.totalSkillClicks,
  });

  final String id;
  final String weekLabel;
  final DateTime exportedAt;
  final String format; // 'PDF', 'CSV', 'JSON'
  final String filePath;
  final int totalPlayers;
  final int totalSkillClicks;

  Map<String, dynamic> toJson() => {
        'id': id,
        'weekLabel': weekLabel,
        'exportedAt': exportedAt.toIso8601String(),
        'format': format,
        'filePath': filePath,
        'totalPlayers': totalPlayers,
        'totalSkillClicks': totalSkillClicks,
      };

  factory WeeklyExportRecord.fromJson(Map<String, dynamic> json) {
    return WeeklyExportRecord(
      id: json['id'] as String? ?? '',
      weekLabel: json['weekLabel'] as String? ?? '',
      exportedAt: DateTime.tryParse(json['exportedAt'] as String? ?? '') ??
          DateTime.now(),
      format: json['format'] as String? ?? 'PDF',
      filePath: json['filePath'] as String? ?? '',
      totalPlayers: (json['totalPlayers'] as num?)?.toInt() ?? 0,
      totalSkillClicks: (json['totalSkillClicks'] as num?)?.toInt() ?? 0,
    );
  }
}
