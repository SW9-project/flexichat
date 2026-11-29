// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:matrix/matrix.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'study_api.dart';
import 'study_data.dart';
import 'study_setup_screen.dart';

/// Study mode: the app shows a fixed set of conversations and talks to no
/// server. Turn it on with `--dart-define=STUDY_MODE=true`.
///
/// The app calls this class in two places in `main.dart`:
///
/// ```dart
/// if (StudyMode.enabled) await StudyMode.runSetup();
/// final clients = StudyMode.enabled
///     ? await StudyMode.createClients()
///     : await ClientManager.getClients(store: store);
/// ```
abstract class StudyMode {
  static const enabled = bool.fromEnvironment('STUDY_MODE');

  /// Settings that survive a reset: the researcher's own study setup and
  /// which accounts exist on the device.
  static const _keptPrefixes = [
    'personalization.study.',
    'im.fluffychat.store.clients',
  ];

  /// FluffyChat's "Do not show again" for the "Push notifications not
  /// available" dialog.
  static const _showNoGoogle = 'chat.fluffy.show_no_google';

  static StudySet? _set;

  /// The set chosen on the researcher screen.
  static StudySet get set => _set ?? StudySet.set1;

  /// Shows the researcher screen and waits for "Start session". Then it resets
  /// the app to its starting state, before the app reads any setting.
  static Future<void> runSetup() async {
    final chosen = Completer<StudySet>();
    runApp(StudySetupScreen(onStart: chosen.complete));
    _set = await chosen.future;
    await reset();
  }

  /// Brings the app back to the starting state: removes drafts,
  /// personalization and accessibility settings and every other saved
  /// preference. Sent replies and Assistant history only live in memory, so a
  /// new session never sees them.
  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().toList()) {
      if (_keptPrefixes.any(key.startsWith)) continue;
      await prefs.remove(key);
    }
    // There is no push server in study mode, so never warn about push.
    await prefs.setBool(_showNoGoogle, true);
    Logs().i('[Study] Reset done, starting ${set.name}');
  }

  /// One logged-in client on the in-memory study server, showing [set] or the
  /// set chosen on the researcher screen.
  static Future<List<Client>> createClients({StudySet? set}) async {
    final api = StudyApi(set ?? StudyMode.set);
    final client = Client(
      'study',
      httpClient: api,
      database: await _inMemoryDatabase(),
      logLevel: kReleaseMode ? Level.warning : Level.info,
    );
    api.attach(client);
    await client.init(
      newToken: 'study',
      newHomeserver: Uri.parse(studyHomeserver),
      newUserID: studyUserId,
      newDeviceName: 'Study',
      newDeviceID: 'STUDY',
    );
    return [client];
  }

  static Future<DatabaseApi> _inMemoryDatabase() async {
    final name = 'study_${DateTime.now().millisecondsSinceEpoch}';
    if (kIsWeb) return MatrixSdkDatabase.init(name);
    final factory = createDatabaseFactoryFfi();
    return MatrixSdkDatabase.init(
      name,
      database: await factory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      ),
      sqfliteFactory: factory,
    );
  }
}
