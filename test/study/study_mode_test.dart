// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/personalization/accessibility_controller.dart';
import 'package:fluffychat/personalization/accessibility_settings.dart';
import 'package:fluffychat/personalization/assistant_tutorial.dart';
import 'package:fluffychat/personalization/simplified_interface.dart';
import 'package:fluffychat/personalization/study/study_log.dart';
import 'package:fluffychat/personalization/study/study_settings.dart';
import 'package:fluffychat/personalization/suggestions/suggestion_manager.dart';
import 'package:fluffychat/study/study_data.dart';
import 'package:fluffychat/study/study_mode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStorage implements StudyLogStorage {
  final List<String> lines = [];

  @override
  Future<void> append(String line) async => lines.add(line);

  @override
  Future<List<String>> readLines() async => [...lines];

  @override
  Future<void> clear() async => lines.clear();
}

const _others = ['Mum', 'Book club', 'Peter', 'Football team'];
const _clinic = "Dr. Jensen's clinic";

List<String> _names(Client client) => [
  for (final room in client.rooms) room.getLocalizedDisplayname(),
];

/// Every name a participant could find: chats, members and known profiles.
Set<String> _everyName(Client client) => {
  for (final room in client.rooms) ...[
    room.getLocalizedDisplayname(),
    for (final user in room.getParticipants()) user.calcDisplayname(),
    for (final event in (room.states['m.room.member'] ?? const {}).values)
      '${event.content['displayname']}',
  ],
};

/// Settings of every kind, to see which reset clears what.
const _uiKeys = <String, Object>{
  'personalization.text_scale': 1.5,
  'personalization.send_button_scale': 1.3,
  'personalization.high_contrast': true,
  AccessibilitySettings.chatTextKey: '{"$targetRoomId":1.4}',
  SimplifiedInterfaceController.enabledKey: true,
  SimplifiedInterfaceController.quickAccessKey: '{}',
  SimplifiedInterfaceController.preferencesKey: '{"cleanHome":true}',
  SimplifiedInterfaceController.skipPreviewKey: true,
  SimplifiedInterfaceController.usageKey: '{}',
  SuggestionManager.optOutKey: ['larger_text'],
  assistantTutorialPendingKey: false,
};
const _studyKeys = <String, Object>{
  StudyMode.modeKey: 'flexichat',
  StudyMode.setKey: 'set1',
  'personalization.study.condition': 'manual_only',
  'personalization.study.participant': 'P07',
};
const _otherKeys = <String, Object>{
  'draft_$targetRoomId': 'half a reply',
  'draft_!mum:$studyServerName': 'another draft',
  // FluffyChat's own settings that the Assistant can not change.
  'chat.fluffy.hideRedactedEvents': true,
  'chat.fluffy.send_typing_notifications': false,
};

/// FluffyChat's own settings that the Assistant can change, away from the
/// values of a new install. The tests run on a desktop, where a new install
/// sends on enter and does not react on double tap.
const _assistantKeys = <String, Object>{
  'chat.fluffy.color_scheme_seed': 0xFF00AA00,
  'chat.fluffy.send_on_enter': false,
  'chat.fluffy.double_tap_to_react': true,
  'chat.fluffy.swipe_to_reply': false,
  'chat.fluffy.autoplay_images': false,
  'theme_mode': 'dark',
  'primary_color': 0xFF00AA00,
};

