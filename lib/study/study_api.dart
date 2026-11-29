// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' show Request, Response;
import 'package:matrix/matrix.dart';

import 'study_data.dart';

/// A homeserver that lives in memory and serves the study conversations.
///
/// It builds on the SDK's own [FakeMatrixApi], which already answers the
/// requests a client makes while it starts (versions, keys, push rules and so
/// on). This class only changes what the study needs:
///
/// * the first sync returns the chats of the chosen [StudySet], later syncs
///   return nothing new;
/// * sent messages get an event ID and come back in the timeline, so they look
///   like any other sent message;
/// * reading a chat clears its unread badge, as a real server would;
/// * anything else the fake does not know is answered without an error.
class StudyApi extends FakeMatrixApi {
  final StudySet set;

  /// The time the session started. Message times are relative to it.
  final DateTime start;

  Client? _client;
  int _eventCounter = 0;
  bool _sentInitialSync = false;

  StudyApi(this.set) : start = DateTime.now() {
    servers.add(studyHomeserver);
  }

  /// Gives the server the client it feeds, for the updates it sends back.
  void attach(Client client) {
    _client = client;
    FakeMatrixApi.client = client;
  }

  /// Stops feeding the client, before the client is disposed.
  void detach() => _client = null;

  @override
  FutureOr<Response> mockIntercept(Request request) async {
    final path = request.url.path.split('/_matrix').last;
    final method = request.method;

    if (path.startsWith('/client/v3/sync')) {
      return _json(await _sync(request));
    }
    if (method == 'PUT' && path.contains('/send/')) {
      return _json(_send(path, request.body));
    }
    if (method == 'POST' &&
        (path.endsWith('/read_markers') || path.contains('/receipt/'))) {
      _markRead(_roomIdOf(path));
      return _json({});
    }
    if (path.contains('/typing/')) return _json({});
    if (path.endsWith('/messages')) {
      return _json({'chunk': [], 'start': 't0'});
    }
    if (method == 'POST' && path.endsWith('/filter')) {
      return _json({'filter_id': 'study'});
    }
    if (method == 'GET' && path.startsWith('/client/v3/profile/')) {
      final userId = Uri.decodeComponent(path.split('/')[4]);
      return _json({'displayname': _displayNameOf(userId)});
    }
    if (method == 'GET' && path == '/client/v3/account/whoami') {
      return _json({'user_id': studyUserId, 'device_id': 'STUDY'});
    }
    if (path.startsWith('/client/v3/pushers')) {
      return _json(method == 'GET' ? {'pushers': []} : {});
    }
    // Searching finds nothing on the server: only the chats of this set
    // exist. The fake would answer with its own test users and rooms.
    if (path == '/client/v3/user_directory/search') {
      return _json({'results': [], 'limited': false});
    }
    if (path.startsWith('/client/v3/publicRooms')) {
      return _json({'chunk': []});
    }
    if (path.startsWith('/client/v3/directory/room/')) {
      return _json({'errcode': 'M_NOT_FOUND', 'error': 'Not found'}, 404);
    }
    if (path == '/client/v3/search') {
      return _json({
        'search_categories': {
          'room_events': {'count': 0, 'results': [], 'highlights': []},
        },
      });
    }

    final response = await super.mockIntercept(request);
    if (response.statusCode != 405) return response;
    // Unknown to the fake: a real server would not find it (GET) or accept it.
    return method == 'GET'
        ? _json({'errcode': 'M_NOT_FOUND', 'error': 'Not found'}, 404)
        : _json({});
  }

  Response _json(Object body, [int status = 200]) =>
      Response.bytes(utf8.encode(jsonEncode(body)), status);

  static String _roomIdOf(String path) =>
      Uri.decodeComponent(path.split('/rooms/').last.split('/').first);

  String _displayNameOf(String userId) {
    if (userId == studyUserId) return studyUserDisplayName;
    for (final chat in studyChats(set)) {
      for (final person in chat.members) {
        if (person.userId == userId) return person.displayName;
      }
    }
    return userId;
  }

  Future<Map<String, Object?>> _sync(Request request) async {
    final nextBatch = 'study_${DateTime.now().millisecondsSinceEpoch}';
    if (!_sentInitialSync) {
      _sentInitialSync = true;
      return _initialSync(nextBatch);
    }
    // Nothing new ever happens. Wait like a long poll so the client does not
    // ask again at once.
    final timeout = int.tryParse(request.url.queryParameters['timeout'] ?? '');
    if (timeout != null && timeout > 0) {
      await Future.delayed(Duration(milliseconds: timeout.clamp(0, 30000)));
    }
    return {'next_batch': nextBatch};
  }

