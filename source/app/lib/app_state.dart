import 'touch_stream.dart';

/// Simple global state for sharing app-wide values.
class AppState {
  /// Selected participant identifier.
  static int? participantId;

  /// Latest perceived exertion rating on the Borg scale.
  static double? perceivedExertion;

  /// Recorded blood lactate concentration before the test.
  static double? bloodLactate;

  /// Selected training categories before the test.
  static List<String> trainingTypes = [];

  /// When the measurement was taken relative to exercise.
  static String? recordingPhase;

  /// Shared [TouchStream] instance used across screens.
  static final TouchStream touchStream = const TouchStream();
}
