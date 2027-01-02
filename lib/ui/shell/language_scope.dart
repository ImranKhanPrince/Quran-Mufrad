import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../l10n/l10n.dart';
import 'app_nav.dart';

/// Builds everything inside again when the language changes, so that code may
/// simply read `l10n` in a build method. No state is lost: what is open, how
/// far a list is scrolled, and a running session stay as they are.
///
/// The same when [data] tells of a change: the language of the Quran data
/// (`QuranRepo.language`), which follows a moment later, and with it the
/// meanings of the dictionary words and the names of the surahs.
///
/// Every element is marked, not only this one, because most of them would not
/// be reached otherwise: `const` widgets, the pages of a navigator, tabs that
/// are not showing. A `late final` field or a list in a `State` is not made
/// again by this; keep no finished text in one.
class LanguageScope extends StatefulWidget {
  const LanguageScope({super.key, this.data, required this.builder});

  final Listenable? data;
  final WidgetBuilder builder;

  @override
  State<LanguageScope> createState() => _LanguageScopeState();
}

class _LanguageScopeState extends State<LanguageScope> {
  @override
  void initState() {
    super.initState();
    appLanguage.addListener(_onLanguage);
    widget.data?.addListener(_onLanguage);
  }

  @override
  void didUpdateWidget(LanguageScope old) {
    super.didUpdateWidget(old);
    if (old.data == widget.data) return;
    old.data?.removeListener(_onLanguage);
    widget.data?.addListener(_onLanguage);
  }

  @override
  void dispose() {
    appLanguage.removeListener(_onLanguage);
    widget.data?.removeListener(_onLanguage);
    super.dispose();
  }

  void _onLanguage() {
    // Nothing can be marked while it is being built.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _buildAgain());
    } else {
      _buildAgain();
    }
  }

  void _buildAgain() {
    if (mounted) _markAll(context as Element);
  }

  static void _markAll(Element element) {
    element
      ..markNeedsBuild()
      ..visitChildren(_markAll);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// What a `MaterialApp` needs for Flutter's own texts, such as "Copy" and
/// "Paste" in a text field, and for the language a screen reader speaks.
///
/// In English these are Flutter's defaults, as if nothing had been given.
abstract final class MaterialLanguage {
  static bool get _isBangla => appLanguage.value == AppLanguage.bn;

  static Locale? get locale => _isBangla ? const Locale('bn') : null;

  static List<Locale> get supported =>
      _isBangla ? const [Locale('bn')] : const [Locale('en', 'US')];

  static List<LocalizationsDelegate<Object?>>? get delegates =>
      _isBangla ? GlobalMaterialLocalizations.delegates : null;
}

/// The name of a tab, which is also the title of its screen.
extension AppTabName on AppTab {
  String get label => switch (this) {
    AppTab.read => l10n.common.read,
    AppTab.revise => l10n.common.revise,
    AppTab.library => l10n.common.library,
    AppTab.dictionary => l10n.common.dictionary,
    AppTab.settings => l10n.common.settings,
  };
}
