import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_parts.dart';

/// The language of the whole app. It comes first, and each choice is written
/// in its own language, for whoever cannot read the one that is on.
class LanguageSection extends StatelessWidget {
  const LanguageSection({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return ValueListenableBuilder(
      valueListenable: store.settings,
      builder: (context, settings, _) => SettingsSection(
        label: l10n.settings.language,
        first: true,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedControl<AppLanguage>(
              segments: languageNames,
              value: settings.language,
              onChanged: (language) => store.updateSettings((s) => s.copyWith(language: language)),
            ),
          ),
        ],
      ),
    );
  }
}
