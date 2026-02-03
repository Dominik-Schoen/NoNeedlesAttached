import 'package:flutter/material.dart';

import '../app_state.dart';
import 'recording_phase_screen.dart';

/// Screen asking what type of training was done before the test.
class TrainingTypeScreen extends StatefulWidget {
  const TrainingTypeScreen({super.key});

  @override
  State<TrainingTypeScreen> createState() => _TrainingTypeScreenState();
}

class _TrainingTypeScreenState extends State<TrainingTypeScreen> {
  final Map<String, bool> _options = {
    'Endurance, Cardio': false,
    'Strength, Power': false,
    'Speed, Agility': false,
    'Skill': false,
    'Flexibility': false,
    'None': false,
  };

  void _toggle(String key, bool? value) {
    setState(() {
      if (key == 'None') {
        if (value == true) {
          _options.updateAll((k, v) => k == 'None');
        } else {
          _options[key] = false;
        }
      } else {
        _options[key] = value ?? false;
        if (value == true) {
          _options['None'] = false;
        }
      }
    });
  }

  void _goNext() {
    AppState.trainingTypes = _options.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RecordingPhaseScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canProceed = _options.values.any((v) => v);
    return Scaffold(
      appBar: AppBar(title: const Text('Training Type')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Select the type(s) of training done before the test.'),
          ),
          Expanded(
            child: ListView(
              children: _options.keys.map((k) {
                return CheckboxListTile(
                  title: Text(k),
                  value: _options[k],
                  onChanged: (v) => _toggle(k, v),
                );
              }).toList(),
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
