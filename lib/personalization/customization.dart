// SPDX-FileCopyrightText: 2026 SW9-project contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/utils/platform_infos.dart';

/// The one switch for FlexiChat's customization features: the Assistant tab,
/// the Accessibility settings, the Simple view, suggestions, reading aloud
/// and everything the accessibility settings scale or restyle.
///
/// It is always on, except in a study build in Default mode
/// (`lib/study/study_mode.dart`). Off, the app is FlexiChat without those
/// features: nothing of them is shown, every size and layout value is the
/// default, and the settings the Assistant can change are at the values of a
/// new install. Nothing stored is changed, so turning it on again brings
/// everything back.
///
/// The app is built again when this changes, so readers do not listen to it.
abstract class Customization {
  static bool enabled = true;

  /// The settings key of the theme (light, dark or system).
  static const themeModeKey = 'theme_mode';

  /// The settings key of the app colour the theme was last built with.
  static const primaryColorKey = 'primary_color';

  /// FluffyChat's own settings that the Assistant can change, with the value
  /// each has on a new install. Together with [themeModeKey] and
  /// [primaryColorKey], which a new install does not have.
  static Map<String, Object> get stockSettings => {
    AppSettings.colorSchemeSeedInt.key:
        AppSettings.colorSchemeSeedInt.defaultValue,
    // AppSettings.init sets these two by platform on the first start.
    AppSettings.sendOnEnter.key: !PlatformInfos.isMobile,
    AppSettings.doubleTapToReact.key: PlatformInfos.isMobile,
    AppSettings.swipeToReply.key: AppSettings.swipeToReply.defaultValue,
    AppSettings.autoplayImages.key: AppSettings.autoplayImages.defaultValue,
  };

  /// The value the setting stored under [key] has while customization is
  /// off, whatever is stored. Null when the stored value applies.
  static Object? lockedValue(String key) => enabled ? null : stockSettings[key];
}
