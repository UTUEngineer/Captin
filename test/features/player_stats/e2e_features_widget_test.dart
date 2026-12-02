import 'package:captain/features/home/presentation/home_screen.dart';
import 'package:captain/features/player_stats/presentation/player_stats_screen.dart';
import 'package:captain/features/video_analysis/domain/video_annotation.dart';
import 'package:captain/features/video_analysis/presentation/live_video_telestration_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('HomeScreen displays all new stats, dual playground, and video telestration entry points',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: HomeScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.text('2-Team Skill Playground & Weekly Export'), findsOneWidget);
    expect(find.text('Player Stats & Overall Results'), findsOneWidget);
    expect(find.text('Skills Board & Feature Counter'), findsOneWidget);
    expect(find.text('Live Video Telestration & Tagging'), findsOneWidget);
  });

  testWidgets('PlayerStatsScreen renders Dual Pitch, Overall Results, Player Stats, Skills Board, and Weekly Export without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: PlayerStatsScreen(initialTabIndex: 0)),
      ),
    );
    await tester.pumpAndSettle();

    // Dual Playground tab: MatchTimerBar + Home & Away playgrounds
    expect(find.text('1st Half'), findsOneWidget);
    expect(find.text('2nd Half'), findsOneWidget);
    expect(find.text('Home Team Playground'), findsOneWidget);
    expect(find.text('Away Team Playground'), findsOneWidget);

    // Switch to Overall Results tab
    await tester.tap(find.text('Overall Results'));
    await tester.pumpAndSettle();
    expect(find.text('Overall Match Results'), findsOneWidget);
    expect(find.text('SQUAD LEADERS'), findsOneWidget);

    // Switch to Skills Board tab
    await tester.tap(find.text('Skills Board'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Skills Board ('), findsOneWidget);

    // Open Weekly Export sheet
    await tester.tap(find.byTooltip('Weekly Export (PDF / CSV / JSON)'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly Data Export'), findsOneWidget);
    expect(find.text('Weekly PDF Report'), findsOneWidget);
    expect(find.text('Weekly CSV Spreadsheet'), findsOneWidget);
    expect(find.text('Weekly JSON Backup'), findsOneWidget);

    // Close sheet & test Cloud Sync button
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cloud Sync (Supabase)'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Working Offline-First'),
      findsOneWidget,
    );
  });

  testWidgets('LiveVideoTelestrationScreen renders toolbox, speed toggle, and live overall bar cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LiveVideoTelestrationScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Tag Player'), findsOneWidget);
    expect(find.text('Move / Track'), findsOneWidget);
    expect(find.text('Spotlight'), findsOneWidget);
    expect(find.text('Arrow'), findsOneWidget);
    expect(find.text('Freehand'), findsOneWidget);
    expect(find.text('Zone'), findsOneWidget);
    expect(find.text('1.0x'), findsOneWidget);

    // Cycle playback speed 1.0x -> 0.5x -> 1.5x
    await tester.tap(find.text('1.0x'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('0.5x'), findsOneWidget);

    await tester.tap(find.text('0.5x'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('1.5x'), findsOneWidget);
  });

  test('VideoPlayerMarker and TelestrationStroke smoothly interpolate motion keyframes',
      () {
    var marker = VideoPlayerMarker(
      id: 'm1',
      playerId: 'p9',
      playerName: 'Aymen Hussein',
      jerseyNumber: 9,
      position: 'ST',
      teamSide: 'home',
      normalizedPos: const Offset(0.2, 0.4),
      timestampMs: 1000,
    );
    marker = marker.withKeyframeAt(3000, const Offset(0.6, 0.8));

    expect(marker.isTracked, isTrue);
    final mid = marker.positionAt(2000);
    expect(mid.dx, closeTo(0.4, 0.001));
    expect(mid.dy, closeTo(0.6, 0.001));

    var spotlight = TelestrationStroke(
      id: 's1',
      tool: TelestrationTool.spotlight,
      color: Colors.amberAccent,
      points: const [Offset(0.3, 0.5)],
      timestampMs: 1000,
    );
    spotlight = spotlight.withTranslationAt(3000, const Offset(0.2, -0.2));

    final midCenter = spotlight.centerAt(2000);
    expect(midCenter.dx, closeTo(0.4, 0.001));
    expect(midCenter.dy, closeTo(0.4, 0.001));

    // Verify 3-phase Broadcast Spotlight lifecycle:
    // Phase 1 (t=0.0): Focused on player with dimmed pitch
    final phase1 = spotlight.spotlightStateAt(1000);
    expect(phase1.phase, SpotlightPhase.initialFocus);
    expect(phase1.opacity, 1.0);
    expect(phase1.dimmerAlpha, greaterThan(0.4));

    // Phase 2 (t=0.40 -> 1800ms): Disappears while player is moving
    final phase2 = spotlight.spotlightStateAt(1800);
    expect(phase2.phase, SpotlightPhase.movingHidden);
    expect(phase2.opacity, 0.0);
    expect(phase2.dimmerAlpha, 0.0);

    // Phase 3 (t=0.80 -> 2600ms): Returns back to spotlight player movement + trail
    final phase3 = spotlight.spotlightStateAt(2600);
    expect(phase3.phase, SpotlightPhase.returnMovementFocus);
    expect(phase3.opacity, 1.0);
    expect(phase3.showMovementTrail, isTrue);
  });
}
