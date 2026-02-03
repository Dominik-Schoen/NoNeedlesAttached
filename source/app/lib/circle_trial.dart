import 'package:flutter/material.dart';

/// Data for a single circle touch trial.
class CircleTrial {
  const CircleTrial({
    required this.id,
    required this.x,
    required this.y,
    required this.diameter,
    required this.spline,
  });

  /// Unique identifier for the trial.
  final String id;

  /// x-coordinate of the circle centre in logical pixels.
  final double x;

  /// y-coordinate of the circle centre in logical pixels.
  final double y;

  /// Diameter of the circle in logical pixels.
  final double diameter;

  /// Cubic Bézier control points for the swipe spline in logical pixels.
  /// Points are interpreted in groups of three: control1, control2 and end
  /// point, relative to the circle centre.
  final List<Offset> spline;
}

