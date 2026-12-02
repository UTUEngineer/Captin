import 'dart:async';

import 'package:captain/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Standalone match half timer bar (1st Half 00:00 / 2nd Half 45:00).
///
/// Kept as its own [StatefulWidget] so ticking every second never rebuilds
/// the dual team pitches or player tokens underneath.
class MatchTimerBar extends StatefulWidget {
  const MatchTimerBar({
    super.key,
    this.onHalfChanged,
  });

  final ValueChanged<String>? onHalfChanged;

  @override
  State<MatchTimerBar> createState() => _MatchTimerBarState();
}

class _MatchTimerBarState extends State<MatchTimerBar> {
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _isRunning = false;
  int _currentHalf = 1; // 1 = 1st Half, 2 = 2nd Half

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _elapsedSeconds++);
        }
      });
    }
  }

  void _switchHalf(int half) {
    _timer?.cancel();
    setState(() {
      _currentHalf = half;
      _isRunning = false;
      _elapsedSeconds = half == 2 ? 45 * 60 : 0;
    });
    widget.onHalfChanged?.call('H$half');
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _elapsedSeconds = _currentHalf == 2 ? 45 * 60 : 0;
    });
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                selectedBackgroundColor:
                    AppColors.primary.withValues(alpha: 0.22),
                selectedForegroundColor: AppColors.primary,
              ),
              segments: const [
                ButtonSegment(value: 1, label: Text('1st Half')),
                ButtonSegment(value: 2, label: Text('2nd Half')),
              ],
              selected: {_currentHalf},
              onSelectionChanged: (set) => _switchHalf(set.first),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surfaceSunken,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _formatDuration(_elapsedSeconds),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color:
                      _isRunning ? AppColors.primary : AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: _isRunning ? 'Pause timer' : 'Start timer',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                _isRunning
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_filled,
                color: _isRunning ? AppColors.gold : AppColors.primary,
                size: 26,
              ),
              onPressed: _toggleTimer,
            ),
            IconButton(
              tooltip: 'Reset half timer',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.refresh_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
              onPressed: _resetTimer,
            ),
          ],
        ),
      ),
    );
  }
}
