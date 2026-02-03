import 'package:flutter/material.dart';

import '../app_state.dart';
import 'training_type_screen.dart';

/// Screen asking the user to rate their perceived exertion on the Borg scale.
class PerceivedExertionScreen extends StatefulWidget {
  const PerceivedExertionScreen({super.key});

  @override
  State<PerceivedExertionScreen> createState() => _PerceivedExertionScreenState();
}

class _PerceivedExertionScreenState extends State<PerceivedExertionScreen> {
  double _rating = 5;

  void _goNext() {
    AppState.perceivedExertion = _rating;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const TrainingTypeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canProceed = true;
    return Scaffold(
      appBar: AppBar(title: const Text('Perceived Exertion')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Rank your current exertion using the Borg 0-10 scale.'),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Image.asset('assets/img/borg.png'),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Borg rating: ${_rating.toStringAsFixed(1)}'),
                const SizedBox(height: 8),
                Slider(
                  value: _rating,
                  min: 0,
                  max: 10,
                  divisions: 20,
                  label: _rating.toStringAsFixed(1),
                  onChanged: (value) => setState(() => _rating = value),
                ),
              ],
            ),
          ),
          const Spacer(),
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

