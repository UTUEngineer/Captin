import 'package:captain/features/leagues/presentation/league_detail_screen.dart';
import 'package:captain/features/leagues/presentation/leagues_screen.dart';
import 'package:captain/features/leagues/domain/league.dart';
import 'package:captain/features/export/presentation/export_hub_screen.dart';
import 'package:captain/features/player_stats/presentation/player_stats_screen.dart';
import 'package:captain/features/onboarding/presentation/onboarding_screen.dart';
import 'package:captain/features/formations/domain/tactic_board_template.dart';

import 'package:captain/features/formations/presentation/formation_library_screen.dart';

import 'package:captain/features/home/presentation/home_screen.dart';

import 'package:captain/features/home/presentation/intro_video_screen.dart';
import 'package:captain/features/home/presentation/splash_screen.dart';

import 'package:captain/features/scouting/presentation/scouting_report_screen.dart';
import 'package:captain/features/settings/presentation/settings_screen.dart';

import 'package:captain/features/tactical_board/presentation/tactical_board_screen.dart';

import 'package:captain/features/training/presentation/drill_templates_screen.dart';
import 'package:captain/features/timeline/presentation/timeline_screen.dart';
import 'package:captain/features/video_analysis/domain/video_processing_args.dart';

import 'package:captain/features/video_analysis/presentation/analyze_video_screen.dart';
import 'package:captain/features/video_analysis/presentation/live_video_telestration_screen.dart';

import 'package:captain/features/video_analysis/presentation/video_analysis_result_screen.dart';

import 'package:captain/features/video_analysis/presentation/video_calibration_screen.dart';

import 'package:captain/features/video_analysis/presentation/video_processing_screen.dart';

import 'package:captain/screens/captain_hub_screen.dart';
import 'package:captain/screens/captain_main_dashboard.dart';
import 'package:captain/screens/captain_stadium_login_screen.dart';
import 'package:captain/screens/live_match_dashboard_screen.dart';
import 'package:captain/screens/post_match_report_screen.dart';
import 'package:captain/screens/squad_leaderboard_screen.dart';
import 'package:captain/screens/tactics_hub_screen.dart';
import 'package:captain/screens/playground_3d_hub_screen.dart';
import 'package:captain/screens/leagues_scouting_hub_screen.dart';
import 'package:captain/screens/play_sequence_screen.dart';
import 'package:captain/features/tactics/tactical_3d_pitch_board.dart';
import 'package:captain/features/scouting/player_profile_screen.dart';
import 'package:captain/features/scouting/dynamic_player_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

abstract final class AppRoutes {

  static const splash = '/';

  static const intro = '/intro';

  static const home = '/home';

  static const dashboard = '/dashboard';

  static const hub = '/hub';

  static const stadiumLogin = '/stadium_login';

  static const liveMatchDashboard = '/live_match_dashboard';

  static const postMatchReport = '/post_match_report';

  static const squadLeaderboard = '/squad_leaderboard';

  static const tactics = '/tactics';

  static const playground3d = '/playground_3d';

  static const leaguesScouting = '/leagues_scouting';

  static const tacticalBoard = '/tactical-board';

  static const formationLibrary = '/formation-library';

  static const savedBoards = '/saved-boards';

  static const settings = '/settings';

  static const analyzeVideo = '/analyze-video';

  static const analyzeVideoProcessing = '/analyze-video/processing';

  static const scoutingReport = '/scouting-report';

  static const matchTimeline = '/match-timeline';

  static const trainingTemplates = '/training-templates';

  static const exportHub = '/export-hub';

  static const leagues = '/leagues';

  static const onboarding = '/onboarding';

  static const playerStats = '/player-stats';

  static const skillsBoard = '/skills-board';

  static const dualPlayground = '/dual-playground';

  static const videoTelestration = '/video-telestration';

  static String scoutingReportForVideo(String videoId) =>
      '/scouting-report?videoId=$videoId';



  static String videoCalibration(String videoId) =>

      '/analyze-video/$videoId/calibrate';



  static String videoResult(String videoId) =>

      '/analyze-video/$videoId/result';

  static String leagueDetail(int leagueId) => '/leagues/$leagueId';

}



