// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/personalization/accessibility_scope.dart';
import 'package:fluffychat/personalization/accessibility_settings.dart';
import 'package:fluffychat/personalization/personalization_l10n.dart';
import 'package:fluffychat/personalization/study/study_screen.dart';
import 'package:fluffychat/personalization/study/study_settings.dart';
import 'package:fluffychat/widgets/fluffy_chat_app.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'study_data.dart';
import 'study_mode.dart';

/// The researcher's screen in a study build. It is only reached by tapping
/// the logo in Settings > About 20 times (`dev_options_entry.dart`).
///
/// It shows the current state and lets the researcher switch the mode and
/// the set, run the two resets, and use the study switches and the study
/// log ([StudyPanel]).
class DevOptionsScreen extends StatefulWidget {
  const DevOptionsScreen({super.key});

  /// Shows the screen again after the app was built anew, so the researcher
  /// stays on it through a switch or a reset.
  static Future<void> reopen() async {
    for (var frame = 0; frame < 10; frame++) {
      await WidgetsBinding.instance.endOfFrame;
      final navigator =
          FluffyChatApp.router.routerDelegate.navigatorKey.currentState;
      if (navigator == null) continue;
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const DevOptionsScreen()),
      );
      return;
    }
  }

  @override
  State<DevOptionsScreen> createState() => _DevOptionsScreenState();
}

class _DevOptionsScreenState extends State<DevOptionsScreen> {
  /// What is stored, also when Default mode does not apply it.
  AccessibilitySettings? _stored;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _stored = AccessibilitySettings.load(prefs));
  }

  /// Runs a switch or a reset. Each one builds the app again, which closes
  /// this screen, so it is opened again afterwards.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final before = StudyMode.appKey;
    try {
      await action();
    } finally {
      if (StudyMode.appKey != before) {
        await DevOptionsScreen.reopen();
      } else if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmAndRun({
    required String title,
    required String info,
    required String action,
    required Future<void> Function() run,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(info),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(PersonalizationL10n.of(context).cancel),
          ),
          FilledButton(
            key: const Key('dev_confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (confirmed == true) await _run(run);
  }

  /// The switch to Default overwrites stored settings, so it asks first.
  Future<void> _selectMode(StudyUiMode mode) {
    if (mode != StudyUiMode.defaultMode) {
      return _run(() => StudyMode.selectMode(mode));
    }
    return _confirmAndRun(
      title: 'Switch to Default?',
      info:
          'This overwrites six stored settings with their default values: '
          'theme, app colour, send on enter, swipe to reply, double-tap to '
          'react and autoplay. They are not restored when you switch back '
          'to FlexiChat. Accessibility settings are kept, and '
          'conversations are not changed.',
      action: 'Switch to Default',
      run: () => StudyMode.selectMode(mode),
    );
  }

  String _accessibilityState() {
    final stored = _stored;
    if (stored == null) return '…';
    final changed = stored.diff(AccessibilitySettings.defaults).length;
    return changed == 0 ? 'All defaults' : '$changed changed from default';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sectionStyle = TextStyle(
      color: theme.colorScheme.secondary,
      fontWeight: FontWeight.bold,
    );
    final flexiChat = StudyMode.mode == StudyUiMode.flexiChat;
    final controller = AccessibilityScope.maybeControllerOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Dev options')),
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: ListView(
          children: [
            Card(
              key: const Key('dev_state'),
              margin: const EdgeInsets.all(16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Current state', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    _StateRow('Mode', StudyMode.mode.label),
                    _StateRow('Set', StudyMode.set.label),
                    ValueListenableBuilder<StudyPreferences>(
                      valueListenable: StudySettings.instance,
                      builder: (context, preferences, _) => _StateRow(
                        'Condition',
                        flexiChat
                            ? preferences.condition.id
                            : '${preferences.condition.id} '
                                  '(not used in Default mode)',
                      ),
                    ),
                    _StateRow('Accessibility settings', _accessibilityState()),
                  ],
                ),
              ),
            ),
            ListTile(title: Text('Mode', style: sectionStyle)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<StudyUiMode>(
                key: const Key('dev_mode'),
                segments: [
                  for (final mode in StudyUiMode.values)
                    ButtonSegment(value: mode, label: Text(mode.label)),
                ],
                selected: {StudyMode.mode},
                onSelectionChanged: _busy
                    ? null
                    : (selection) => _selectMode(selection.single),
              ),
            ),
            const _Hint(
              'Default is FlexiChat without customization features: no '
              'Assistant, Accessibility settings, Simple view or reading '
              'aloud, and every size is the default. It is not stock '
              'FluffyChat. Stored accessibility settings are kept for when '
              'you switch back. Switching to Default sets theme, app colour, '
              'send on enter, swipe to reply, double-tap to react and '
              'autoplay to their defaults once.',
            ),
            ListTile(title: Text('Set', style: sectionStyle)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<StudySet>(
                key: const Key('dev_set'),
                segments: [
                  for (final set in StudySet.values)
                    ButtonSegment(value: set, label: Text(set.label)),
                ],
                selected: {StudyMode.set},
                onSelectionChanged: _busy
                    ? null
                    : (selection) =>
                          _run(() => StudyMode.selectSet(selection.single)),
              ),
            ),
            const _Hint(
              'Switching the set starts its conversations from the beginning.',
            ),
            ListTile(title: Text('Reset', style: sectionStyle)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    key: const Key('dev_reset_conversations'),
                    onPressed: _busy
                        ? null
                        : () => _confirmAndRun(
                            title: 'Reset conversations?',
                            info:
                                'Sent replies, drafts, unread badges and the '
                                'chat order of ${StudyMode.set.label} go back '
                                'to the start. Settings are not changed.',
                            action: 'Reset conversations',
                            run: StudyMode.resetConversations,
                          ),
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Reset conversations'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('dev_reset_ui'),
                    onPressed: _busy
                        ? null
                        : () => _confirmAndRun(
                            title: 'Reset FlexiChat UI?',
                            info:
                                'Accessibility settings, Simple view, per-chat '
                                'text sizes, suggestion choices, the '
                                'Assistant tutorial and conversation, and the '
                                'settings the Assistant can change (theme, '
                                'app colour, send on enter, swipe to reply, '
                                'double-tap to react, autoplay) go back to '
                                'the start. Conversations are not changed.',
                            action: 'Reset FlexiChat UI',
                            run: () => StudyMode.resetFlexiChatUi(
                              controller: controller,
                            ),
                          ),
                    icon: const Icon(Icons.settings_backup_restore),
                    label: const Text('Reset FlexiChat UI'),
                  ),
                ],
              ),
            ),
            const _Hint(
              'Neither reset changes the mode, the set, the study switches '
              'below or the study log.',
            ),
            const Divider(),
            const StudyPanel(),
          ],
        ),
      ),
    );
  }
}

class _StateRow extends StatelessWidget {
  final String name;
  final String value;

  const _StateRow(this.name, this.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 170, child: Text(name)),
        Expanded(
          child: Text(
            value,
            key: Key('dev_state_$name'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
}

class _Hint extends StatelessWidget {
  final String text;

  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}
