import 'package:flutter/material.dart';
import 'package:lactouch/screens/trial_browser_screen.dart';

import 'screens/participant_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LactouchApp());
}

/// Root application widget.
class LactouchApp extends StatelessWidget {
  const LactouchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Force Recorder',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
      home: const ParticipantScreen(),
    );
  }
}
