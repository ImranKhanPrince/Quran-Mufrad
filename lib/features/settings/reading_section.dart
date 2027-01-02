import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_parts.dart';

/// The reading switches.
class ReadingSection extends StatelessWidget {
  const ReadingSection({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;

    Widget row(
      String title,
      bool value,
      Settings Function(Settings, bool) change, {
      String? subtitle,
    }) => SettingsRow(
      title: title,
      subtitle: subtitle,
      toggled: value,
      onTap: () => store.updateSettings((s) => change(s, !value)),
      trailing: AppSwitch(value: value),
    );

    return ValueListenableBuilder(
      valueListenable: store.settings,
      builder: (context, settings, _) => SettingsSection(
        label: l10n.settings.reading,
        children: [
          row(
            l10n.settings.collectOnTap,
            settings.collectOnTap,
            (s, v) => s.copyWith(collectOnTap: v),
            subtitle: l10n.settings.collectOnTapHint,
          ),
          row(
            l10n.common.translation,
            settings.showTranslation,
            (s, v) => s.copyWith(showTranslation: v),
          ),
          row(
            l10n.settings.glossUnderWords,
            settings.showGloss,
            (s, v) => s.copyWith(showGloss: v),
          ),
          row(
            l10n.settings.guessFirst,
            settings.selfTest,
            (s, v) => s.copyWith(selfTest: v),
            subtitle: l10n.settings.guessFirstHint,
          ),
          row(
            l10n.settings.pieceMeanings,
            settings.pieceMeanings,
            (s, v) => s.copyWith(pieceMeanings: v),
            subtitle: l10n.settings.pieceMeaningsHint,
          ),
        ],
      ),
    );
  }
}
