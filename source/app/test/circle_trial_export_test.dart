import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lactouch/circle_trial.dart';
import 'package:lactouch/circle_trial_export.dart';

void main() {
  test('logCircleTrialToDart prints valid code', () {
    final trial = CircleTrial(
      id: 't1',
      x: 1,
      y: 2,
      diameter: 3,
      spline: const [
        Offset(0.1, 0.2),
        Offset(0.3, 0.4),
        Offset(0.5, 0.6),
      ],
    );
    const expected = '''
CircleTrial(
  id: 't1',
  x: 1.00000,
  y: 2.00000,
  diameter: 3.00000,
  spline: [
    Offset(0.10000, 0.20000),
    Offset(0.30000, 0.40000),
    Offset(0.50000, 0.60000),
  ],
);
''';
    expect(() => logCircleTrialToDart(trial), prints(expected));
  });
}
