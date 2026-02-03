import 'package:flutter/material.dart';
import 'package:lactouch/screens/trial_browser_screen.dart';

import '../app_state.dart';
import '../default_trials.dart';
import 'perceived_exertion_screen.dart';
import 'reaction_touch_screen.dart';

/// First screen in the user study flow where a participant ID is selected.
class ParticipantScreen extends StatefulWidget {
  const ParticipantScreen({super.key});

  @override
  State<ParticipantScreen> createState() => _ParticipantScreenState();
}

class _ParticipantScreenState extends State<ParticipantScreen> {
  int? _participantId;

  void _goNext() {
    AppState.participantId = _participantId;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PerceivedExertionScreen()));
  }

  void _startTraining() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => const ReactionTouchScreen(
              trials: kDefaultTrials,
              training: true,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canProceed = _participantId != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Participant')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButton<int>(
              value: _participantId,
              hint: const Text('Participant ID'),
              isExpanded: true,
              items: [
                for (var i = 1; i <= 20; i++)
                  DropdownMenuItem(value: i, child: Text(i.toString())),
              ],
              onChanged: (value) => setState(() => _participantId = value),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _startTraining,
                    child: const Text('Training'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => const TrialBrowserScreen(),
                        ),
                      );
                    },
                    child: const Text('Explorer'),
                  ),
                ),
                const SizedBox(width: 12),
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
