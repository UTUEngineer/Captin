import 'dart:convert';
import 'dart:typed_data';

import 'package:captain/features/player_stats/application/player_stats_notifier.dart';
import 'package:captain/features/player_stats/data/weekly_export_saver.dart';
import 'package:captain/features/player_stats/domain/player_manual_stats.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

enum WeeklyExportFormat {
  pdf('PDF', 'pdf'),
  csv('CSV', 'csv'),
  json('JSON', 'json');

  const WeeklyExportFormat(this.label, this.extension);
  final String label;
  final String extension;
}

/// Generates and shares weekly reports (PDF, CSV, JSON) for both teams'
/// playground skill clicks, player overalls, team overalls, and manual stats.
class WeeklyStatsExportService {
  const WeeklyStatsExportService();

  /// Returns an ISO-style week label like `2026-W49 (Nov 30 - Dec 6)`.
  static String weekLabelFor(DateTime date) {
    final monday = date.subtract(Duration(days: date.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    final firstJan = DateTime(date.year, 1, 1);
    final dayOfYear = date.difference(firstJan).inDays + 1;
    final weekNumber = ((dayOfYear - date.weekday + 10) / 7).floor().clamp(1, 53);

    String fmt(DateTime d) {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      return '${months[d.month - 1]} ${d.day}';
    }

    return '${date.year}-W${weekNumber.toString().padLeft(2, '0')} (${fmt(monday)} - ${fmt(sunday)})';
  }

  /// Builds a clean CSV spreadsheet string with Home/Away overalls and per-player skill counts.
  String buildCsv(PlayerStatsState state, {DateTime? now}) {
    final timestamp = now ?? DateTime.now();
    final week = weekLabelFor(timestamp);
    final home = state.homeTeamSummary;
    final away = state.awayTeamSummary;
    final skills = state.skillsBoard;
    final buffer = StringBuffer();

    String esc(Object? value) {
      final s = '$value'.replaceAll('"', '""');
      return '"$s"';
    }

    buffer.writeln('Captain Weekly Player Stats & Skills Report');
    buffer.writeln('Week,${esc(week)},Exported At,${esc(timestamp.toIso8601String())}');
    buffer.writeln();

    // Team Overall Summary section
    buffer.writeln('TEAM OVERALL SUMMARY');
    buffer.writeln('Team,Players,Total Skill Clicks,Assigned Features,Avg Player Overall,Goals,Assists,MVP');
    buffer.writeln([
      esc(home.teamName),
      home.playerCount,
      home.totalSkillClicks,
      home.totalAssignedFeatures,
      home.averagePlayerOverall.toStringAsFixed(1),
      home.totalGoals,
      home.totalAssists,
      esc(home.mvpPlayer?.name ?? '-'),
    ].join(','));
    buffer.writeln([
      esc(away.teamName),
      away.playerCount,
      away.totalSkillClicks,
      away.totalAssignedFeatures,
      away.averagePlayerOverall.toStringAsFixed(1),
      away.totalGoals,
      away.totalAssists,
      esc(away.mvpPlayer?.name ?? '-'),
    ].join(','));
    buffer.writeln();

    // Per-Player table with every skill column
    buffer.writeln('PLAYER STATISTICS & SKILL COUNTS');
    final headers = [
      'Team',
      'Jersey #',
      'Player Name',
      'Position',
      'Overall (0-100)',
      'Manual Rating',
      'Total Skill Clicks',
      'Features Count',
      'Goals',
      'Assists',
      'Shots',
      'Passes',
      'Tackles',
      'Yellow',
      'Red',
      ...skills.map((s) => s.name),
    ];
    buffer.writeln(headers.map(esc).join(','));

    for (final p in state.players) {
      final row = [
        p.isHomeTeam ? 'Home' : 'Away',
        p.jerseyNumber,
        p.name,
        p.position,
        p.computedOverall.toStringAsFixed(1),
        p.manualRating.toStringAsFixed(1),
        p.totalSkillClicks,
        p.featureCount,
        p.goals,
        p.assists,
        p.shots,
        p.passesCompleted,
        p.tackles,
        p.yellowCards,
        p.redCards,
        ...skills.map((s) => p.countForSkill(s.id)),
      ];
      buffer.writeln(row.map(esc).join(','));
    }

    return buffer.toString();
  }

  /// Builds a structured JSON weekly backup string.
  String buildJson(PlayerStatsState state, {DateTime? now}) {
    final timestamp = now ?? DateTime.now();
    final home = state.homeTeamSummary;
    final away = state.awayTeamSummary;
    final payload = {
      'reportType': 'captain_weekly_stats_and_skills',
      'weekLabel': weekLabelFor(timestamp),
      'exportedAt': timestamp.toIso8601String(),
      'teamOveralls': {
        'home': {
          'teamName': home.teamName,
          'playerCount': home.playerCount,
          'totalSkillClicks': home.totalSkillClicks,
          'averagePlayerOverall':
              double.parse(home.averagePlayerOverall.toStringAsFixed(2)),
          'totalGoals': home.totalGoals,
          'totalAssists': home.totalAssists,
          'mvp': home.mvpPlayer?.name,
        },
        'away': {
          'teamName': away.teamName,
          'playerCount': away.playerCount,
          'totalSkillClicks': away.totalSkillClicks,
          'averagePlayerOverall':
              double.parse(away.averagePlayerOverall.toStringAsFixed(2)),
          'totalGoals': away.totalGoals,
          'totalAssists': away.totalAssists,
          'mvp': away.mvpPlayer?.name,
        },
      },
      'players': state.players
          .map((p) => {
                ...p.toJson(),
                'totalSkillClicks': p.totalSkillClicks,
                'computedOverall':
                    double.parse(p.computedOverall.toStringAsFixed(2)),
              })
          .toList(),
      'skillsBoard': state.skillsBoard.map((s) => s.toJson()).toList(),
      'matches': state.matches.map((m) => m.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Builds a multi-page weekly PDF report with Home vs Away overalls and full player breakdown.
  Future<Uint8List> buildPdf(PlayerStatsState state, {DateTime? now}) async {
    final timestamp = now ?? DateTime.now();
    final week = weekLabelFor(timestamp);
    final home = state.homeTeamSummary;
    final away = state.awayTeamSummary;
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'CAPTAIN - WEEKLY SQUAD & SKILLS REPORT',
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Week: $week',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-${timestamp.day.toString().padLeft(2, '0')}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Team Overall Comparison (Home vs Away)',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey800,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headers: const [
              'Team',
              'Players',
              'Skill Clicks',
              'Features',
              'Avg Overall',
              'G / A',
              'MVP',
            ],
            data: [
              [
                home.teamName,
                '${home.playerCount}',
                '${home.totalSkillClicks}',
                '${home.totalAssignedFeatures}',
                home.averagePlayerOverall.toStringAsFixed(1),
                '${home.totalGoals} / ${home.totalAssists}',
                home.mvpPlayer?.name ?? '-',
              ],
              [
                away.teamName,
                '${away.playerCount}',
                '${away.totalSkillClicks}',
                '${away.totalAssignedFeatures}',
                away.averagePlayerOverall.toStringAsFixed(1),
                '${away.totalGoals} / ${away.totalAssists}',
                away.mvpPlayer?.name ?? '-',
              ],
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Home Team - Player Overall & Skill Clicks',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _buildPlayersPdfTable(state.homePlayers),
          pw.SizedBox(height: 16),
          pw.Text(
            'Away Team - Player Overall & Skill Clicks',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _buildPlayersPdfTable(state.awayPlayers),
        ],
      ),
    );

    return Uint8List.fromList(await doc.save());
  }

  pw.Widget _buildPlayersPdfTable(List<PlayerManualStats> players) {
    final sorted = List<PlayerManualStats>.from(players)
      ..sort((a, b) => b.computedOverall.compareTo(a.computedOverall));
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(
        fontWeight: pw.FontWeight.bold,
        fontSize: 8.5,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.teal700),
      cellStyle: const pw.TextStyle(fontSize: 8.5),
      headers: const [
        '#',
        'Player',
        'Pos',
        'Overall',
        'Rating',
        'Clicks',
        'Skills',
        'G',
        'A',
        'Pass',
        'Tkl',
      ],
      data: sorted
          .map(
            (p) => [
              '${p.jerseyNumber}',
              p.name,
              p.position,
              p.computedOverall.toStringAsFixed(1),
              p.manualRating.toStringAsFixed(1),
              '${p.totalSkillClicks}',
              '${p.featureCount}',
              '${p.goals}',
              '${p.assists}',
              '${p.passesCompleted}',
              '${p.tackles}',
            ],
          )
          .toList(),
    );
  }

  /// Writes the weekly report to disk, opens the OS share sheet, and returns
  /// a [WeeklyExportRecord] to store in the weekly export history.
  Future<WeeklyExportRecord> exportAndShare({
    required PlayerStatsState state,
    required WeeklyExportFormat format,
    bool share = true,
  }) async {
    final now = DateTime.now();
    final weekLabel = weekLabelFor(now);
    final safeWeek = weekLabel.split(' ').first;
    final fileName =
        'captain_weekly_${safeWeek}_${now.millisecondsSinceEpoch}.${format.extension}';

    final Uint8List bytes;
    final String mimeType;
    switch (format) {
      case WeeklyExportFormat.pdf:
        bytes = await buildPdf(state, now: now);
        mimeType = 'application/pdf';
      case WeeklyExportFormat.csv:
        bytes = Uint8List.fromList(utf8.encode(buildCsv(state, now: now)));
        mimeType = 'text/csv';
      case WeeklyExportFormat.json:
        bytes = Uint8List.fromList(utf8.encode(buildJson(state, now: now)));
        mimeType = 'application/json';
    }

    final savedPath = await saveAndShareWeeklyExport(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
      subject: 'Captain Weekly Report - $weekLabel',
      text: 'Weekly team & player skill statistics ($weekLabel)',
      share: share,
    );

    return WeeklyExportRecord(
      id: _uuid.v4(),
      weekLabel: weekLabel,
      exportedAt: now,
      format: format.label,
      filePath: savedPath,
      totalPlayers: state.players.length,
      totalSkillClicks: state.totalSkillClicksAllPlayers,
    );
  }
}
