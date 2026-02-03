
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

import '../app_state.dart';

/// Screen with a blank canvas and recording controls.
class RecordingScreen extends StatefulWidget {
  const RecordingScreen({super.key});

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> {
  bool _recording = false;
  String? _currentPath;
  StreamSubscription<dynamic>? _eventSub;

  @override
  void initState() {
    super.initState();
    _eventSub = AppState.touchStream.events.listen((event) {
      final id = AppState.participantId;
      debugPrint('participant $id: $event');
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (_recording) {
      await AppState.touchStream.stopRecording();
      setState(() => _recording = false);
      if (!mounted) return;
      if (_currentPath != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Saved $_currentPath')));
      }
    } else {
      final rand = Random().nextInt(1 << 32);
      final ts = DateTime.now().toIso8601String().replaceAll(':', '-');
      final fileName = '${rand}_$ts.tsv';
      final path = await AppState.touchStream
          .startRecording(fileName, participantId: AppState.participantId);
      setState(() {
        _recording = true;
        _currentPath = path;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lactouch')),
      body: Column(
        children: [
          Expanded(
            child: Container(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceVariant
                  .withOpacity(0.3),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _toggleRecording,
                  icon: Icon(
                    _recording ? Icons.stop : Icons.fiber_manual_record,
                  ),
                  label: Text(
                    _recording ? 'Stop & Save TSV' : 'Start recording',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
