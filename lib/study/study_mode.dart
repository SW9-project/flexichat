// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:fluffychat/main.dart' show startGui;
import 'package:fluffychat/personalization/accessibility_controller.dart';
import 'package:fluffychat/personalization/customization.dart';
import 'package:fluffychat/personalization/study/study_events.dart';
import 'package:fluffychat/personalization/study/study_log.dart';
import 'package:fluffychat/widgets/fluffy_chat_app.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:matrix/matrix.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'study_api.dart';
import 'study_data.dart';
import 'study_reset.dart';

/// Which app the participant uses in a study build.
enum StudyUiMode {
  /// FlexiChat with its customization features.
  flexiChat('flexichat', 'FlexiChat'),

  /// FlexiChat without customization features (see [Customization]). It is
  /// not stock FluffyChat: the fork's own design stays.
  defaultMode('default', 'Default');

  /// The value saved in the settings and written to the study log.
  final String id;
  final String label;

  const StudyUiMode(this.id, this.label);

  static StudyUiMode fromId(String? id) =>
      values.firstWhere((m) => m.id == id, orElse: () => flexiChat);
}

/// Study mode: the app shows a fixed set of conversations and talks to no
/// server. Turn it on with `--dart-define=STUDY_MODE=true`.
///
/// The app starts on the chat list, with the mode and set that were chosen
/// last. The researcher changes them on the hidden dev options screen
/// (`dev_options_screen.dart`).
abstract class StudyMode {
  static const enabled = bool.fromEnvironment('STUDY_MODE');

  /// Under `personalization.study.`, with the other study switches, so no
  /// reset clears them.
  static const modeKey = 'personalization.study.mode';
  static const setKey = 'personalization.study.set';

  /// FluffyChat's "Do not show again" for the "Push notifications not
  /// available" dialog. There is no push server in study mode.
  static const _showNoGoogle = 'chat.fluffy.show_no_google';

  static StudyUiMode _mode = StudyUiMode.flexiChat;
  static StudySet _set = StudySet.set1;
  static List<Client> _clients = const [];
  static StudyApi? _api;
  static int _generation = 0;

  static StudyUiMode get mode => _mode;

  static StudySet get set => _set;

  /// The client of the running session.
  static List<Client> get clients => _clients;

  /// The key of the app's root widget. It changes on every [restart], so the
  /// whole app is built again. Null outside study mode.
  static Key? get appKey => enabled ? ValueKey<int>(_generation) : null;

  /// Reads the mode and the set that were chosen last. Runs before the app
  /// reads any setting.
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _mode = StudyUiMode.fromId(prefs.getString(modeKey));
    _set = StudySet.fromId(prefs.getString(setKey));
    Customization.enabled = _mode == StudyUiMode.flexiChat;
    await prefs.setBool(_showNoGoogle, true);
  }

  /// One logged-in client on a new in-memory study server that serves the
  /// chosen set from its starting state.
  static Future<List<Client>> createClients() async {
    final api = StudyApi(_set);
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
    _api = api;
    return _clients = [client];
  }

  /// Switches between FlexiChat and Default mode. The conversations and the
  /// stored accessibility settings stay as they are.
  ///
  /// The switch to Default writes the stock values to the settings the
  /// Assistant can change, once ([StudyReset.writeStockSettings]). After
  /// that the participant can change them as in the regular app.
  static Future<void> selectMode(StudyUiMode mode) async {
    if (mode == _mode) return;
    final prefs = await SharedPreferences.getInstance();
    StudyLog.instance.record(StudySetupChanged('mode', _mode.id, mode.id));
    await prefs.setString(modeKey, mode.id);
    if (mode == StudyUiMode.defaultMode) {
      await StudyReset.writeStockSettings(prefs);
    }
    _mode = mode;
    Customization.enabled = mode == StudyUiMode.flexiChat;
    await restart(newConversations: false);
  }

  /// Switches to the other set of conversations, from its starting state.
  /// The other set's target chat no longer exists anywhere.
  static Future<void> selectSet(StudySet set) async {
    if (set == _set) return;
    final prefs = await SharedPreferences.getInstance();
    StudyLog.instance.record(StudySetupChanged('set', _set.id, set.id));
    await prefs.setString(setKey, set.id);
    _set = set;
    await StudyReset.clearDrafts(prefs);
    await restart(newConversations: true);
  }

  /// Puts the chosen set back in its starting state: sent replies, drafts,
  /// unread badges and the chat order. No setting of the app changes.
  static Future<void> resetConversations() async {
    final prefs = await SharedPreferences.getInstance();
    StudyLog.instance.record(
      StudyResetDone('conversations', mode: _mode.id, set: _set.id),
    );
    await StudyReset.clearDrafts(prefs);
    await restart(newConversations: true);
  }

  /// Puts everything FlexiChat adds back to how a new install has it. The
  /// conversations stay as they are.
  ///
  /// [controller] is the running app's accessibility controller, when there
  /// is one.
  static Future<void> resetFlexiChatUi({
    AccessibilityController? controller,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    StudyLog.instance.record(
      StudyResetDone('flexichat_ui', mode: _mode.id, set: _set.id),
    );
    await StudyReset.clearFlexiChatUi(prefs, controller: controller);
    await restart(newConversations: false);
  }

  /// Only for tests: shows the app in place of [startGui].
  @visibleForTesting
  static Future<void> Function(List<Client> clients)? launch;

  /// Builds the whole app again, on the chat list, without closing it. With
  /// [newConversations] it runs on a new client, so the conversations are
  /// back in their starting state.
  static Future<void> restart({required bool newConversations}) async {
    final oldClients = _clients;
    final oldApi = _api;
    final clients = newConversations ? await createClients() : oldClients;
    _generation++;
    if (launch case final launch?) {
      await launch(clients);
    } else {
      FluffyChatApp.router.go('/rooms');
      final prefs = await SharedPreferences.getInstance();
      await startGui(clients, prefs);
      // The old app is gone after the next frame. Only then close its client.
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!newConversations) return;
    oldApi?.detach();
    for (final client in oldClients) {
      try {
        await client.dispose();
      } catch (e, s) {
        Logs().w('[Study] Unable to dispose the old client', e, s);
      }
    }
  }

  static Future<DatabaseApi> _inMemoryDatabase() async {
    final name = 'study_${DateTime.now().microsecondsSinceEpoch}';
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

  /// Only for tests: back to the state before [init].
  @visibleForTesting
  static void debugReset() {
    _mode = StudyUiMode.flexiChat;
    Customization.enabled = true;
    _set = StudySet.set1;
    _clients = const [];
    _api = null;
    _generation = 0;
    launch = null;
  }
}
