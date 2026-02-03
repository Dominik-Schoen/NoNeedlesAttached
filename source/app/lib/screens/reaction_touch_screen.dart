import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../circle_trial.dart';
import 'thank_you_screen.dart';

/// Whether to draw a small green dot at the end of the swipe spline.
const bool kShowSplineEndDot = false;

/// Screen that runs a series of circle touch trials. A circle is displayed at
/// each predefined location and diameter. The user is expected to tap as quickly
/// and accurately as possible. After each tap the offset from the centre is
/// printed to the console. Once all trials are complete the screen pops back to
/// the previous page.
class ReactionTouchScreen extends StatefulWidget {
  const ReactionTouchScreen({
    super.key,
    required this.trials,
    this.training = false,
  });

  /// List of circle trials that should be shown in order.
  final List<CircleTrial> trials;

  /// Whether this screen should run in training mode without logging to a file.
  final bool training;

  @override
  State<ReactionTouchScreen> createState() => _ReactionTouchScreenState();
}

class _ReactionTouchScreenState extends State<ReactionTouchScreen> {
  late final List<CircleTrial> _trials;
  int _current = 0;

  // Trial UI state
  bool _showCircle = false;
  bool _showStartButton = true;

  // Hold button state
  bool _isHolding = false;
  double _holdProgress = 0; // 0..1
  Timer? _holdTimer;
  DateTime? _holdStart;
  DateTime? _holdReachedAt;

  // Reaction timing state
  DateTime? _fingerLiftedAt;
  int? _cognitiveMs;
  bool _awaitingTouch = false;

  // Spline rendering state
  bool _showSpline = false;
  Path? _splinePath;
  Offset? _splineEnd;
  bool _swipeActive = false;

  IOSink? _logSink;

  final Random _rng = Random();
  int _holdThresholdMs = 700;

  int _nextHoldThreshold() => 200 + _rng.nextInt(900);

  @override
  void initState() {
    super.initState();
    _trials = List.of(widget.trials)..shuffle();
    if (!widget.training) {
      _startLogging();
    }
    _holdThresholdMs = _nextHoldThreshold();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    if (!widget.training) {
      _stopLogging();
    }
    super.dispose();
  }

  Future<void> _startLogging() async {
    final rand = Random().nextInt(1 << 32);
    final ts = DateTime.now().toIso8601String().replaceAll(':', '-');
    final fileName = '${rand}_${ts}_touchscreen.tsv';
    final path = await AppState.touchStream.startRecording(
      fileName,
      participantId: AppState.participantId,
    );
    if (path != null) {
      final reactionPath = path.replaceFirst('.tsv', '_reaction_task.tsv');
      _logSink = File(reactionPath).openWrite();
      _logSink!.writeln(
        'trial_id\ttrial_x\ttrial_y\ttrial_diameter\ttouch_x\ttouch_y\t'
        'dx\tdy\tdist\tcognitive_reactiontime_ms\tfinger_traveltime_ms\t'
        'participant_id\tperceived_exertion\tblood_lactate\ttraining_type\trecording_phase\tswipe_id',
      );
    }
  }

  Future<void> _stopLogging() async {
    await AppState.touchStream.stopRecording();
    await _logSink?.flush();
    await _logSink?.close();
    _logSink = null;
  }

  Path _buildSplinePath(CircleTrial trial) {
    final path = Path()..moveTo(trial.x, trial.y);
    final points = trial.spline;
    for (int i = 0; i < points.length; i += 3) {
      final c1 = points[i];
      final c2 = points[i + 1];
      final end = points[i + 2];
      path.cubicTo(
        trial.x + c1.dx,
        trial.y + c1.dy,
        trial.x + c2.dx,
        trial.y + c2.dy,
        trial.x + end.dx,
        trial.y + end.dy,
      );
      if (i + 3 >= points.length) {
        _splineEnd = Offset(trial.x + end.dx, trial.y + end.dy);
      }
    }
    return path;
  }

