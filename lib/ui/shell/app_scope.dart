import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart' show setAppLanguage;

/// Gives every screen the Quran data, the user's words, and the words of the
/// Quran in the font he chose.
///
/// ```dart
/// final AppScope(:repo, :store, :script) = AppScope.of(context);
/// ```
///
/// [AppData] makes it.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.repo,
    required this.store,
    required this.script,
    required super.child,
  });

  final QuranRepo repo;
  final UserStore store;

  /// The text and the font of what is on screen now. `Settings.arabicFont` is
  /// what the user chose, which may still be loading. Whoever asks for this
  /// builds again when it changes.
  final QuranScript script;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget. Wrap it in AppFrame in tests.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope old) =>
      old.repo != repo || old.store != store || old.script != script;
}

/// Hands [repo] and [store] down as an [AppScope], and keeps its script in line
/// with the setting "Arabic font" and the app's text with "Language".
///
/// At the start the script must be in memory (`QuranRepo.load(arabicFont: …)`);
/// if it could not be read, the app stays in Amiri. When the setting changes,
/// the old font stays on screen until the text and the file of the new one are
/// there, so that there is never a frame with half of it.
class AppData extends StatefulWidget {
  const AppData({super.key, required this.repo, required this.store, required this.child});

  final QuranRepo repo;
  final UserStore store;
  final Widget child;

  @override
  State<AppData> createState() => _AppDataState();
}

class _AppDataState extends State<AppData> {
  /// The font chosen last.
  late ArabicFont _font;
  late QuranScript _script;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(AppData old) {
    super.didUpdateWidget(old);
    if (old.store == widget.store && old.repo == widget.repo) return;
    old.store.settings.removeListener(_onSettings);
    _follow();
  }

  @override
  void dispose() {
    widget.store.settings.removeListener(_onSettings);
    super.dispose();
  }

  void _follow() {
    setAppLanguage(widget.store.settings.value.language);
    _font = widget.store.settings.value.arabicFont;
    _script = widget.repo.scriptIfLoaded(_font) ?? widget.repo.uthmani;
    widget.store.settings.addListener(_onSettings);
  }

  void _onSettings() {
    final Settings(arabicFont: font, :language) = widget.store.settings.value;
    setAppLanguage(language);
    if (font == _font) return;
    _font = font;
    final ready = widget.repo.scriptIfLoaded(font);
    if (ready == null) {
      unawaited(_load(font));
    } else if (ready != _script) {
      setState(() => _script = ready);
    }
  }

  Future<void> _load(ArabicFont font) async {
    final AppData(:repo, :store) = widget;
    QuranScript? script;
    try {
      script = await repo.script(font);
    } on Object catch (e) {
      debugPrint('Mufradat: the ${font.name} font could not be opened: $e');
    }
    // He may have chosen again in the meantime.
    if (!mounted || widget.repo != repo || widget.store != store || _font != font) return;
    if (script != null) return setState(() => _script = script!);
    // The setting says what is on screen, and choosing again tries again.
    store.updateSettings((s) => s.copyWith(arabicFont: _script.font));
  }

  @override
  Widget build(BuildContext context) =>
      AppScope(repo: widget.repo, store: widget.store, script: _script, child: widget.child);
}
