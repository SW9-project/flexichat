// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';

import 'study_data.dart';

/// The researcher screen shown on launch in study mode. It is its own app, so
/// once the session starts nothing in the chat app leads back to it.
class StudySetupScreen extends StatefulWidget {
  final void Function(StudySet set) onStart;

  const StudySetupScreen({required this.onStart, super.key});

  @override
  State<StudySetupScreen> createState() => _StudySetupScreenState();
}

class _StudySetupScreenState extends State<StudySetupScreen> {
  StudySet _set = StudySet.set1;
  bool _starting = false;

  void _start() {
    if (_starting) return;
    setState(() => _starting = true);
    widget.onStart(_set);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.blueGrey),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.blueGrey,
        brightness: Brightness.dark,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Study setup (researcher)')),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  shrinkWrap: true,
                  children: [
                    Text(
                      'Test set',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<StudySet>(
                      segments: [
                        for (final set in StudySet.values)
                          ButtonSegment(value: set, label: Text(set.label)),
                      ],
                      selected: {_set},
                      onSelectionChanged: _starting
                          ? null
                          : (selection) =>
                                setState(() => _set = selection.single),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Starting a session resets the app first: sent replies, '
                      'drafts, personalization and accessibility settings and '
                      'Assistant history are cleared. To end the session, '
                      'close the app completely and open it again.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _starting ? null : _start,
                      icon: _starting
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.play_arrow),
                      label: const Text('Start session'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
