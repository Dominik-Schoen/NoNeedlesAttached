import 'package:flutter/material.dart';

import '../app_state.dart';
import '../default_trials.dart';
import 'reaction_touch_screen.dart';

/// Screen prompting the user to take a blood lactate test and enter the result.
class BloodLactateScreen extends StatefulWidget {
  const BloodLactateScreen({super.key});

  @override
  State<BloodLactateScreen> createState() => _BloodLactateScreenState();
}

class _BloodLactateScreenState extends State<BloodLactateScreen> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirmAndStart(BuildContext context) async {
    final raw = _controller.text.trim().replaceAll(',', '.');
    final value = double.tryParse(raw);
    if (value == null) {
      setState(() => _errorText = 'Please enter a valid number.');
      return;
    }
    AppState.bloodLactate = value;
    setState(() => _errorText = null);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Are you sure?'),
        content: const Text('Have you taken the blood lactate test?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReactionTouchScreen(trials: kDefaultTrials),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Blood Lactate Test')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Please take the blood lactate test now and enter the value.'),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Blood lactate (mmol/L)',
                errorText: _errorText,
              ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => _confirmAndStart(context),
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