final GoRouter appRouter = GoRouter(

  initialLocation: AppRoutes.intro,

  routes: [

    GoRoute(
      path: AppRoutes.intro,
      builder: (context, state) => const IntroVideoScreen(),
    ),

    GoRoute(

      path: AppRoutes.splash,

      builder: (context, state) => const SplashScreen(),

    ),

    GoRoute(

      path: AppRoutes.home,

      builder: (context, state) => const HomeScreen(),

    ),

    GoRoute(

      path: AppRoutes.dashboard,

      builder: (context, state) => const CaptainMainDashboard(),

    ),

    GoRoute(

      path: AppRoutes.hub,
      name: AppRoutes.hub,

      builder: (context, state) => const CaptainHubScreen(),

    ),

    GoRoute(
      path: AppRoutes.stadiumLogin,
      name: AppRoutes.stadiumLogin,
      builder: (context, state) => const CaptainStadiumLoginScreen(),
    ),

    GoRoute(
      path: AppRoutes.liveMatchDashboard,
      name: AppRoutes.liveMatchDashboard,
      builder: (context, state) => const LiveMatchDashboardScreen(),
    ),

    GoRoute(
      path: AppRoutes.postMatchReport,
      name: AppRoutes.postMatchReport,
      builder: (context, state) => const PostMatchReportScreen(),
    ),

    GoRoute(
      path: AppRoutes.squadLeaderboard,
      name: AppRoutes.squadLeaderboard,
      builder: (context, state) => const SquadLeaderboardScreen(),
    ),

    GoRoute(

      path: AppRoutes.tactics,
      name: AppRoutes.tactics,

      builder: (context, state) => const TacticsHubScreen(),

    ),

    GoRoute(

      path: AppRoutes.playground3d,
      name: AppRoutes.playground3d,

      builder: (context, state) => const Playground3DHubScreen(),

    ),

    GoRoute(

      path: AppRoutes.leaguesScouting,
      name: AppRoutes.leaguesScouting,

      builder: (context, state) => const LeaguesScoutingHubScreen(),

    ),

    GoRoute(
      path: '/tactical_3d_engine',
      name: '/tactical_3d_engine',
      builder: (context, state) => const Tactical3DBoardScreen(),
    ),

    GoRoute(
      path: '/play_sequence',
      name: '/play_sequence',
      builder: (context, state) => const KeyframeSequencePlaygroundScreen(),
    ),

    GoRoute(
      path: '/player_profile',
      name: '/player_profile',
      builder: (context, state) => const PlayerProfileScreen(),
    ),

    GoRoute(
      path: '/scouting_dynamic',
      name: '/scouting_dynamic',
      builder: (context, state) => const DynamicPlayerProfileScreen(playerId: 'sample-123'),
    ),

    GoRoute(

      path: AppRoutes.tacticalBoard,

      builder: (context, state) => TacticalBoardScreen(

        initialTemplate: state.extra as TacticBoardTemplate?,

        initialShow3D: state.uri.queryParameters['view'] == '3d',

      ),

    ),

    GoRoute(

      path: AppRoutes.formationLibrary,

      builder: (context, state) => const FormationLibraryScreen(),

    ),

    GoRoute(

      path: AppRoutes.savedBoards,

      builder: (context, state) => const FormationLibraryScreen(savedOnly: true),

    ),

    GoRoute(

      path: AppRoutes.settings,

      builder: (context, state) => const SettingsScreen(),

    ),

    GoRoute(
      path: AppRoutes.scoutingReport,
      builder: (context, state) => ScoutingReportScreen(
        videoId: state.uri.queryParameters['videoId'],
      ),
    ),

    GoRoute(
      path: AppRoutes.matchTimeline,
      builder: (context, state) => const TimelineScreen(),
    ),

    GoRoute(
      path: AppRoutes.trainingTemplates,
      builder: (context, state) => const DrillTemplatesScreen(),
    ),

    GoRoute(
      path: AppRoutes.onboarding,
      builder: (context, state) => const OnboardingScreen(),
    ),

    GoRoute(
      path: AppRoutes.exportHub,
      builder: (context, state) => const ExportHubScreen(),
    ),

    GoRoute(
      path: AppRoutes.leagues,
      builder: (context, state) => const LeaguesScreen(),
      routes: [
        GoRoute(
          path: ':leagueId',
          builder: (context, state) {
            final league = state.extra as League?;
            if (league != null) {
              return LeagueDetailScreen(league: league);
            }
            final leagueId = int.tryParse(state.pathParameters['leagueId'] ?? '');
            if (leagueId == null) {
              return const Scaffold(
                body: Center(child: Text('League not found')),
              );
            }
            return LeagueByIdScreen(leagueId: leagueId);
          },
        ),
      ],
    ),

    GoRoute(

      path: AppRoutes.analyzeVideo,

      builder: (context, state) => const AnalyzeVideoScreen(),

      routes: [

        GoRoute(

          path: 'processing',

          builder: (context, state) => VideoProcessingScreen(

            args: state.extra! as VideoProcessingArgs,

          ),

        ),

        GoRoute(

          path: ':videoId/calibrate',

          builder: (context, state) => VideoCalibrationScreen(

            videoId: state.pathParameters['videoId']!,

          ),

        ),

        GoRoute(

          path: ':videoId/result',

          builder: (context, state) => VideoAnalysisResultScreen(

            videoId: state.pathParameters['videoId']!,

          ),

        ),

      ],

    ),

    GoRoute(
      path: AppRoutes.dualPlayground,
      builder: (context, state) => const PlayerStatsScreen(initialTabIndex: 0),
    ),

    GoRoute(
      path: AppRoutes.playerStats,
      builder: (context, state) => const PlayerStatsScreen(initialTabIndex: 1),
    ),

    GoRoute(
      path: AppRoutes.skillsBoard,
      builder: (context, state) => const PlayerStatsScreen(initialTabIndex: 3),
    ),

    GoRoute(
      path: AppRoutes.videoTelestration,
      builder: (context, state) => const LiveVideoTelestrationScreen(),
    ),

  ],

);


