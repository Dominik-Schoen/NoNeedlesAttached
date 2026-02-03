import 'dart:math';
import 'dart:ui';

/// Generates a random cubic Bézier spline starting from [start].
///
/// The returned list contains groups of three [Offset] values: the first and
/// second are control points and the third is the end point, all relative to
/// [start]. The points are generated so that all intermediate positions remain
/// within the bounds specified by [size].
///
/// Providing an optional [seed] allows reproducible output when generating
/// splines in the editor.
///
/// The [margin] parameter keeps the generated points at least that many logical
/// pixels away from the screen edges. The step size for each segment can be
/// adjusted via [minStep] and [maxStep] to influence the overall length of the
/// spline.
List<Offset> generateSpline(
  Offset start,
  Size size, {
  int? seed,
  double margin = 0,
  double minStep = 50,
  double maxStep = 100,
}) {
  assert(minStep <= maxStep, 'minStep must not be greater than maxStep');
  final rand = Random(seed);
  final points = <Offset>[];
  var current = start;
  for (int i = 0; i < 3; i++) {
    Offset next;
    do {
      final len = minStep + rand.nextDouble() * (maxStep - minStep);
      final ang = rand.nextDouble() * 2 * pi;
      next = current + Offset(cos(ang) * len, sin(ang) * len);
    } while (next.dx <= margin ||
        next.dx >= size.width - margin ||
        next.dy <= margin ||
        next.dy >= size.height - margin);
    points.add(next - start);
    current = next;
  }
  return points;
}
