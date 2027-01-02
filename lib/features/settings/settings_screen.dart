import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'appearance_section.dart';
import 'backup_section.dart';
import 'language_section.dart';
import 'licences_page.dart';
import 'reading_section.dart';
import 'settings_parts.dart';

/// Lets the user choose a backup file and checks it, like [pickBackup].
typedef BackupPicker = Future<PickedBackup?> Function();

/// Hands a copy of the data to the user, like [exportBackup].
typedef BackupExporter = Future<bool> Function(UserStore store, {Rect? shareOrigin});

/// Settings: language, backup, reading, appearance (design spec 9.2).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.pick = pickBackup,
    this.export = exportBackup,
    this.clock = DateTime.now,
  });

  /// Replaced in tests, which have no file picker or share sheet.
  final BackupPicker pick;
  final BackupExporter export;

  /// The time "Saved 2 minutes ago" is counted from.
  final DateTime Function() clock;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ValueListenable<AppTab>? _tab;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tab = AppNav.of(context).tab;
    if (tab == _tab) return;
    _tab?.removeListener(_onTab);
    _tab = tab..addListener(_onTab);
  }

  /// Something to tell stands at the top. Whoever comes here to read it must
  /// not find the page as far down as he left it.
  void _onTab() {
    final scroll = PrimaryScrollController.of(context);
    if (_tab!.value != AppTab.settings || !scroll.hasClients) return;
    final store = AppScope.of(context).store;
    if (store.notice.value != null || store.saveFailed.value) scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _tab?.removeListener(_onTab);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = WindowClass.of(context).isCompact;
    final gutter = compact ? AppSpace.s20 : AppSpace.s40;
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        primary: true,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: settingsColumnWidth + gutter * 2),
            child: UndoBarRegion(
              gutter: gutter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, compact ? 10 : 20, gutter, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.common.settings,
                        style: AppType.title.on(AppColors.of(context).t1),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s12),
                    const LanguageSection(),
                    BackupSection(pick: widget.pick, export: widget.export, clock: widget.clock),
                    const ReadingSection(),
                    const AppearanceSection(),
                    const _AboutSection(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "The marks" and "Text, fonts and licences".
class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final chevron = AppIcon(AppIcons.chevronRight, color: c.t2);
    return SettingsSection(
      children: [
        SettingsRow(
          title: l10n.settings.marks,
          onTap: AppNav.of(context).showMarksKey,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FlagMark(FlagMark.allKnown, semantics: false),
              const SizedBox(width: AppSpace.s4),
              chevron,
            ],
          ),
        ),
        SettingsRow(
          title: l10n.settings.licences,
          onTap: () => Navigator.of(context).push(instantRoute<void>((_) => const LicencesPage())),
          trailing: chevron,
        ),
      ],
    );
  }
}
