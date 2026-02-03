import 'package:flutter/services.dart';

/// Wrapper around the native touch stream channels.
class TouchStream {
  static const EventChannel _eventChannel = EventChannel(
    'com.dominikschoen.touch_stream',
  );
  static const MethodChannel _methodChannel = MethodChannel(
    'com.dominikschoen.touch_stream/method',
  );
  static const EventChannel _connectionChannel = EventChannel(
    'com.dominikschoen.touch_stream/connection',
  );

  const TouchStream();

  /// Broadcast stream of raw events from the native side.
  Stream<dynamic> get events => _eventChannel.receiveBroadcastStream();

  /// Stream of connection status updates from the native layer.
  Stream<String> get connectionStatus =>
      _connectionChannel.receiveBroadcastStream().cast<String>();

  /// Begin recording to a file with [fileName]. Optionally include a
  /// [participantId] so that native logging and network messages can tag the
  /// data with the currently active participant.
  Future<String?> startRecording(String fileName, {int? participantId}) {
    return _methodChannel.invokeMethod<String>('startRecording', {
      'fileName': fileName,
      if (participantId != null) 'participantId': participantId,
    });
  }

  /// Stop recording on the native side.
  Future<void> stopRecording() {
    return _methodChannel.invokeMethod('stopRecording');
  }

  /// Returns the most recently assigned swipe id.
  Future<int?> currentSwipeId() {
    return _methodChannel.invokeMethod<int>('currentSwipeId');
  }

  /// Configure the TCP server to receive swipe and recording notifications.
  ///
  /// [host] and [port] identify the server to connect to. Messages will be
  /// sent whenever a swipe starts or ends, and when recording begins or stops.
  /// If [participantId] is provided it will be attached to every TCP package so
  /// the remote receiver knows who generated the events.
  Future<void> configureServer(String host, int port, {int? participantId}) {
    return _methodChannel.invokeMethod('setServer', {
      'host': host,
      'port': port,
      if (participantId != null) 'participantId': participantId,
    });
  }
}
