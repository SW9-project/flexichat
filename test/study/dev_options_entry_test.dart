// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

// The hidden entry only exists in a study build. Run this file both ways:
//
//   flutter test test/study
//   flutter test test/study --dart-define=STUDY_MODE=true

import 'package:fluffychat/personalization/study/study_log.dart';
import 'package:fluffychat/personalization/study/study_settings.dart';
import 'package:fluffychat/study/dev_options_entry.dart';
import 'package:fluffychat/study/dev_options_screen.dart';
import 'package:fluffychat/study/study_mode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _logo = Key('logo');

Future<void> _pumpDialog(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showAboutDialog(
            context: context,
            applicationIcon: const DevOptionsEntry(
              child: SizedBox.square(key: _logo, dimension: 64),
            ),
          ),
          child: const Text('About'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('About'));
  await tester.pumpAndSettle();
}

/// Taps the logo [times] times, [gap] apart.
Future<void> _tap(WidgetTester tester, int times, Duration gap) async {
  for (var i = 0; i < times; i++) {
    await tester.tap(find.byKey(_logo), warnIfMissed: false);
    await tester.pump(gap);
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final settings = StudySettings(await SharedPreferences.getInstance());
    StudySettings.instance = settings;
    StudyLog.instance = null;
  });

  testWidgets('20 quick taps on the About logo open the dev options', (
    tester,
  ) async {
    await _pumpDialog(tester);
    await _tap(tester, 19, const Duration(milliseconds: 400));
    expect(find.byType(DevOptionsScreen), findsNothing);
    await _tap(tester, 1, const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(DevOptionsScreen), findsOneWidget);
    // The About dialog is gone.
    expect(find.byKey(_logo), findsNothing);
  }, skip: !StudyMode.enabled);

  testWidgets('a gap of exactly 500 ms still counts', (tester) async {
    await _pumpDialog(tester);
    await _tap(tester, 20, DevOptionsEntry.maxGap);
    await tester.pumpAndSettle();
    expect(find.byType(DevOptionsScreen), findsOneWidget);
  }, skip: !StudyMode.enabled);

  testWidgets('a longer gap starts the count again', (tester) async {
    await _pumpDialog(tester);
    await _tap(tester, 19, const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    await _tap(tester, 19, const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.byType(DevOptionsScreen), findsNothing);
    await _tap(tester, 1, const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.byType(DevOptionsScreen), findsOneWidget);
  }, skip: !StudyMode.enabled);

  testWidgets('tapping shows nothing', (tester) async {
    await _pumpDialog(tester);
    final before = tester.allWidgets.length;
    await _tap(tester, 10, const Duration(milliseconds: 100));
    expect(tester.allWidgets.length, before);
    expect(find.byType(SnackBar), findsNothing);
  }, skip: !StudyMode.enabled);

  testWidgets('outside study mode the logo does nothing', (tester) async {
    await _pumpDialog(tester);
    expect(
      find.descendant(
        of: find.byType(DevOptionsEntry),
        matching: find.byType(GestureDetector),
      ),
      findsNothing,
    );
    await _tap(tester, 25, const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.byType(DevOptionsScreen), findsNothing);
  }, skip: StudyMode.enabled);
}
