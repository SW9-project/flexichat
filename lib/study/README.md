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
normal app keeps that app's database untouched: study mode never opens it.

## What the participant sees

The app opens straight on the chat list, with the mode and the set that were
chosen last. On a new install that is FlexiChat with Set 1. The chats and the
message field with its attach and voice-message buttons are the same in both
modes.

| Pos | Chat | Unread |
|---|---|---|
| 1 | Mum | 0 |
| 2 | Book club (group) | 2 |
| **3** | **Anna** (Set 1) / **Carlos** (Set 2) | **1** |
| 4 | Peter | 0 |
| 5 | Football team (group) | 0 |
| 6 | Dr. Jensen's clinic | 0 |

Only chat 3 differs between the sets. Its latest message, sent 15 minutes
before the conversations start:

- Set 1, Anna: "Hi! Are we still meeting tomorrow at 15:30 at the library?"
- Set 2, Carlos: "The appointment has moved to Friday at 11:00 at the café."

Only one of Anna and Carlos exists at a time. The other one is in no chat and
no search result. The data is in [`study_data.dart`](study_data.dart).

Replies are kept on the device only and show as normal sent messages. Reading a
chat clears its badge. Sending a reply moves that chat to the top, as in normal
use.

## Dev options (researcher)

Nothing in the app shows that this screen exists.

1. Open **Settings**, then **About**.
2. Tap the app logo in the About dialog **20 times**, with no more than half a
   second between taps. A longer pause starts the count again. Nothing shows
   that taps are counted.

The screen shows the current state at the top: mode, set, condition, and
whether any stored accessibility setting differs from its default.

Each switch and each reset below builds the app again in place, without
closing it, and then shows the dev options again. Leave with the back button:
the app is on the chat list.

### Mode

**FlexiChat** or **Default**. The conversations stay as they are when you
switch, and so do the stored accessibility settings: switching back to
FlexiChat brings them back.

