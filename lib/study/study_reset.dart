// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/personalization/accessibility_controller.dart';
import 'package:fluffychat/personalization/accessibility_settings.dart';
import 'package:fluffychat/personalization/assistant_tutorial.dart';
import 'package:fluffychat/personalization/customization.dart';
import 'package:fluffychat/personalization/suggestions/suggestion_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the two resets of the dev options screen clear in the stored
/// settings. Each one only removes its own keys. Neither touches the
/// `personalization.study.` keys or the study log.
///
/// What only lives in memory is reset by `StudyMode.restart`: the
/// conversations by a new client, and the Assistant conversation, a pending
/// preview and the undo step by building the app again.
abstract class StudyReset {
  /// FluffyChat keeps the unsent text of a chat under `draft_<roomId>`.
  static const draftPrefix = 'draft_';

  /// Everything of the Simple view: on or off, the quick access chats, its
  /// preferences, the skipped preview and the usage count.
  static const simplifiedInterfacePrefix =
      'personalization.simplified_interface.';

  /// Part of the "Reset conversations".
  static Future<void> clearDrafts(SharedPreferences prefs) async {
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith(draftPrefix)) await prefs.remove(key);
    }
  }

  /// The "Reset FlexiChat UI": the accessibility settings with the per-chat
  /// text sizes, the Simple view, the suggestions that were turned off and
  /// the Assistant tutorial, which runs again on the next visit.
  ///
  /// Also FluffyChat's own settings that the Assistant can change
  /// ([Customization.stockSettings] and the theme), so nothing a participant
  /// asked the Assistant for carries over to the next one.
  ///
  /// [controller] is the running app's controller, when there is one. Its
  /// reset also goes to the study log as a settings change.
  static Future<void> clearFlexiChatUi(
    SharedPreferences prefs, {
    AccessibilityController? controller,
  }) async {
    await controller?.reset();
    // Also without a controller, and it holds the per-chat text sizes.
    await AccessibilitySettings.defaults.save(prefs);
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith(simplifiedInterfacePrefix)) await prefs.remove(key);
    }
    await prefs.remove(SuggestionManager.optOutKey);
    await prefs.remove(assistantTutorialPendingKey);
    await writeStockSettings(prefs);
  }

  /// Puts FluffyChat's own settings that the Assistant can change back to
  /// the values of a new install: theme, app colour, send on enter, swipe to
  /// reply, double-tap to react and autoplay. It overwrites what is stored.
  ///
  /// Part of the "Reset FlexiChat UI", and done once on every switch to
  /// Default mode, where those settings then work as in the regular app.
  static Future<void> writeStockSettings(SharedPreferences prefs) async {
    for (final MapEntry(:key, :value) in Customization.stockSettings.entries) {
      switch (value) {
        case final bool value:
          await prefs.setBool(key, value);
        case final int value:
          await prefs.setInt(key, value);
      }
    }
    await prefs.remove(Customization.themeModeKey);
    await prefs.remove(Customization.primaryColorKey);
  }
}