  Map<String, Object?> _send(String path, String body) {
    // /client/v3/rooms/{roomId}/send/{type}/{txnId}
    final parts = path.split('/');
    final roomId = Uri.decodeComponent(parts[4]);
    final type = Uri.decodeComponent(parts[6]);
    final txnId = Uri.decodeComponent(parts[7]);
    final eventId = '\$sent${_eventCounter++}:$studyServerName';
    final content = jsonDecode(body.isEmpty ? '{}' : body);

    // Echo it back like the server's next sync would.
    final client = _client;
    if (client != null) {
      unawaited(
        Future.delayed(const Duration(milliseconds: 100), () async {
          if (_client != client) return;
          final update = SyncUpdate.fromJson({
            'next_batch': '',
            'rooms': {
              'join': {
                roomId: {
                  'timeline': {
                    'events': [
                      {
                        'type': type,
                        'content': content,
                        'sender': studyUserId,
                        'event_id': eventId,
                        'origin_server_ts':
                            DateTime.now().millisecondsSinceEpoch,
                        'unsigned': {'transaction_id': txnId},
                      },
                    ],
                  },
                },
              },
            },
          });
          await client.database.transaction(() => client.handleSync(update));
        }),
      );
    }
    return {'event_id': eventId};
  }

  void _markRead(String roomId) {
    final client = _client;
    if (client == null) return;
    final room = client.getRoomById(roomId);
    if (room == null || room.notificationCount == 0) return;
    final update = SyncUpdate.fromJson({
      'next_batch': '',
      'rooms': {
        'join': {
          roomId: {
            'unread_notifications': {
              'notification_count': 0,
              'highlight_count': 0,
            },
          },
        },
      },
    });
    unawaited(client.database.transaction(() => client.handleSync(update)));
  }

  Map<String, Object?> _initialSync(String nextBatch) {
    final chats = studyChats(set);
    return {
      'next_batch': nextBatch,
      'account_data': {
        'events': [
          {
            'type': 'm.direct',
            'content': {
              for (final chat in chats)
                if (chat.isDirect) chat.members.single.userId: [chat.roomId],
            },
          },
        ],
      },
      'rooms': {
        'join': {for (final chat in chats) chat.roomId: _room(chat)},
      },
    };
  }

  Map<String, Object?> _room(StudyChat chat) {
    var counter = 0;
    String id() =>
        '\$${chat.roomId.substring(1).split(':').first}'
        '${counter++}:$studyServerName';

    // The room was made just before its first message.
    final firstMinutes = chat.messages.first.minutesAgo + 1;
    int ts(int minutesAgo) =>
        start.subtract(Duration(minutes: minutesAgo)).millisecondsSinceEpoch;

    Map<String, Object?> state(
      String type,
      String stateKey,
      Map<String, Object?> content,
      String sender,
    ) => {
      'type': type,
      'state_key': stateKey,
      'content': content,
      'sender': sender,
      'event_id': id(),
      'origin_server_ts': ts(firstMinutes),
    };

    final people = [
      (userId: studyUserId, displayName: studyUserDisplayName),
      for (final p in chat.members)
        (userId: p.userId, displayName: p.displayName),
    ];

    return {
      'summary': {
        'm.heroes': [for (final p in chat.members) p.userId],
        'm.joined_member_count': people.length,
        'm.invited_member_count': 0,
      },
      'state': {
        'events': [
          state('m.room.create', '', {
            'creator': studyUserId,
            'room_version': '10',
          }, studyUserId),
          for (final p in people)
            state('m.room.member', p.userId, {
              'membership': 'join',
              'displayname': p.displayName,
              if (chat.isDirect && p.userId != studyUserId) 'is_direct': true,
            }, p.userId),
          state('m.room.power_levels', '', {
            'users': {studyUserId: 100},
            'users_default': 0,
            'events_default': 0,
            'state_default': 50,
          }, studyUserId),
          state('m.room.join_rules', '', {'join_rule': 'invite'}, studyUserId),
          // No m.room.encryption: the other people have no devices, and in an
          // encrypted chat FluffyChat would hide the composer and say they
          // "cannot receive messages".
          if (chat.groupName != null)
            state('m.room.name', '', {'name': chat.groupName}, studyUserId),
        ],
      },
      'timeline': {
        'limited': false,
        'events': [
          for (final m in chat.messages)
            {
              'type': 'm.room.message',
              'content': {'msgtype': 'm.text', 'body': m.text},
              'sender': m.sender?.userId ?? studyUserId,
              'event_id': id(),
              'origin_server_ts': ts(m.minutesAgo),
            },
        ],
      },
      'ephemeral': {'events': []},
      'account_data': {'events': []},
      'unread_notifications': {
        'notification_count': chat.unread,
        'highlight_count': 0,
      },
    };
  }
}