The switch **to Default** asks first, because it overwrites six stored
settings with the values of a new install: theme, app colour, send on enter,
swipe to reply, double-tap to react and autoplay (the keys are the last six
rows of the table under [Resets](#resets)). It does this once, at the switch.
They are not restored when you switch back to FlexiChat.

**Default is FlexiChat without customization features. It is not stock
FluffyChat** (see [what still differs](#default-mode-compared-to-upstream-fluffychat)).
In Default mode:

- There is no Assistant tab, and with it no voice input and no tutorial. The
  tab bar stays, with Chats, Calls and Settings.
- There is no Accessibility page in Settings.
- There is no Simple view: no switch above the chat list, no quick access.
- Nothing is read aloud: no "Read aloud" button, no "Play" in the text
  selection, no triple tap.
- No suggestions.
- Every size, spacing and label is the default, whatever the stored
  accessibility settings are. That includes per-chat text sizes, button
  labels and high contrast.

FluffyChat's own settings work in Default mode as in the regular app. A
participant can change the theme, the app colour and everything under
Settings > Chat, and the change applies and is stored. The six settings above
only start from their stock values.

The condition (assist / manual only) only applies in FlexiChat mode.

### Set

**Set 1 (Anna)** or **Set 2 (Carlos)**. Switching starts the new set from its
starting state, with times relative to now, and removes the drafts.

### Resets

Both ask first, and both write an event to the study log.

| | Reset conversations | Reset FlexiChat UI |
|---|---|---|
| Sent replies, unread badges, chat order | back to the start | kept |
| Drafts (`draft_<roomId>`) | removed | kept |
| Message times | relative to now again | kept |
| Accessibility settings, per-chat text sizes | kept | back to defaults |
| Simple view (on/off, quick access, preferences) | kept | removed |
| Suggestions that were turned off | kept | removed |
| Assistant tutorial | kept | runs again on the next visit |
| Assistant conversation, a pending preview, undo | kept | cleared |
| FluffyChat's settings that the Assistant can change | kept | as on a new install |
| FluffyChat's other settings | kept | kept |
| Mode, set, condition, participant code, logging | kept | kept |
| Study log | kept | kept |

Things a participant set per chat or per account inside the conversations
(pinned or muted chats, a chat wallpaper, bubble colours) live with the
conversations, so **Reset conversations** puts those back too.

**Reset FlexiChat UI** changes exactly these stored keys, and no others:

| Key | After the reset |
|---|---|
| `personalization.text_scale`, `.message_text_scale`, `.chat_list_text_scale`, `.title_text_scale`, `.input_text_scale` | 1.0 |
| `personalization.button_scale`, `.send_button_scale`, `.attach_button_scale`, `.emoji_button_scale`, `.microphone_button_scale`, `.back_button_scale`, `.search_button_scale`, `.menu_button_scale`, `.navigation_button_scale` | 1.0 |
| `personalization.touch_target_scale`, `.spacing_scale`, `.line_spacing_scale`, `.avatar_scale` | 1.0 |
| `personalization.button_labels`, `.high_contrast`, `.triple_tap_to_read` | false |
| `personalization.chat_text_scales` | `{}` |
| `personalization.simplified_interface.enabled`, `.quick_access`, `.preferences`, `.skip_preview`, `.opens` | removed |
| `personalization.suggestion_opt_outs` | removed |
| `chat.fluffy.assistant_tutorial.pending.v1` | removed |
| `theme_mode` (theme) | removed: follows the system |
| `primary_color`, `chat.fluffy.color_scheme_seed` (app colour) | removed, `0xFF3390EC` |
| `chat.fluffy.send_on_enter` | false on a phone, true on a desktop |
| `chat.fluffy.double_tap_to_react` | true on a phone, false on a desktop |
| `chat.fluffy.swipe_to_reply` | true |
| `chat.fluffy.autoplay_images` | true |

The last six rows are FluffyChat's own settings that the Assistant can change.
They are reset so that nothing a participant asked the Assistant for carries
over to the next one. The switch to Default mode writes the same six rows, and
nothing else.

In Default mode a participant can change these six settings too, so run
**Reset FlexiChat UI** between participants in both modes.

### Condition, participant and study log

The lower part of the screen is the study panel: the condition (it only
applies in FlexiChat mode), the participant code, logging, saving the log as a
file and deleting it. In a study build this is the only way to it: holding the
title of the Accessibility page for three seconds does nothing here.

## Default mode compared to upstream FluffyChat

Default mode turns off what `lib/personalization/` adds. The fork also changed
FluffyChat's own design, and that stays in both modes. On Android, compared to
upstream FluffyChat:

- **Tab bar.** A floating bar at the bottom with Chats, Calls and Settings.
  Upstream has no bar: Settings is in the avatar menu of the chat list. The
  bar stays in Default mode, as it is the way to Settings and About.
- **Theme.** A fixed blue instead of purple or the wallpaper colours, a white
  background in light mode, a taller app bar with a larger title, rounded
  popup menus, and the older overscroll glow instead of stretch.
- **Chat list.** Rounded rows with larger avatars, pill-shaped filters, swipe
  actions instead of the long-press menu, a "New chat" button that is always
  extended, read ticks, and an avatar menu without Settings and accounts.
- **Chat view.** Bubbles with another shape and other colours, the time and
  ticks inside the bubble, avatars only in group chats, other date chips and a
  larger title in the app bar.
- **Message field.** A round "+" attach button, the emoji button inside the
  field, and filled round send and voice-message buttons. Upstream has all
  four in one rounded bar with outlined icons.
- **Message selection.** No "Message info" in the menu.
- **Settings.** Grouped cards, no back button, and the bar below.
- **Smaller things.** Chat wallpapers and bubble colours (Change theme and
  chat details), no font-size slider on the Change theme page, a "Swipe to
  reply" switch in Chat settings, and the Calls tab with a call history.

With every value at its default a few layout wrappers of
`lib/personalization/` are still in the widget tree. They do not change sizes
or positions.

On iOS the fork also uses native and Liquid Glass controls. They are not part
of Default mode either.

## Known differences from a real account

The same in both sets:

- The chats are not end-to-end encrypted, so the message field says
  "Unencrypted message". In an encrypted chat FluffyChat would hide the message
  field, because the other people have no devices.
- Avatars have no pictures. FluffyChat picks the avatar colour from the name, so
  the target chat's avatar is a different colour for Anna and for Carlos.
- There are no push notifications, so the "Push notifications not available"
  dialog is turned off (`chat.fluffy.show_no_google` is always true).
- Searching for people or public rooms finds nothing.

## Files

| File | What it does |
|---|---|
| `study_mode.dart` | The flag, the stored mode and set, switching, restarting the app |
| `study_reset.dart` | Which stored settings each reset clears |
| `dev_options_entry.dart` | The 20 taps on the About logo |
| `dev_options_screen.dart` | The dev options screen |
| `study_api.dart` | In-memory homeserver, based on the SDK's `FakeMatrixApi` |
| `study_data.dart` | The two sets of conversations |

Hooks outside this folder:

- `lib/main.dart`: `StudyMode.init()`, `StudyMode.createClients()` and the key
  of the app's root widget.
- `lib/utils/platform_infos.dart`: the About logo is wrapped in
  `DevOptionsEntry`.
- `lib/personalization/study/`: the study panel is shared with the old study
  screen, and the study log has events for switches and resets.

Default mode is one switch, `Customization.enabled` in
`lib/personalization/customization.dart`. `StudyMode` sets it; outside a study
build it is always on. It is read here:

| Where | Off means |
|---|---|
| `AccessibilityScope.of` | every reader gets the default settings |
| `SimplifiedInterfaceScope.maybeOf` | there is no Simple view |
| `PersonalizationLayer` | no suggestions |
| `MainNavigationTab.visible` (`main_navigation_bar.dart`) | no Assistant tab |
| `routes.dart` | the Assistant and Accessibility pages redirect away |
| `settings_view.dart` | no Accessibility row |
| `TextToSpeech.isSupported` | nothing is read aloud |

## Tests

```sh
flutter test test/study
# The hidden entry only exists in a study build:
flutter test test/study --dart-define=STUDY_MODE=true
```

They check that both sets match apart from the target chat, that replies and
read markers work, the set switch (one target, third, from the start), what
each reset clears and keeps, the 20 taps, and Default mode: no Assistant tab,
default sizes whatever is stored, the six stock settings written once at the
switch and changeable afterwards, and the sizes back after switching to
FlexiChat.