void main() {
  group('Study data', () {
    test('only the target chat differs between the sets', () {
      final one = studyChats(StudySet.set1);
      final two = studyChats(StudySet.set2);
      expect(one.length, two.length);
      for (var i = 0; i < one.length; i++) {
        expect(one[i].roomId, two[i].roomId);
        expect(one[i].unread, two[i].unread);
        if (one[i].roomId == targetRoomId) continue;
        expect(one[i].groupName, two[i].groupName);
        expect(
          [for (final p in one[i].members) p.displayName],
          [for (final p in two[i].members) p.displayName],
        );
        expect(
          [for (final m in one[i].messages) (m.text, m.minutesAgo)],
          [for (final m in two[i].messages) (m.text, m.minutesAgo)],
        );
      }
      // Same timing in the target chat, so it sorts to the same place.
      final t1 = one.firstWhere((c) => c.roomId == targetRoomId);
      final t2 = two.firstWhere((c) => c.roomId == targetRoomId);
      expect(
        [for (final m in t1.messages) (m.sender == null, m.minutesAgo)],
        [for (final m in t2.messages) (m.sender == null, m.minutesAgo)],
      );
    });
  });

  group('Study mode', () {
    late MemoryStorage logLines;

    /// Starts study mode as the app does, with [stored] as saved settings.
    Future<Client> start([Map<String, Object> stored = const {}]) async {
      SharedPreferences.setMockInitialValues({
        ...stored,
        'personalization.study.logging': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final settings = StudySettings(prefs);
      StudySettings.instance = settings;
      StudyLog.instance = StudyLog(settings: settings, storage: logLines);
      await StudyMode.init();
      return (await StudyMode.createClients()).single;
    }

    setUp(() {
      logLines = MemoryStorage();
      StudyMode.debugReset();
      // The tests have no app to build again.
      StudyMode.launch = (_) async {};
    });

    tearDown(() async {
      for (final client in StudyMode.clients) {
        await client.dispose();
      }
      StudyLog.instance = null;
    });

    test(
      'starts with FlexiChat and Set 1, and never warns about push',
      () async {
        await start();
        expect(StudyMode.mode, StudyUiMode.flexiChat);
        expect(StudyMode.set, StudySet.set1);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('chat.fluffy.show_no_google'), isTrue);
      },
    );

    test('starts with the mode and set chosen last', () async {
      final client = await start({
        StudyMode.modeKey: 'default',
        StudyMode.setKey: 'set2',
      });
      expect(StudyMode.mode, StudyUiMode.defaultMode);
      expect(StudyMode.set, StudySet.set2);
      expect(_names(client)[2], 'Carlos');
    });

    for (final (set, name, latest) in [
      (
        StudySet.set1,
        'Anna',
        'Hi! Are we still meeting tomorrow at 15:30 at the library?',
      ),
      (
        StudySet.set2,
        'Carlos',
        'The appointment has moved to Friday at 11:00 at the café.',
      ),
    ]) {
      test('${set.name}: chat list, target, reply and read', () async {
        final client = await start({StudyMode.setKey: set.id});
        expect(client.isLogged(), isTrue);

        expect(_names(client), [
          _others[0],
          _others[1],
          name,
          _others[2],
          _others[3],
          _clinic,
        ]);
        expect(
          [for (final r in client.rooms) r.notificationCount],
          [0, 2, 1, 0, 0, 0],
        );

        final target = client.getRoomById(targetRoomId)!;
        expect(target.isDirectChat, isTrue);
        // Unencrypted, or FluffyChat would hide the composer: the other
        // people have no devices.
        expect(target.encrypted, isFalse);
        expect(target.lastEvent?.body, latest);
        expect(target.canSendDefaultMessages, isTrue);

        final timeline = await target.getTimeline();
        expect(timeline.events.length, greaterThanOrEqualTo(4));

        await target.sendTextEvent('Yes, see you there!');
        await Future.delayed(const Duration(milliseconds: 300));
        expect(target.lastEvent?.body, 'Yes, see you there!');
        expect(target.lastEvent?.status, EventStatus.synced);
        expect(target.lastEvent?.senderId, studyUserId);

        await target.setReadMarker(target.lastEvent!.eventId);
        await Future.delayed(const Duration(milliseconds: 100));
        expect(target.notificationCount, 0);
        timeline.cancelSubscriptions();
      });
    }

    test('searching the server finds nobody', () async {
      final client = await start();
      expect((await client.searchUserDirectory('Carlos')).results, isEmpty);
      expect((await client.searchUserDirectory('a')).results, isEmpty);
      expect((await client.queryPublicRooms()).chunk, isEmpty);
    });

    test(
      'switching the set leaves one target, third, from the start',
      () async {
        final first = await start({'draft_$targetRoomId': 'half a reply'});
        final target = first.getRoomById(targetRoomId)!;
        await target.sendTextEvent('A reply to Anna');
        await Future.delayed(const Duration(milliseconds: 300));
        expect(_names(first).first, 'Anna');

        final before = DateTime.now();
        await StudyMode.selectSet(StudySet.set2);
        final client = StudyMode.clients.single;
        expect(client, isNot(same(first)));
        expect(StudyMode.set, StudySet.set2);

        // Position 3 with one unread message, the others as before.
        expect(_names(client), [
          _others[0],
          _others[1],
          'Carlos',
          _others[2],
          _others[3],
          _clinic,
        ]);
        expect(
          [for (final r in client.rooms) r.notificationCount],
          [0, 2, 1, 0, 0, 0],
        );

        // Anna is nowhere: no chat, no member, no profile, no search result.
        expect(_everyName(client), isNot(contains('Anna')));
        expect(client.rooms.where((r) => r.id == targetRoomId), hasLength(1));
        expect(
          client.getRoomById(targetRoomId)!.getParticipants().map((u) => u.id),
          isNot(contains('@anna:$studyServerName')),
        );
        expect((await client.searchUserDirectory('Anna')).results, isEmpty);
        expect(
          (await client.getProfileFromUserId(
            '@anna:$studyServerName',
          )).displayName,
          isNot('Anna'),
        );

        // From its starting state, with times relative to now.
        final room = client.getRoomById(targetRoomId)!;
        final timeline = await room.getTimeline();
        expect(
          timeline.events.map((e) => e.body),
          isNot(contains('A reply to Anna')),
        );
        expect(
          room.lastEvent?.body,
          'The appointment has moved to Friday at 11:00 at the café.',
        );
        final age = before.difference(room.lastEvent!.originServerTs);
        expect(age.inSeconds.abs(), inInclusiveRange(15 * 60 - 5, 15 * 60 + 5));
        timeline.cancelSubscriptions();

        // The draft was for the same room ID, so it must not carry over.
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('draft_$targetRoomId'), isNull);
        // The choice survives a restart of the app.
        expect(prefs.getString(StudyMode.setKey), 'set2');
        await StudyLog.instance.flushed;
        expect(logLines.lines.join(), contains('"type":"study_set_changed"'));
      },
    );

    test(
      'switching the mode keeps conversations and accessibility settings',
      () async {
        final client = await start({
          ..._uiKeys,
          ..._otherKeys,
          ..._assistantKeys,
        });
        await StudyMode.selectMode(StudyUiMode.defaultMode);
        expect(StudyMode.mode, StudyUiMode.defaultMode);
        expect(StudyMode.clients.single, same(client));
        final prefs = await SharedPreferences.getInstance();
        // Everything stays stored, the accessibility settings too.
        for (final MapEntry(:key, :value) in {
          ..._uiKeys,
          ..._otherKeys,
        }.entries) {
          expect(prefs.get(key), value, reason: key);
        }
        // Except the six settings the Assistant can change: the switch to
        // Default writes their stock values.
        expect(prefs.getInt('chat.fluffy.color_scheme_seed'), 0xFF3390EC);
        expect(prefs.getBool('chat.fluffy.send_on_enter'), isTrue);
        expect(prefs.getBool('chat.fluffy.double_tap_to_react'), isFalse);
        expect(prefs.getBool('chat.fluffy.swipe_to_reply'), isTrue);
        expect(prefs.getBool('chat.fluffy.autoplay_images'), isTrue);
        expect(prefs.containsKey('theme_mode'), isFalse);
        expect(prefs.containsKey('primary_color'), isFalse);
        expect(prefs.getString(StudyMode.modeKey), 'default');

        // The switch back to FlexiChat writes nothing.
        await prefs.setString('theme_mode', 'light');
        await StudyMode.selectMode(StudyUiMode.flexiChat);
        expect(prefs.getString('theme_mode'), 'light');
        expect(prefs.get('personalization.text_scale'), 1.5);
        await StudyLog.instance.flushed;
        expect(logLines.lines.join(), contains('"type":"study_mode_changed"'));
      },
    );

    test('Reset conversations only resets the conversations', () async {
      final first = await start({
        ..._uiKeys,
        ..._studyKeys,
        ..._otherKeys,
        ..._assistantKeys,
      });
      final target = first.getRoomById(targetRoomId)!;
      await target.sendTextEvent('A reply');
      await Future.delayed(const Duration(milliseconds: 300));
      await target.setReadMarker(target.lastEvent!.eventId);
      await Future.delayed(const Duration(milliseconds: 100));
      expect(_names(first).first, 'Anna');
      expect(target.notificationCount, 0);

      await StudyMode.resetConversations();
      final client = StudyMode.clients.single;
      expect(client, isNot(same(first)));

      // Replies, badges and order are back.
      expect(_names(client)[2], 'Anna');
      expect(
        [for (final r in client.rooms) r.notificationCount],
        [0, 2, 1, 0, 0, 0],
      );
      final timeline = await client.getRoomById(targetRoomId)!.getTimeline();
      expect(timeline.events.map((e) => e.body), isNot(contains('A reply')));
      timeline.cancelSubscriptions();

      // Drafts are gone, every setting is as it was.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().where((k) => k.startsWith('draft_')), isEmpty);
      for (final MapEntry(:key, :value) in {
        ..._uiKeys,
        ..._studyKeys,
        ..._assistantKeys,
        'chat.fluffy.hideRedactedEvents': true,
        'chat.fluffy.send_typing_notifications': false,
      }.entries) {
        expect(prefs.get(key), value, reason: key);
      }
      await StudyLog.instance.flushed;
      expect(logLines.lines.last, contains('"type":"study_reset"'));
      expect(logLines.lines.last, contains('"scope":"conversations"'));
    });

    test('Reset FlexiChat UI only resets what FlexiChat adds', () async {
      final client = await start({
        ..._uiKeys,
        ..._studyKeys,
        ..._otherKeys,
        ..._assistantKeys,
      });
      final target = client.getRoomById(targetRoomId)!;
      await target.sendTextEvent('A reply');
      await Future.delayed(const Duration(milliseconds: 300));
      final prefs = await SharedPreferences.getInstance();
      final controller = AccessibilityController(prefs);
      expect(controller.settings, isNot(AccessibilitySettings.defaults));

      await StudyMode.resetFlexiChatUi(controller: controller);

      // The accessibility settings, with the per-chat text sizes.
      expect(controller.settings, AccessibilitySettings.defaults);
      expect(AccessibilitySettings.load(prefs), AccessibilitySettings.defaults);
      expect(prefs.getString(AccessibilitySettings.chatTextKey), '{}');
      // Simple view, suggestion opt-outs and the tutorial.
      expect(
        prefs.getKeys().where(
          (k) => k.startsWith('personalization.simplified_interface.'),
        ),
        isEmpty,
      );
      expect(prefs.containsKey(SuggestionManager.optOutKey), isFalse);
      expect(prefs.containsKey(assistantTutorialPendingKey), isFalse);
      // FluffyChat's own settings that the Assistant can change are as on a
      // new install: nothing carries over to the next participant.
      expect(prefs.getInt('chat.fluffy.color_scheme_seed'), 0xFF3390EC);
      expect(prefs.getBool('chat.fluffy.send_on_enter'), isTrue);
      expect(prefs.getBool('chat.fluffy.double_tap_to_react'), isFalse);
      expect(prefs.getBool('chat.fluffy.swipe_to_reply'), isTrue);
      expect(prefs.getBool('chat.fluffy.autoplay_images'), isTrue);
      expect(prefs.containsKey('theme_mode'), isFalse);
      expect(prefs.containsKey('primary_color'), isFalse);

      // The conversations are untouched: same client, the reply is there.
      expect(StudyMode.clients.single, same(client));
      expect(target.lastEvent?.body, 'A reply');
      // So are the drafts, the study setup and FluffyChat's other settings.
      for (final MapEntry(:key, :value) in {
        ..._studyKeys,
        ..._otherKeys,
      }.entries) {
        expect(prefs.get(key), value, reason: key);
      }
      await StudyLog.instance.flushed;
      expect(logLines.lines.last, contains('"scope":"flexichat_ui"'));
      controller.dispose();
    });

    test('Reset FlexiChat UI works without a running controller', () async {
      await start({..._uiKeys, ..._studyKeys});
      await StudyMode.resetFlexiChatUi();
      final prefs = await SharedPreferences.getInstance();
      expect(AccessibilitySettings.load(prefs), AccessibilitySettings.defaults);
      expect(prefs.getString(StudyMode.setKey), 'set1');
      expect(prefs.getString('personalization.study.participant'), 'P07');
    });
  });
}
