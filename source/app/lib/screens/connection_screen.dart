import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../app_state.dart';
import '../spline_generator.dart';
import '../default_trials.dart';
import 'reaction_touch_screen.dart';
import 'trial_browser_screen.dart';

/// Screen allowing the user to connect to the TCP socket and choose a
/// participant identifier.
class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key});

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  final _hostController = TextEditingController(text: '10.163.255.22');
  final _portController = TextEditingController(text: '33333');
  String _connectionStatus = 'disabled';
  StreamSubscription<String>? _connSub;
  int? _participantId;
  bool _tcpEnabled = false;

  @override
  void initState() {
    super.initState();
    _connSub = AppState.touchStream.connectionStatus.listen((status) {
      if (!_tcpEnabled) return;
      setState(() => _connectionStatus = status);
    });
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (!_tcpEnabled) return;
    final host = _hostController.text;
    final port = int.tryParse(_portController.text) ?? 0;
    await AppState.touchStream.configureServer(
      host,
      port,
      participantId: _participantId,
    );
  }

  Future<void> _goNext() async {
    AppState.participantId = _participantId;
    if (_tcpEnabled) {
      final host = _hostController.text;
      final port = int.tryParse(_portController.text) ?? 0;
      await AppState.touchStream.configureServer(
        host,
        port,
        participantId: _participantId,
      );
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReactionTouchScreen(trials: kDefaultTrials),
      ),
    );
  }

  void _openTrialBrowser() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const TrialBrowserScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final canProceed =
        (_connectionStatus == 'connected' || !_tcpEnabled) &&
        _participantId != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Lactouch')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hostController,
                    decoration: const InputDecoration(labelText: 'Server IP'),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 80,
                  child: TextField(
                    controller: _portController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Port'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _tcpEnabled ? _connect : null,
                  child: const Text('Connect'),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: const Text('Enable TCP connection'),
            value: _tcpEnabled,
            onChanged: (val) {
              setState(() {
                _tcpEnabled = val;
                if (!val) {
                  _connectionStatus = 'disabled';
                } else {
                  _connectionStatus = 'disconnected';
                }
              });
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text('Connection: $_connectionStatus'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButton<int>(
              value: _participantId,
              hint: const Text('Participant ID'),
              isExpanded: true,
              items: [
                for (var i = 1; i <= 10; i++)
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
                  child: FilledButton(
                    onPressed: _openTrialBrowser,
                    child: const Text('Browse Trials'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: canProceed ? () => _goNext() : null,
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
