import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../ui/shell/shell.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_parts.dart';

/// The four reading switches.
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
        label: 'Reading',
        children: [
          row(
            'Collect on tap',
            settings.collectOnTap,
            (s, v) => s.copyWith(collectOnTap: v),
            subtitle: 'Tapping a word adds it to your words',
          ),
          row('Translation', settings.showTranslation, (s, v) => s.copyWith(showTranslation: v)),
          row('Gloss under each word', settings.showGloss, (s, v) => s.copyWith(showGloss: v)),
          row(
            'Guess first',
            settings.selfTest,
            (s, v) => s.copyWith(selfTest: v),
            subtitle: 'Root, family and meaning start hidden',
          ),
        ],
      ),
    );
  }
}