  void _onHoldStart(TapDownDetails details) {
    if (_isHolding) return;
    _isHolding = true;
    _holdStart = DateTime.now();
    _holdProgress = 0;
    _holdTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      final elapsed = DateTime.now().difference(_holdStart!).inMilliseconds;
      if (elapsed >= _holdThresholdMs) {
        _holdProgress = 1;
        _holdTimer?.cancel();
        if (!_showCircle) {
          setState(() {
            _showCircle = true;
          });
        }
        _holdReachedAt ??= DateTime.now();
      } else {
        setState(() {
          _holdProgress = elapsed / _holdThresholdMs;
        });
      }
    });
    setState(() {});
  }

  void _onHoldEnd() {
    if (!_isHolding) return;
    _holdTimer?.cancel();
    final completed = _holdProgress >= 1 && _holdReachedAt != null;
    _isHolding = false;
    if (completed) {
      _fingerLiftedAt = DateTime.now();
      _cognitiveMs =
          _fingerLiftedAt!.difference(_holdReachedAt!).inMilliseconds;
      _awaitingTouch = true;
      setState(() {
        _showStartButton = false;
      });
    } else {
      setState(() {
        _holdProgress = 0;
        _showCircle = false;
      });
      _holdReachedAt = null;
    }
  }

  Future<void> _onPanDown(DragDownDetails details) async {
    if (!_awaitingTouch || !_showCircle || _swipeActive) return;
    final trial = _trials[_current];
    final pos = details.localPosition;
    final dx = pos.dx - trial.x;
    final dy = pos.dy - trial.y;
    final dist = sqrt(dx * dx + dy * dy);
    if (dist > trial.diameter / 2) return;
    final fingerMs =
        _fingerLiftedAt != null
            ? DateTime.now().difference(_fingerLiftedAt!).inMilliseconds
            : null;
    final swipeId = await AppState.touchStream.currentSwipeId();
    final pid = AppState.participantId;
    final touchX = pos.dx;
    final touchY = pos.dy;
    final cognitiveMs = _cognitiveMs;
    debugPrint(
      'trial ${trial.id} (${_current + 1}/${_trials.length}): '
      'tx=${trial.x.toStringAsFixed(5)}, ty=${trial.y.toStringAsFixed(5)}, '
      'diam=${trial.diameter.toStringAsFixed(5)}, '
      'touch=(${touchX.toStringAsFixed(5)},${touchY.toStringAsFixed(5)}), '
      'dx=${dx.toStringAsFixed(5)}, dy=${dy.toStringAsFixed(5)}, '
      'dist=${dist.toStringAsFixed(5)}, cognitive=${cognitiveMs}ms, '
      'finger_travel=${fingerMs}ms, participant=$pid, swipe=$swipeId',
    );
    final training = AppState.trainingTypes.join('|');
    final exertion = AppState.perceivedExertion;
    final lactate = AppState.bloodLactate;
    final phase = AppState.recordingPhase;
    _logSink?.writeln(
      '${trial.id}\t${trial.x.toStringAsFixed(5)}\t${trial.y.toStringAsFixed(5)}\t${trial.diameter.toStringAsFixed(5)}\t'
      '${touchX.toStringAsFixed(5)}\t${touchY.toStringAsFixed(5)}\t${dx.toStringAsFixed(5)}\t${dy.toStringAsFixed(5)}\t'
      '${dist.toStringAsFixed(5)}\t$cognitiveMs\t$fingerMs\t$pid\t$exertion\t$lactate\t$training\t$phase\t$swipeId',
    );

    final path = _buildSplinePath(trial);
    setState(() {
      _showSpline = true;
      _splinePath = path;
    });
    _swipeActive = true;
  }

  Future<void> _finishSwipe() async {
    if (!_swipeActive) return;
    _swipeActive = false;
    _current++;
    if (_current >= _trials.length) {
      if (!widget.training) {
        await _stopLogging();
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const ThankYouScreen()),
          );
        }
      } else {
        if (mounted) {
          Navigator.of(context).pop();
        }
      }
    } else {
      setState(() {
        _showCircle = false;
        _showStartButton = true;
        _holdProgress = 0;
        _showSpline = false;
        _splinePath = null;
        _splineEnd = null;
      });
      _holdReachedAt = null;
      _fingerLiftedAt = null;
      _cognitiveMs = null;
      _awaitingTouch = false;
      _holdThresholdMs = _nextHoldThreshold();
    }
  }

  @override
  Widget build(BuildContext context) {
    final trial = _trials[_current];
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown: (details) => _onPanDown(details),
        onPanEnd: (_) => _finishSwipe(),
        onPanCancel: () => _finishSwipe(),
        onTapUp: (_) => _finishSwipe(),
        child: Stack(
          children: [
            if (_showCircle)
              Positioned(
                left: trial.x - trial.diameter / 2,
                top: trial.y - trial.diameter / 2,
                child: SizedBox(
                  width: trial.diameter,
                  height: trial.diameter,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: trial.diameter,
                        height: trial.diameter,
                        decoration: const BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: const BoxDecoration(
                          color: Colors.black,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_splinePath != null)
              Positioned.fill(
                child: CustomPaint(painter: _SplinePainter(_splinePath!)),
              ),
            if (_splineEnd != null && kShowSplineEndDot)
              Positioned(
                left: _splineEnd!.dx - 4,
                top: _splineEnd!.dy - 4,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            if (_isHolding && !_showCircle)
              Center(
                child: SizedBox(
                  width: 100,
                  height: 100,
                  child: const CircularProgressIndicator(),
                ),
              ),
            if (_showStartButton)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: GestureDetector(
                    onTapDown: _onHoldStart,
                    onTapUp: (_) => _onHoldEnd(),
                    onTapCancel: _onHoldEnd,
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          !_isHolding
                              ? 'Hold'
                              : _holdProgress >= 1
                              ? 'Lift'
                              : 'Hold',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SplinePainter extends CustomPainter {
  _SplinePainter(this.path);

  final Path path;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.red
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SplinePainter oldDelegate) =>
      oldDelegate.path != path;
}
