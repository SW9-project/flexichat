// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/personalization/accessibility_controller.dart';
import 'package:fluffychat/personalization/accessibility_scope.dart';
import 'package:fluffychat/personalization/accessibility_settings.dart';
import 'package:fluffychat/personalization/customization.dart';
import 'package:fluffychat/personalization/simplified_interface.dart';
import 'package:fluffychat/study/study_mode.dart';
import 'package:fluffychat/utils/text_to_speech.dart';
import 'package:fluffychat/widgets/layouts/main_navigation_bar.dart';
import 'package:fluffychat/widgets/theme_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a participant changed in FlexiChat before the switch to Default.
const _stored = <String, Object>{
  'personalization.text_scale': 1.5,
  'personalization.send_button_scale': 1.4,
  'personalization.button_labels': true,
  'personalization.high_contrast': true,
  'personalization.triple_tap_to_read': true,
  'personalization.chat_text_scales': '{"!target:study.local":1.3}',
  'personalization.simplified_interface.enabled': true,
  'chat.fluffy.color_scheme_seed': 0xFF00AA00,
  'chat.fluffy.send_on_enter': false,
  'chat.fluffy.double_tap_to_react': true,
  'chat.fluffy.swipe_to_reply': false,
  'chat.fluffy.autoplay_images': false,
  'theme_mode': 'dark',
  'primary_color': 0xFF00AA00,
};

Widget _app(SharedPreferences prefs, Widget child) => SimplifiedInterfaceScope(
  store: prefs,
  child: AccessibilityScope(
    controller: AccessibilityController(prefs),
    child: MaterialApp(
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: Scaffold(body: child),
    ),
  ),
);

void main() {
  late SharedPreferences prefs;

  /// Starts study mode as the app does, in [mode].
  Future<void> start(StudyUiMode mode) async {
    // AppSettings keeps the first store it gets, so every test uses that one.
    prefs = await AppSettings.init(loadWebConfigFile: false);
    await prefs.clear();
    await prefs.setString(StudyMode.modeKey, mode.id);
    for (final MapEntry(:key, :value) in _stored.entries) {
      switch (value) {
        case final bool value:
          await prefs.setBool(key, value);
        case final int value:
          await prefs.setInt(key, value);
        case final double value:
          await prefs.setDouble(key, value);
        case final String value:
          await prefs.setString(key, value);
      }
    }
    await StudyMode.init();
  }

  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  setUp(() {
    StudyMode.debugReset();
    StudyMode.launch = (_) async {};
  });

  tearDown(StudyMode.debugReset);

  group('Default mode', () {
    testWidgets('hides the Assistant tab and keeps the other three', (
      tester,
    ) async {
      await start(StudyUiMode.defaultMode);
      expect(Customization.enabled, isFalse);
      expect(MainNavigationTab.visible, [
        MainNavigationTab.chats,
        MainNavigationTab.calls,
        MainNavigationTab.settings,
      ]);
      expect(MainNavigationTab.settings.position, 2);
      expect(MainNavigationTab.isRootPath('/rooms/assistant'), isFalse);
      expect(
        MainNavigationTab.fromPath('/rooms/assistant'),
        MainNavigationTab.chats,
      );

      MainNavigationTab? selected;
      await tester.pumpWidget(
        _app(
          prefs,
          MainNavigationBar(
            activeTab: MainNavigationTab.chats,
            onTabSelected: (tab) => selected = tab,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Assistant'), findsNothing);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Calls'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      await tester.tap(find.text('Settings'));
      expect(selected, MainNavigationTab.settings);
    });

    testWidgets('FlexiChat mode shows the Assistant tab', (tester) async {
      await start(StudyUiMode.flexiChat);
      expect(Customization.enabled, isTrue);
      expect(MainNavigationTab.visible, MainNavigationTab.values);
      await tester.pumpWidget(
        _app(
          prefs,
          MainNavigationBar(
            activeTab: MainNavigationTab.chats,
            onTabSelected: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Assistant'), findsOneWidget);
    });

    testWidgets('every size is the default, whatever is stored', (
      tester,
    ) async {
      await start(StudyUiMode.defaultMode);
      late AccessibilitySettings seen;
      late bool simple;
      late SimplifiedInterfaceController? simpleController;
      await tester.pumpWidget(
        _app(
          prefs,
          Builder(
            builder: (context) {
              seen = AccessibilityScope.of(context);
              simple = SimplifiedInterfaceScope.enabledOf(context);
              simpleController = SimplifiedInterfaceScope.maybeOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(seen, AccessibilitySettings.defaults);
      expect(seen.messageScale('!target:study.local'), 1.0);
      expect(seen.buttonLabels, isFalse);
      expect(seen.tripleTapToRead, isFalse);
      expect(simple, isFalse);
      expect(simpleController, isNull);
      expect(TextToSpeech.isSupported, isFalse);

      // The stored settings are untouched.
      final stored = AccessibilitySettings.load(prefs);
      expect(stored, isNot(AccessibilitySettings.defaults));
      expect(stored.textScale, 1.5);
      expect(stored.messageScale('!target:study.local'), isNot(1.0));
      expect(
        prefs.getBool('personalization.simplified_interface.enabled'),
        isTrue,
      );
    });

    testWidgets('the settings the Assistant can change are at stock values', (
      tester,
    ) async {
      await start(StudyUiMode.defaultMode);
      // The tests run on a desktop, where a new install sends on enter and
      // does not react on double tap.
      expect(AppSettings.sendOnEnter.value, isTrue);
      expect(AppSettings.doubleTapToReact.value, isFalse);
      expect(AppSettings.swipeToReply.value, isTrue);
      expect(AppSettings.autoplayImages.value, isTrue);
      expect(
        AppSettings.colorSchemeSeedInt.value,
        AppSettings.colorSchemeSeedInt.defaultValue,
      );

      late ThemeMode themeMode;
      late Color? primaryColor;
      await tester.pumpWidget(
        ThemeBuilder(
          builder: (context, mode, color) {
            themeMode = mode;
            primaryColor = color;
            return const SizedBox();
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(themeMode, ThemeMode.system);
      expect(primaryColor, isNull);

      // Nothing stored was changed.
      for (final MapEntry(:key, :value) in _stored.entries) {
        expect(prefs.get(key), value, reason: key);
      }
    });

    testWidgets('switching back to FlexiChat brings everything back', (
      tester,
    ) async {
      await start(StudyUiMode.defaultMode);
      await StudyMode.selectMode(StudyUiMode.flexiChat);
      expect(Customization.enabled, isTrue);

      late AccessibilitySettings seen;
      late bool simple;
      await tester.pumpWidget(
        _app(
          prefs,
          Builder(
            builder: (context) {
              seen = AccessibilityScope.of(context);
              simple = SimplifiedInterfaceScope.enabledOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(seen.textScale, 1.5);
      expect(seen.highContrast, isTrue);
      expect(seen.messageScale('!target:study.local'), isNot(1.0));
      expect(simple, isTrue);
      expect(AppSettings.sendOnEnter.value, isFalse);
      expect(AppSettings.doubleTapToReact.value, isTrue);
      expect(AppSettings.swipeToReply.value, isFalse);
      expect(AppSettings.autoplayImages.value, isFalse);
      expect(AppSettings.colorSchemeSeedInt.value, 0xFF00AA00);

      late ThemeMode themeMode;
      await tester.pumpWidget(
        ThemeBuilder(
          key: UniqueKey(),
          builder: (context, mode, color) {
            themeMode = mode;
            return const SizedBox();
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(themeMode, ThemeMode.dark);
    });
  });
}
