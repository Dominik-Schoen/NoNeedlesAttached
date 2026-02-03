import 'dart:convert';
import 'dart:io';

import 'circle_trial.dart';

/// Exports a list of [CircleTrial]s to a TSV file at [path].
///
/// The generated file contains a header and one line per trial with the
/// following columns:
/// `id`, `x`, `y`, `diameter` and `spline`.
///
/// The spline column encodes the relative control points as a semicolon
/// separated list of `dx,dy` pairs. This format is easy to parse from tools
/// such as R.
Future<void> exportCircleTrialsToTsv(
  List<CircleTrial> trials,
  String path,
) async {
  final sink = File(path).openWrite();
  sink.writeln('id\tx\ty\tdiameter\tspline');
  for (final t in trials) {
    final spline = t.spline.map((o) => '${o.dx},${o.dy}').join(';');
    sink.writeln(
      '${t.id}\t${t.x.toStringAsFixed(5)}\t${t.y.toStringAsFixed(5)}\t${t.diameter.toStringAsFixed(5)}\t$spline',
    );
  }
  await sink.flush();
  await sink.close();
}

/// Logs a single [CircleTrial] to the console in TSV format.
///
/// The output contains a header row followed by one line describing [trial].
void logCircleTrialToTsv(CircleTrial trial) {
  const header = 'id\tx\ty\tdiameter\tspline';
  final spline = trial.spline.map((o) => '${o.dx},${o.dy}').join(';');
  final line =
      '${trial.id}\t${trial.x.toStringAsFixed(5)}\t${trial.y.toStringAsFixed(5)}\t${trial.diameter.toStringAsFixed(5)}\t$spline';
  // Print the header and trial line to the console.
  print(header);
  print(line);
}

/// Logs a single [CircleTrial] to the console as a JSON object.
void logCircleTrialToJson(CircleTrial trial) {
  final json = jsonEncode({
    'id': trial.id,
    'x': trial.x,
    'y': trial.y,
    'diameter': trial.diameter,
    'spline': trial.spline.map((o) => {'dx': o.dx, 'dy': o.dy}).toList(),
  });
  print(json);
}

/// Logs a single [CircleTrial] to the console as Dart code.
///
/// The output is a valid snippet that reconstructs [trial].
void logCircleTrialToDart(CircleTrial trial) {
  final buffer =
      StringBuffer()
        ..writeln('CircleTrial(')
        ..writeln("  id: '${trial.id}',")
        ..writeln('  x: ${trial.x.toStringAsFixed(5)},')
        ..writeln('  y: ${trial.y.toStringAsFixed(5)},')
        ..writeln('  diameter: ${trial.diameter.toStringAsFixed(5)},')
        ..writeln('  spline: [');

  for (final o in trial.spline) {
    buffer.writeln(
      '    Offset(${o.dx.toStringAsFixed(5)}, ${o.dy.toStringAsFixed(5)}),',
    );
  }
  buffer
    ..writeln('  ],')
    ..write(');');

  print(buffer.toString());
}
