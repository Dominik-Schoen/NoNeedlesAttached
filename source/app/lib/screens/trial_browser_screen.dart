import 'package:flutter/material.dart';
import 'package:lactouch/circle_trial_export.dart';

import '../circle_trial.dart';
import '../default_trials.dart';

/// Screen for browsing generated [CircleTrial]s with predefined start and end
/// regions.
class TrialBrowserScreen extends StatefulWidget {
  const TrialBrowserScreen({super.key});

  @override
  State<TrialBrowserScreen> createState() => _TrialBrowserScreenState();
}

class _TrialBrowserScreenState extends State<TrialBrowserScreen> {
  final List<CircleTrial> _trials = kDefaultTrials;
  int _current = 0;

  @override
  void initState() {
    super.initState();
    _printCurrent();
  }

  void _printCurrent() {
    final t = _trials[_current];
    debugPrint(
      'Trial ${_current + 1}: CircleTrial(id: "${t.id}", x: ${t.x}, y: ${t.y}, diameter: ${t.diameter}, spline: ${t.spline})',
    );
    logCircleTrialToJson(t);
    logCircleTrialToDart(t);
  }

  void _next() {
    if (_current >= _trials.length - 1) return;
    setState(() => _current++);
    _printCurrent();
  }

  void _prev() {
    if (_current <= 0) return;
    setState(() => _current--);
    _printCurrent();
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
    }
    return path;
  }

  @override
  Widget build(BuildContext context) {
    final trial = _trials[_current];
    return Scaffold(
      appBar: AppBar(title: const Text('Trial Browser')),
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _TrialPainter(_buildSplinePath(trial), trial),
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: Text(
              'Trial ${_current + 1}/${_trials.length}: ${trial.id}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomAppBar(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(icon: const Icon(Icons.arrow_back), onPressed: _prev),
            IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _next),
          ],
        ),
      ),
    );
  }
}

class _TrialPainter extends CustomPainter {
  _TrialPainter(this.path, this.trial);

  final Path path;
  final CircleTrial trial;

  @override
  void paint(Canvas canvas, Size size) {
    final circlePaint =
        Paint()
          ..color = Colors.blue.withOpacity(0.3)
          ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(trial.x, trial.y),
      trial.diameter / 2,
      circlePaint,
    );

    final pathPaint =
        Paint()
          ..color = Colors.red
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
    canvas.drawPath(path, pathPaint);
  }

  @override
  bool shouldRepaint(covariant _TrialPainter oldDelegate) {
    return oldDelegate.trial != trial;
  }
}
