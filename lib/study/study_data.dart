// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

/// The hardcoded conversations for the user study.
///
/// Every chat except the target is the same in both sets: names, messages,
/// order and unread badges. The target chat is third from the top in both sets
/// and has one unread message. Only its name and messages differ.
library;

/// Which version of the study data the participant sees.
enum StudySet {
  set1('Set 1 (Anna)'),
  set2('Set 2 (Carlos)');

  final String label;

  const StudySet(this.label);

  /// The value saved in the settings and written to the study log.
  String get id => name;

  static StudySet fromId(String? id) =>
      values.firstWhere((s) => s.id == id, orElse: () => set1);
}

/// The study runs on a homeserver that does not exist. Nothing is sent.
const studyServerName = 'study.local';
const studyHomeserver = 'https://study.invalid';
const studyUserId = '@participant:$studyServerName';
const studyUserDisplayName = 'Alex';

/// The room ID of the target chat. It is the same in both sets.
const targetRoomId = '!target:$studyServerName';

class StudyPerson {
  final String userId;
  final String displayName;

  const StudyPerson(String localpart, this.displayName)
    : userId = '@$localpart:$studyServerName';
}

class StudyMessage {
  /// null means the participant sent it.
  final StudyPerson? sender;
  final String text;

  /// How many minutes before the start of the session the message was sent.
  final int minutesAgo;

  const StudyMessage(this.sender, this.text, this.minutesAgo);
}

class StudyChat {
  final String roomId;

  /// Only set for group chats. Direct chats are named after the other person.
  final String? groupName;
  final List<StudyPerson> members;
  final List<StudyMessage> messages;
  final int unread;

  const StudyChat({
    required this.roomId,
    this.groupName,
    required this.members,
    required this.messages,
    this.unread = 0,
  });

  bool get isDirect => groupName == null;
}

const _mum = StudyPerson('mum', 'Mum');
const _lisa = StudyPerson('lisa', 'Lisa');
const _omar = StudyPerson('omar', 'Omar');
const _peter = StudyPerson('peter', 'Peter');
const _mike = StudyPerson('mike', 'Coach Mike');
const _jonas = StudyPerson('jonas', 'Jonas');
const _clinic = StudyPerson('clinic', "Dr. Jensen's clinic");
const _anna = StudyPerson('anna', 'Anna');
const _carlos = StudyPerson('carlos', 'Carlos');

// In minutes, so the message list can stay const.
const _min = 1;
const _hour = 60 * _min;
const _day = 24 * _hour;

/// Position 1 to 6 in the chat list, newest first. The target is position 3.
List<StudyChat> studyChats(StudySet set) => [
  const StudyChat(
    roomId: '!mum:$studyServerName',
    members: [_mum],
    messages: [
      StudyMessage(null, 'I am on the train now.', _hour * 2),
      StudyMessage(_mum, 'Did you get home okay?', _min * 5),
    ],
  ),
  const StudyChat(
    roomId: '!bookclub:$studyServerName',
    groupName: 'Book club',
    members: [_lisa, _omar],
    unread: 2,
    messages: [
      StudyMessage(_omar, 'I loved the ending of this one.', _day),
      StudyMessage(_lisa, 'Same here! What should we read next?', _min * 12),
      StudyMessage(_lisa, 'Next book is on the shared list.', _min * 10),
    ],
  ),
  switch (set) {
    StudySet.set1 => const StudyChat(
      roomId: targetRoomId,
      members: [_anna],
      unread: 1,
      messages: [
        StudyMessage(
          _anna,
          'Hey! Do you have time to study together this week?',
          _day * 2 + _hour * 3,
        ),
        StudyMessage(
          null,
          'Yes, that would be great. When suits you?',
          _day * 2 + _hour * 2,
        ),
        StudyMessage(
          _anna,
          'I will check when the library is open and get back to you.',
          _day * 2 + _hour,
        ),
        StudyMessage(
          _anna,
          'Hi! Are we still meeting tomorrow at 15:30 at the library?',
          _min * 15,
        ),
      ],
    ),
    StudySet.set2 => const StudyChat(
      roomId: targetRoomId,
      members: [_carlos],
      unread: 1,
      messages: [
        StudyMessage(
          _carlos,
          'Hi! Did you get the letter about your appointment?',
          _day * 2 + _hour * 3,
        ),
        StudyMessage(
          null,
          'Yes, thanks. I have it here on the table.',
          _day * 2 + _hour * 2,
        ),
        StudyMessage(
          _carlos,
          'I will call them to check the time and get back to you.',
          _day * 2 + _hour,
        ),
        StudyMessage(
          _carlos,
          'The appointment has moved to Friday at 11:00 at the café.',
          _min * 15,
        ),
      ],
    ),
  },
  const StudyChat(
    roomId: '!peter:$studyServerName',
    members: [_peter],
    messages: [
      StudyMessage(null, 'It was really nice to see you.', _hour * 4),
      StudyMessage(_peter, 'Thanks for yesterday!', _hour * 3),
    ],
  ),
  const StudyChat(
    roomId: '!football:$studyServerName',
    groupName: 'Football team',
    members: [_mike, _jonas],
    messages: [
      StudyMessage(_jonas, 'Does anyone have a spare ball?', _day * 2),
      StudyMessage(_mike, 'Training is cancelled this week.', _day),
    ],
  ),
  const StudyChat(
    roomId: '!clinic:$studyServerName',
    members: [_clinic],
    messages: [
      StudyMessage(_clinic, 'Your next check-up is booked.', _day * 4),
      StudyMessage(_clinic, 'Reminder: bring your health card.', _day * 3),
    ],
  ),
];
