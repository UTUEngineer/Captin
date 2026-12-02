import 'dart:async';

import 'package:captain/features/player_stats/data/local_player_stats_store.dart';
import 'package:captain/features/player_stats/data/supabase_player_stats_sync.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:captain/features/player_stats/domain/player_skill.dart';
import 'package:captain/features/tactical_board/domain/player.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

enum PlayerStatField {
  matchesPlayed,
  minutesPlayed,
  goals,
  assists,
  shots,
  shotsOnTarget,
  passesCompleted,
  keyPasses,
  tackles,
  interceptions,
  saves,
  yellowCards,
  redCards,
}

@immutable
class SkillClickEvent {
  const SkillClickEvent({
    required this.playerId,
    required this.skillId,
    required this.delta,
    required this.timestamp,
  });

  final String playerId;
  final String skillId;
  final int delta;
  final DateTime timestamp;
}

@immutable
class PlayerStatsState {
  const PlayerStatsState({
    this.players = const [],
    this.skillsBoard = const [],
    this.matches = const [],
    this.weeklyExports = const [],
    this.selectedPlayerId,
    this.activeSkillId,
    this.clickHistory = const [],
    this.isLoaded = false,
    this.isSyncing = false,
    this.lastSyncedAt,
  });

  final List<PlayerManualStats> players;
  final List<SkillDefinition> skillsBoard;
  final List<MatchResultEntry> matches;
  final List<WeeklyExportRecord> weeklyExports;
  final String? selectedPlayerId;
  final String? activeSkillId;
  final List<SkillClickEvent> clickHistory;
  final bool isLoaded;
  final bool isSyncing;
  final DateTime? lastSyncedAt;

  Map<String, SkillDefinition> get skillCatalog => {
        for (final s in skillsBoard) s.id: s,
      };

  List<PlayerManualStats> get homePlayers =>
      players.where((p) => p.isHomeTeam).toList();

  List<PlayerManualStats> get awayPlayers =>
      players.where((p) => !p.isHomeTeam).toList();

  SquadOverallSummary get overallSummary => SquadOverallSummary.compute(
        players: players,
        matches: matches,
      );

  TeamOverallSummary get homeTeamSummary => TeamOverallSummary.compute(
        isHomeTeam: true,
        teamName: 'Home Team',
        allPlayers: players,
        skillCatalog: skillCatalog,
      );

  TeamOverallSummary get awayTeamSummary => TeamOverallSummary.compute(
        isHomeTeam: false,
        teamName: 'Away Team',
        allPlayers: players,
        skillCatalog: skillCatalog,
      );

  int get totalSkillClicksAllPlayers =>
      players.fold<int>(0, (acc, p) => acc + p.totalSkillClicks);

  PlayerManualStats? get selectedPlayer {
    if (players.isEmpty) return null;
    if (selectedPlayerId != null) {
      for (final p in players) {
        if (p.id == selectedPlayerId) return p;
      }
    }
    return players.first;
  }

  SkillDefinition? get activeSkill {
    if (skillsBoard.isEmpty) return null;
    if (activeSkillId != null) {
      for (final s in skillsBoard) {
        if (s.id == activeSkillId) return s;
      }
    }
    return skillsBoard.first;
  }

  bool get canUndoSkillClick => clickHistory.isNotEmpty;

  WeeklyExportRecord? get lastWeeklyExport =>
      weeklyExports.isEmpty ? null : weeklyExports.first;

  /// True if no weekly export has been made yet or the last export was 7+ days ago.
  bool get isWeeklyExportDue {
    final last = lastWeeklyExport;
    if (last == null) return true;
    return DateTime.now().difference(last.exportedAt).inDays >= 7;
  }

  /// Counts how many players currently possess a given skill on the Skills Board.
  int playersCountForSkill(String skillId) {
    var count = 0;
    for (final p in players) {
      if (p.hasSkill(skillId)) count++;
    }
    return count;
  }

