import 'package:flutter/material.dart';

import '../app_state.dart';
import 'blood_lactate_screen.dart';

/// Screen asking when the measurement is taken relative to exercise.
class RecordingPhaseScreen extends StatefulWidget {
  const RecordingPhaseScreen({super.key});

  @override
  State<RecordingPhaseScreen> createState() => _RecordingPhaseScreenState();
}

class _RecordingPhaseScreenState extends State<RecordingPhaseScreen> {
  final List<String> _options = const [
    'Before exercise',
    'During exercise',
    'After cooldown',
  ];

  String? _selected;

  void _goNext() {
    if (_selected == null) return;
    AppState.recordingPhase = _selected!;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const BloodLactateScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canProceed = _selected != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Recording Time')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('When is this measurement being taken?'),
          ),
          Expanded(
            child: ListView(
              children: _options
                  .map(
                    (o) => RadioListTile<String>(
                      title: Text(o),
                      value: o,
                      groupValue: _selected,
                      onChanged: (v) => setState(() => _selected = v),
                    ),
                  )
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: canProceed ? _goNext : null,
                    child: const Text('Next'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

