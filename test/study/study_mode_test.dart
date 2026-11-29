// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/study/study_data.dart';
import 'package:fluffychat/study/study_mode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  group('Study client', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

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
        final client = (await StudyMode.createClients(set: set)).single;
        addTearDown(client.dispose);
        expect(client.isLogged(), isTrue);

        final rooms = client.rooms;
        expect(
          [for (final r in rooms) r.getLocalizedDisplayname()],
          [
            'Mum',
            'Book club',
            name,
            'Peter',
            'Football team',
            "Dr. Jensen's clinic",
          ],
        );
        expect(
          [for (final r in rooms) r.notificationCount],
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

    test('reset clears settings but keeps the study setup', () async {
      SharedPreferences.setMockInitialValues({
        'draft_!target:study.local': 'half a reply',
        'chat.fluffy.font_size_factor': 1.5,
        'personalization.study.condition': 'manual_only',
        'im.fluffychat.store.clients': ['FluffyChat'],
      });
      await StudyMode.reset();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {
        'personalization.study.condition',
        'im.fluffychat.store.clients',
        'chat.fluffy.show_no_google',
      });
      expect(prefs.getBool('chat.fluffy.show_no_google'), isTrue);
    });
  });
}