  /// Lists all players that have a given skill assigned.
  List<PlayerManualStats> playersWithSkill(String skillId) {
    return players.where((p) => p.hasSkill(skillId)).toList();
  }

  PlayerStatsState copyWith({
    List<PlayerManualStats>? players,
    List<SkillDefinition>? skillsBoard,
    List<MatchResultEntry>? matches,
    List<WeeklyExportRecord>? weeklyExports,
    String? selectedPlayerId,
    String? activeSkillId,
    List<SkillClickEvent>? clickHistory,
    bool? isLoaded,
    bool? isSyncing,
    DateTime? lastSyncedAt,
  }) {
    return PlayerStatsState(
      players: players ?? this.players,
      skillsBoard: skillsBoard ?? this.skillsBoard,
      matches: matches ?? this.matches,
      weeklyExports: weeklyExports ?? this.weeklyExports,
      selectedPlayerId: selectedPlayerId ?? this.selectedPlayerId,
      activeSkillId: activeSkillId ?? this.activeSkillId,
      clickHistory: clickHistory ?? this.clickHistory,
      isLoaded: isLoaded ?? this.isLoaded,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}

class PlayerStatsNotifier extends StateNotifier<PlayerStatsState> {
  PlayerStatsNotifier(
    this._store, {
    SupabasePlayerStatsSync? cloudSync,
    bool autoLoad = true,
    this.cloudSyncDebounce = const Duration(milliseconds: 1500),
  })  : _cloudSync = cloudSync ?? SupabasePlayerStatsSync(),
        super(_initialState()) {
    if (autoLoad) {
      Future.microtask(load);
    }
  }

  final LocalPlayerStatsStore _store;
  final SupabasePlayerStatsSync _cloudSync;
  final Duration cloudSyncDebounce;
  final Map<String, Timer> _playerSyncDebouncers = {};

  @override
  void dispose() {
    for (final timer in _playerSyncDebouncers.values) {
      timer.cancel();
    }
    _playerSyncDebouncers.clear();
    super.dispose();
  }

  /// Debounces rapid per-player skill clicks / stat edits so 5 quick taps
  /// save locally immediately and send a single cloud upsert after 1.5s.
  void _schedulePlayerCloudSync(String playerId, {String? touchedSkillId}) {
    _playerSyncDebouncers[playerId]?.cancel();
    _playerSyncDebouncers[playerId] = Timer(cloudSyncDebounce, () {
      _playerSyncDebouncers.remove(playerId);
      if (!mounted) return;
      final player = _findPlayer(playerId);
      if (player == null) return;
      unawaited(_cloudSync.upsertPlayerStats(player));
      if (touchedSkillId != null) {
        final entry = player.skillEntry(touchedSkillId);
        if (entry != null) {
          unawaited(
            _cloudSync.upsertAssignedSkill(playerId: playerId, entry: entry),
          );
        }
      }
    });
  }

  static PlayerStatsState _initialState() {
    final starter = buildStarterSquad();
    return PlayerStatsState(
      players: starter,
      skillsBoard: kDefaultSkillsBoard,
      matches: [
        MatchResultEntry(
          id: 'match_seed_1',
          opponent: 'Al-Shorta SC',
          goalsFor: 4,
          goalsAgainst: 1,
          date: DateTime.now().subtract(const Duration(days: 3)),
          isHome: true,
          competition: 'Iraq Stars League',
          notes: 'Dominant second-half pressing and wide overloads.',
        ),
      ],
      selectedPlayerId: starter.first.id,
      activeSkillId: kDefaultSkillsBoard.first.id,
      isLoaded: false,
    );
  }

  /// Offline-First load: restores local cache immediately, then silently pulls
  /// from Supabase in the background if the coach is signed in.
  Future<void> load() async {
    final snapshot = await _store.load();
    if (!mounted) return;
    if (snapshot != null) {
      var nextPlayers =
          snapshot.players.isEmpty ? state.players : snapshot.players;

      // If an older saved roster had only Home players, seed Away players too
      // so both split playgrounds are immediately populated.
      if (nextPlayers.every((p) => p.isHomeTeam)) {
        final starterAway =
            buildStarterSquad().where((p) => !p.isHomeTeam).toList();
        nextPlayers = [...nextPlayers, ...starterAway];
      }

      final nextSkills = snapshot.skillsBoard.isEmpty
          ? kDefaultSkillsBoard
          : snapshot.skillsBoard;
      state = state.copyWith(
        players: nextPlayers,
        skillsBoard: nextSkills,
        matches: snapshot.matches,
        weeklyExports: snapshot.weeklyExports,
        selectedPlayerId: nextPlayers.isNotEmpty ? nextPlayers.first.id : null,
        activeSkillId: nextSkills.isNotEmpty ? nextSkills.first.id : null,
        isLoaded: true,
      );
    } else {
      state = state.copyWith(isLoaded: true);
    }

    // Background cloud pull (non-blocking)
    if (_cloudSync.isAuthenticated) {
      unawaited(syncFromCloud());
    }
  }

  /// Pulls data from Supabase (if signed in) and refreshes local cache.
  /// If cloud is empty, pushes the current local state up to Supabase.
  Future<bool> syncFromCloud() async {
    if (!_cloudSync.isAuthenticated || state.isSyncing) return false;
    state = state.copyWith(isSyncing: true);

    try {
      final cloud = await _cloudSync.pullAllFromCloud();
      if (!mounted) return false;

      if (cloud == null) {
        state = state.copyWith(isSyncing: false);
        return false;
      }

      if (cloud.isEmpty) {
        // First-time cloud sync: seed Supabase with current local squad & skills.
        final pushed = await _cloudSync.pushFullSnapshot(
          players: state.players,
          skillsBoard: state.skillsBoard,
          matches: state.matches,
        );
        if (!mounted) return pushed;
        state = state.copyWith(
          isSyncing: false,
          lastSyncedAt: pushed ? DateTime.now() : state.lastSyncedAt,
        );
        return pushed;
      }

      final nextPlayers =
          cloud.players.isNotEmpty ? cloud.players : state.players;
      final nextSkills =
          cloud.skillsBoard.isNotEmpty ? cloud.skillsBoard : state.skillsBoard;
      final nextMatches =
          cloud.matches.isNotEmpty ? cloud.matches : state.matches;
      final nextExports = cloud.weeklyExports.isNotEmpty
          ? cloud.weeklyExports
          : state.weeklyExports;

      state = state.copyWith(
        players: nextPlayers,
        skillsBoard: nextSkills,
        matches: nextMatches,
        weeklyExports: nextExports,
        selectedPlayerId: nextPlayers.isNotEmpty ? nextPlayers.first.id : null,
        activeSkillId: nextSkills.isNotEmpty ? nextSkills.first.id : null,
        isSyncing: false,
        lastSyncedAt: DateTime.now(),
      );
      _persistLocal();
      return true;
    } catch (_) {
      if (mounted) state = state.copyWith(isSyncing: false);
      return false;
    }
  }

  /// Explicitly pushes all local data to Supabase.
  Future<bool> pushAllToCloud() async {
    if (!_cloudSync.isAuthenticated || state.isSyncing) return false;
    state = state.copyWith(isSyncing: true);
    final ok = await _cloudSync.pushFullSnapshot(
      players: state.players,
      skillsBoard: state.skillsBoard,
      matches: state.matches,
    );
    if (!mounted) return ok;
    state = state.copyWith(
      isSyncing: false,
      lastSyncedAt: ok ? DateTime.now() : state.lastSyncedAt,
    );
    return ok;
  }

  void _persistLocal() {
    unawaited(
      _store.save(
        PlayerStatsSnapshot(
          players: state.players,
          skillsBoard: state.skillsBoard,
          matches: state.matches,
          weeklyExports: state.weeklyExports,
        ),
      ),
    );
  }

  PlayerManualStats? _findPlayer(String playerId) {
    for (final p in state.players) {
      if (p.id == playerId) return p;
    }
    return null;
  }

  void selectPlayer(String playerId) {
    state = state.copyWith(selectedPlayerId: playerId);
  }

  void selectActiveSkill(String skillId) {
    state = state.copyWith(activeSkillId: skillId);
  }

  /// Increments the currently active skill for [playerId] (used by Quick-Tap
  /// skill mode on the 3D Tactical Board).
  void incrementActiveSkillForPlayer(String playerId) {
    final skillId = state.activeSkill?.id;
    if (skillId == null) return;
    recordSkillClick(playerId, skillId);
  }

  /// Imports or updates players from the 3D/2D Tactical Board into a specific
  /// team side (`home` or `away`) on the Dual Playground in one tap.
  int syncFrom3DBoard({
    required List<Player> boardPlayers,
    required bool isHomeTeam,
  }) {
    final filteredBoard =
        boardPlayers.where((bp) => bp.isHomeTeam == isHomeTeam).toList();
    final source = filteredBoard.isNotEmpty ? filteredBoard : boardPlayers;
    if (source.isEmpty) return 0;

    final updatedList = [...state.players];
    var changedCount = 0;

    for (final bp in source) {
      final pos = (bp.label != null && bp.label!.trim().isNotEmpty)
          ? bp.label!.trim().toUpperCase()
          : 'MID';
      final existingIndex = updatedList.indexWhere(
        (p) =>
            p.isHomeTeam == isHomeTeam &&
            (p.id == bp.id || p.jerseyNumber == bp.number),
      );

      if (existingIndex == -1) {
        updatedList.add(
          PlayerManualStats(
            id: bp.id,
            name: '${isHomeTeam ? 'Home' : 'Away'} #${bp.number} ($pos)',
            jerseyNumber: bp.number,
            position: pos,
            isHomeTeam: isHomeTeam,
            pitchX: bp.x.clamp(0.08, 0.92),
            pitchY: bp.y.clamp(0.08, 0.92),
          ),
        );
        changedCount++;
      } else {
        updatedList[existingIndex] = updatedList[existingIndex].copyWith(
          jerseyNumber: bp.number,
          position: pos,
          pitchX: bp.x.clamp(0.08, 0.92),
          pitchY: bp.y.clamp(0.08, 0.92),
        );
        changedCount++;
      }
    }

    state = state.copyWith(players: updatedList);
    _persistLocal();
    unawaited(_cloudSync.upsertAllPlayers(updatedList));
    return changedCount;
  }

  /// Generates a standard 4-3-3 11-player lineup with international position
  /// abbreviations for any empty side (`home` and/or `away`), mirroring Away
  /// coordinates vertically & horizontally so both teams face each other.
  int seedDefault11v11Squads() {
    const standardLineup = <({int number, String abbr, double x, double y})>[
      (number: 1, abbr: 'GK', x: 0.50, y: 0.08),
      (number: 2, abbr: 'RB', x: 0.15, y: 0.24),
      (number: 4, abbr: 'CB', x: 0.38, y: 0.22),
      (number: 5, abbr: 'CB', x: 0.62, y: 0.22),
      (number: 3, abbr: 'LB', x: 0.85, y: 0.24),
      (number: 6, abbr: 'CDM', x: 0.50, y: 0.38),
      (number: 8, abbr: 'CM', x: 0.34, y: 0.52),
      (number: 10, abbr: 'CAM', x: 0.66, y: 0.52),
      (number: 7, abbr: 'RW', x: 0.16, y: 0.72),
      (number: 11, abbr: 'LW', x: 0.84, y: 0.72),
      (number: 9, abbr: 'ST', x: 0.50, y: 0.82),
    ];

    final updatedPlayers = [...state.players];
    var addedCount = 0;

    for (final isHome in [true, false]) {
      final hasSide = updatedPlayers.any((p) => p.isHomeTeam == isHome);
      if (hasSide) continue;

      final side = isHome ? 'home' : 'away';
      for (final slot in standardLineup) {
        updatedPlayers.add(
          PlayerManualStats(
            id: '${side}_p_${slot.number}',
            name: '${slot.abbr} #${slot.number}',
            jerseyNumber: slot.number,
            position: slot.abbr,
            isHomeTeam: isHome,
            pitchX: isHome ? slot.x : (1.0 - slot.x),
            pitchY: isHome ? slot.y : (1.0 - slot.y),
          ),
        );
        addedCount++;
      }
    }

    if (addedCount == 0) return 0;

    state = state.copyWith(
      players: updatedPlayers,
      selectedPlayerId: state.selectedPlayerId ?? updatedPlayers.first.id,
    );
    _persistLocal();
    unawaited(_cloudSync.upsertAllPlayers(updatedPlayers));
    return addedCount;
  }

  // ── Live Playground Skill Clicking & Overall Calculation ────────────────

  /// Records a skill click (+1 or -1) for a player on either playground.
  /// Saves locally immediately and syncs the updated skill count to Supabase
  /// silently in the background.
  void recordSkillClick(
    String playerId,
    String skillId, {
    int delta = 1,
    int defaultRating = 80,
    bool recordUndo = true,
  }) {
    if (delta == 0) return;

    final updatedPlayers = [
      for (final p in state.players)
        if (p.id == playerId)
          _applySkillClick(
            p,
            skillId,
            delta: delta,
            defaultRating: defaultRating,
          )
        else
          p,
    ];

    final nextHistory = recordUndo
        ? [
            ...state.clickHistory.take(49),
            SkillClickEvent(
              playerId: playerId,
              skillId: skillId,
              delta: delta,
              timestamp: DateTime.now(),
            ),
          ]
        : state.clickHistory;

    state = state.copyWith(
      players: updatedPlayers,
      selectedPlayerId: playerId,
      clickHistory: nextHistory,
    );
    _persistLocal();
    _schedulePlayerCloudSync(playerId, touchedSkillId: skillId);
  }

  void undoLastSkillClick() {
    if (state.clickHistory.isEmpty) return;
    final last = state.clickHistory.last;
    final remaining =
        state.clickHistory.sublist(0, state.clickHistory.length - 1);
    final updatedPlayers = [
      for (final p in state.players)
        if (p.id == last.playerId)
          _applySkillClick(p, last.skillId, delta: -last.delta)
        else
          p,
    ];
    state = state.copyWith(
      players: updatedPlayers,
      clickHistory: remaining,
    );
    _persistLocal();
    _schedulePlayerCloudSync(last.playerId, touchedSkillId: last.skillId);
  }

  void resetWeeklySkillClicks() {
    state = state.copyWith(
      players: [
        for (final p in state.players)
          p.copyWith(
            skills: [
              for (final s in p.skills) s.copyWith(count: 0),
            ],
          ),
      ],
      clickHistory: const [],
    );
    _persistLocal();
    unawaited(_cloudSync.resetWeeklyClicksInCloud());
  }

  void recordWeeklyExport(WeeklyExportRecord record) {
    state = state.copyWith(
      weeklyExports: [record, ...state.weeklyExports].take(52).toList(),
    );
    _persistLocal();
    unawaited(
      _cloudSync.logWeeklyExport(
        isoWeek: record.weekLabel,
        format: record.format,
        homeOverall: state.homeTeamSummary.averagePlayerOverall,
        awayOverall: state.awayTeamSummary.averagePlayerOverall,
        totalClicks: record.totalSkillClicks,
      ),
    );
  }

  static PlayerManualStats _applySkillClick(
    PlayerManualStats player,
    String skillId, {
    required int delta,
    int defaultRating = 80,
  }) {
    final existing = player.skillEntry(skillId);
    if (existing == null) {
      if (delta <= 0) return player;
      return player.copyWith(
        skills: [
          ...player.skills,
          PlayerSkillEntry(
            skillId: skillId,
            rating: defaultRating,
            count: delta,
          ),
        ],
      );
    }

    final nextCount = (existing.count + delta).clamp(0, 9999);
    return player.copyWith(
      skills: [
        for (final s in player.skills)
          if (s.skillId == skillId) s.copyWith(count: nextCount) else s,
      ],
    );
  }

  // ── Player CRUD & Manual Stats ──────────────────────────────────────────

  PlayerManualStats addPlayer({
    required String name,
    required int jerseyNumber,
    required String position,
    bool isHomeTeam = true,
  }) {
    final pos = position.trim().toUpperCase();
    final defaultPos = PlayerManualStats.defaultPitchPositionFor(pos);
    final created = PlayerManualStats(
      id: _uuid.v4(),
      name: name.trim(),
      jerseyNumber: jerseyNumber,
      position: pos,
      isHomeTeam: isHomeTeam,
      pitchX: defaultPos.dx,
      pitchY: defaultPos.dy,
    );
    state = state.copyWith(
      players: [...state.players, created],
      selectedPlayerId: created.id,
    );
    _persistLocal();
    unawaited(_cloudSync.upsertPlayerStats(created));
    return created;
  }

  void updatePlayer(PlayerManualStats updated) {
    state = state.copyWith(
      players: [
        for (final p in state.players)
          if (p.id == updated.id) updated else p,
      ],
    );
    _persistLocal();
    unawaited(_cloudSync.upsertPlayerStats(updated));
  }

  void deletePlayer(String playerId) {
    final remaining = state.players.where((p) => p.id != playerId).toList();
    state = state.copyWith(
      players: remaining,
      selectedPlayerId: remaining.isNotEmpty ? remaining.first.id : null,
    );
    _persistLocal();
    unawaited(_cloudSync.deletePlayerStats(playerId));
  }

  void incrementStat(String playerId, PlayerStatField field, int delta) {
    state = state.copyWith(
      players: [
        for (final p in state.players)
          if (p.id == playerId) _applyDelta(p, field, delta) else p,
      ],
    );
    _persistLocal();
    final updated = _findPlayer(playerId);
    if (updated != null) {
      unawaited(_cloudSync.upsertPlayerStats(updated));
    }
  }

  void setManualRating(String playerId, double rating) {
    state = state.copyWith(
      players: [
        for (final p in state.players)
          if (p.id == playerId) p.copyWith(manualRating: rating) else p,
      ],
    );
    _persistLocal();
    final updated = _findPlayer(playerId);
    if (updated != null) {
      unawaited(_cloudSync.upsertPlayerStats(updated));
    }
  }

  void resetAllPlayerStats() {
    state = state.copyWith(
      players: [
        for (final p in state.players)
          p.copyWith(
            matchesPlayed: 0,
            minutesPlayed: 0,
            goals: 0,
            assists: 0,
            shots: 0,
            shotsOnTarget: 0,
            passesCompleted: 0,
            keyPasses: 0,
            tackles: 0,
            interceptions: 0,
            saves: 0,
            yellowCards: 0,
            redCards: 0,
            manualRating: 6.5,
          ),
      ],
    );
    _persistLocal();
    unawaited(_cloudSync.upsertAllPlayers(state.players));
  }

  /// Imports players from the Tactical Board that are not yet in the stats roster.
  /// Returns the number of newly added players.
  int syncFromTacticalBoard(List<Player> boardPlayers) {
    final existingKeys = state.players
        .map((p) => '${p.isHomeTeam}_${p.jerseyNumber}')
        .toSet();

    final additions = <PlayerManualStats>[];
    for (final bp in boardPlayers) {
      final key = '${bp.isHomeTeam}_${bp.number}';
      if (existingKeys.contains(key)) continue;
      existingKeys.add(key);
      final pos = (bp.label != null && bp.label!.trim().isNotEmpty)
          ? bp.label!.trim().toUpperCase()
          : 'MID';
      final defaultPos = PlayerManualStats.defaultPitchPositionFor(pos);
      additions.add(
        PlayerManualStats(
          id: 'board_${bp.id}',
          name: '${bp.isHomeTeam ? 'Home' : 'Away'} #${bp.number} ($pos)',
          jerseyNumber: bp.number,
          position: pos,
          isHomeTeam: bp.isHomeTeam,
          pitchX: defaultPos.dx,
          pitchY: defaultPos.dy,
        ),
      );
    }

    if (additions.isEmpty) return 0;

    state = state.copyWith(
      players: [...state.players, ...additions],
      selectedPlayerId: state.selectedPlayerId ?? additions.first.id,
    );
    _persistLocal();
    unawaited(_cloudSync.upsertAllPlayers(additions));
    return additions.length;
  }

  // ── Match Results (Overall Results) ─────────────────────────────────────

  MatchResultEntry addMatchResult({
    required String opponent,
    required int goalsFor,
    required int goalsAgainst,
    required DateTime date,
    bool isHome = true,
    String competition = 'League',
    String notes = '',
  }) {
    final entry = MatchResultEntry(
      id: _uuid.v4(),
      opponent: opponent.trim(),
      goalsFor: goalsFor.clamp(0, 99),
      goalsAgainst: goalsAgainst.clamp(0, 99),
      date: date,
      isHome: isHome,
      competition: competition.trim().isEmpty ? 'League' : competition.trim(),
      notes: notes.trim(),
    );
    state = state.copyWith(matches: [entry, ...state.matches]);
    _persistLocal();
    unawaited(_cloudSync.upsertMatchResult(entry));
    return entry;
  }

  void deleteMatchResult(String matchId) {
    state = state.copyWith(
      matches: state.matches.where((m) => m.id != matchId).toList(),
    );
    _persistLocal();
    unawaited(_cloudSync.deleteMatchResult(matchId));
  }

  // ── Skills Board & Player Feature Counting ──────────────────────────────

  SkillDefinition addSkillToBoard({
    required String name,
    required SkillCategory category,
    String description = '',
  }) {
    final skill = SkillDefinition(
      id: _uuid.v4(),
      name: name.trim(),
      category: category,
      description: description.trim(),
    );
    state = state.copyWith(
      skillsBoard: [...state.skillsBoard, skill],
      activeSkillId: state.activeSkillId ?? skill.id,
    );
    _persistLocal();
    unawaited(_cloudSync.upsertSkillDefinition(skill));
    return skill;
  }

  void updateSkillOnBoard(SkillDefinition updated) {
    state = state.copyWith(
      skillsBoard: [
        for (final s in state.skillsBoard)
          if (s.id == updated.id) updated else s,
      ],
    );
    _persistLocal();
    unawaited(_cloudSync.upsertSkillDefinition(updated));
  }

  void removeSkillFromBoard(String skillId) {
    final remainingSkills =
        state.skillsBoard.where((s) => s.id != skillId).toList();
    state = state.copyWith(
      skillsBoard: remainingSkills,
      activeSkillId: state.activeSkillId == skillId
          ? (remainingSkills.isNotEmpty ? remainingSkills.first.id : null)
          : state.activeSkillId,
      players: [
        for (final p in state.players)
          p.copyWith(
            skills: p.skills.where((e) => e.skillId != skillId).toList(),
          ),
      ],
    );
    _persistLocal();
    unawaited(_cloudSync.deleteSkillDefinition(skillId));
  }

  void togglePlayerSkill(
    String playerId,
    String skillId, {
    int defaultRating = 80,
  }) {
    final hadSkill = _findPlayer(playerId)?.hasSkill(skillId) ?? false;
    state = state.copyWith(
      players: [
        for (final p in state.players)
          if (p.id == playerId)
            hadSkill
                ? p.copyWith(
                    skills: p.skills
                        .where((e) => e.skillId != skillId)
                        .toList(),
                  )
                : p.copyWith(
                    skills: [
                      ...p.skills,
                      PlayerSkillEntry(skillId: skillId, rating: defaultRating),
                    ],
                  )
          else
            p,
      ],
    );
    _persistLocal();

    if (hadSkill) {
      unawaited(
        _cloudSync.deleteAssignedSkill(playerId: playerId, skillId: skillId),
      );
    } else {
      final entry = _findPlayer(playerId)?.skillEntry(skillId);
      if (entry != null) {
        unawaited(
          _cloudSync.upsertAssignedSkill(playerId: playerId, entry: entry),
        );
      }
    }
  }

  void setPlayerSkillRating(String playerId, String skillId, int rating) {
    state = state.copyWith(
      players: [
        for (final p in state.players)
          if (p.id == playerId)
            p.copyWith(
              skills: [
                for (final e in p.skills)
                  if (e.skillId == skillId) e.copyWith(rating: rating) else e,
              ],
            )
          else
            p,
      ],
    );
    _persistLocal();

    final entry = _findPlayer(playerId)?.skillEntry(skillId);
    if (entry != null) {
      unawaited(
        _cloudSync.upsertAssignedSkill(playerId: playerId, entry: entry),
      );
    }
  }

  /// Counts total features/skills for any player by ID.
  int countFeaturesForPlayer(String playerId) {
    for (final p in state.players) {
      if (p.id == playerId) return p.featureCount;
    }
    return 0;
  }

  static PlayerManualStats _applyDelta(
    PlayerManualStats p,
    PlayerStatField field,
    int delta,
  ) {
    return switch (field) {
      PlayerStatField.matchesPlayed =>
        p.copyWith(matchesPlayed: p.matchesPlayed + delta),
      PlayerStatField.minutesPlayed =>
        p.copyWith(minutesPlayed: p.minutesPlayed + delta),
      PlayerStatField.goals => p.copyWith(goals: p.goals + delta),
      PlayerStatField.assists => p.copyWith(assists: p.assists + delta),
      PlayerStatField.shots => p.copyWith(shots: p.shots + delta),
      PlayerStatField.shotsOnTarget => p.copyWith(
          shots: (p.shotsOnTarget + delta) > p.shots
              ? (p.shotsOnTarget + delta)
              : p.shots,
          shotsOnTarget: p.shotsOnTarget + delta,
        ),
      PlayerStatField.passesCompleted =>
        p.copyWith(passesCompleted: p.passesCompleted + delta),
      PlayerStatField.keyPasses => p.copyWith(keyPasses: p.keyPasses + delta),
      PlayerStatField.tackles => p.copyWith(tackles: p.tackles + delta),
      PlayerStatField.interceptions =>
        p.copyWith(interceptions: p.interceptions + delta),
      PlayerStatField.saves => p.copyWith(saves: p.saves + delta),
      PlayerStatField.yellowCards =>
        p.copyWith(yellowCards: p.yellowCards + delta),
      PlayerStatField.redCards => p.copyWith(redCards: p.redCards + delta),
    };
  }
}

final localPlayerStatsStoreProvider = Provider<LocalPlayerStatsStore>(
  (ref) => LocalPlayerStatsStore(),
);

final supabasePlayerStatsSyncProvider = Provider<SupabasePlayerStatsSync>(
  (ref) => SupabasePlayerStatsSync(),
);

final playerStatsProvider =
    StateNotifierProvider<PlayerStatsNotifier, PlayerStatsState>((ref) {
  return PlayerStatsNotifier(
    ref.watch(localPlayerStatsStoreProvider),
    cloudSync: ref.watch(supabasePlayerStatsSyncProvider),
  );
});

/// Scoped selector for a single player's stats on the 3D Tactical Board HUD
/// so updating one player never triggers unnecessary 3D scene rebuilds.
final selected3DPlayerStatsProvider =
    Provider.family<PlayerManualStats?, String?>((ref, playerId) {
  if (playerId == null) return null;
  final players = ref.watch(playerStatsProvider.select((s) => s.players));
  for (final p in players) {
    if (p.id == playerId) return p;
  }
  return null;
});
