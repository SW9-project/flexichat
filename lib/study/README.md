# Study mode

Study mode shows a fixed set of conversations, with no homeserver and no
network. It is for the user study: participants open a chat, read the latest
message, send a reply and point out the attach and voice-message buttons.

It is off unless the app is built with `--dart-define=STUDY_MODE=true`. Without
the flag the app is unchanged.

## Build

```sh
# Android APK
flutter build apk --release --dart-define=STUDY_MODE=true

# Or run on a connected device
flutter run --release --dart-define=STUDY_MODE=true
```

The study build uses the same app ID as the normal app. Installing it over the
normal app keeps that app's database untouched (study mode never opens it), but
a study session clears its settings (see [Reset](#reset)).

## Choose a set

On launch the app shows **Study setup (researcher)**:

1. Pick **Set 1 (Anna)** or **Set 2 (Carlos)**.
2. Tap **Start session**. The chat list opens.

Nothing in the app leads back to this screen, so the participant cannot reach
it during the session.

| Pos | Chat | Unread |
|---|---|---|
| 1 | Mum | 0 |
| 2 | Book club (group) | 2 |
| **3** | **Anna** (Set 1) / **Carlos** (Set 2) | **1** |
| 4 | Peter | 0 |
| 5 | Football team (group) | 0 |
| 6 | Dr. Jensen's clinic | 0 |

Only chat 3 differs between the sets. Its latest message, sent 15 minutes
before the session starts:

- Set 1, Anna: "Hi! Are we still meeting tomorrow at 15:30 at the library?"
- Set 2, Carlos: "The appointment has moved to Friday at 11:00 at the café."

All times are relative to the moment **Start session** is tapped. The data is in
[`study_data.dart`](study_data.dart).

Replies are kept on the device only and show as normal sent messages. Reading a
chat clears its badge. Sending a reply moves that chat to the top, as in normal
use.

Known differences from a real account, the same in both sets:

- The chats are not end-to-end encrypted, so the message field says
  "Unencrypted message". In an encrypted chat FluffyChat would hide the message
  field, because the other people have no devices.
- Avatars have no pictures. FluffyChat picks the avatar colour from the name, so
  the target chat's avatar is a different colour for Anna and for Carlos.
- There are no push notifications, so the "Push notifications not available"
  dialog is turned off.

## Reset

Every **Start session** resets the app first, so each participant starts from
the same state:

- sent replies and the chat data: kept in memory only, gone when the app closes;
- drafts, personalization and accessibility settings, the Assistant tutorial
  state and every other saved setting: cleared;
- Assistant history: kept in memory only, gone when the app closes.

After the reset, the "Push notifications not available" dialog is set to not
show again.

Kept on purpose: the researcher's study setup (`personalization.study.*`:
condition, logging, participant code), the study log file and the list of
accounts of the normal app.

**Between participants:** close the app completely (swipe it away from the
recent apps), open it again, pick the set and tap **Start session**.

## Files

| File | What it does |
|---|---|
| `study_mode.dart` | Entry point: the flag, the setup screen, reset and the client |
| `study_setup_screen.dart` | The researcher screen |
| `study_api.dart` | In-memory homeserver, based on the SDK's `FakeMatrixApi` |
| `study_data.dart` | The two sets of conversations |

## Use in an unmodified FluffyChat

1. Copy `lib/study/` into the other checkout. It only uses the `matrix`,
   `shared_preferences`, `sqflite_common_ffi` and `http` packages, which
   FluffyChat already depends on.
2. In `lib/main.dart`, add the import and the two hooks:

   ```dart
   import 'package:fluffychat/study/study_mode.dart';

   // right after WidgetsFlutterBinding.ensureInitialized():
   if (StudyMode.enabled) await StudyMode.runSetup();

   // where the clients are created for the foreground app:
   final clients = StudyMode.enabled
       ? await StudyMode.createClients()
       : await ClientManager.getClients(store: store);
   ```

3. Build with `--dart-define=STUDY_MODE=true`.

The tests in `test/study/` check that both sets match apart from the target
chat, that replies and read markers work, and what a reset keeps.
