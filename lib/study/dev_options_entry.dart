// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'dev_options_screen.dart';
import 'study_mode.dart';

/// The hidden way into the dev options: tap [child], the logo in the About
/// dialog, [taps] times in a row. A pause longer than [maxGap] starts the
/// count again.
///
/// Nothing shows that taps are counted: no ripple, counter, toast or
/// vibration. Outside study mode this is just [child].
class DevOptionsEntry extends StatefulWidget {
  static const taps = 20;
  static const maxGap = Duration(milliseconds: 500);

  final Widget child;

  const DevOptionsEntry({required this.child, super.key});

  @override
  State<DevOptionsEntry> createState() => _DevOptionsEntryState();
}

class _DevOptionsEntryState extends State<DevOptionsEntry> {
  int _count = 0;
  Timer? _gap;

  void _onTap() {
    _gap?.cancel();
    _count++;
    if (_count < DevOptionsEntry.taps) {
      // One tick over the limit, so a gap of exactly maxGap still counts.
      _gap = Timer(
        DevOptionsEntry.maxGap + const Duration(milliseconds: 1),
        () => _count = 0,
      );
      return;
    }
    _count = 0;
    // Closes the About dialog and shows the dev options in its place.
    Navigator.of(context, rootNavigator: true).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const DevOptionsScreen()),
    );
  }

  @override
  void dispose() {
    _gap?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!StudyMode.enabled) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _onTap,
      child: widget.child,
    );
  }
}
