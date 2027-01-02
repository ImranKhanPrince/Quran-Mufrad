import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/word_controller.dart';
import '../word/word_panel.dart';
import '../word/word_sheet.dart';
import 'reader_bar.dart';
import 'reader_metrics.dart';
import 'reader_text.dart';
import 'slide_over.dart';
import 'surah_list.dart';

/// Read: the Quran text, ayah by ayah, with the word panel beside or below
/// it and the list of surahs (design spec 7.1, 7.2 and 9.2).
///
/// It is also the page of a visit (`AppNav.openInReader`): a second reader on
/// top of what the user was looking at, with a link back. While he only looks
/// at the place it was opened for, the saved reading place stays where he was
/// reading.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with WhileVisible, FollowsDataLanguage {
  late final QuranRepo _repo;
  late final UserStore _store;
  late final AppNav _nav;
  late final WordController _words;
  bool _ready = false;

  final GlobalKey<ReaderTextState> _text = GlobalKey();
  final GlobalKey _page = GlobalKey();

  /// What the text shows now. Null until its surah is loaded.
  ReaderPlace? _place;

  /// The surah on the page. Its name is there before its text.
  late SurahMeta _surah;

  /// Counts jumps, so that a surah that loads late does not replace a newer
  /// choice.
  int _jumps = 0;
  bool _surahsOpen = false;
  late Settings _settings;

  /// The ayah the user is at, for the list of surahs.
  final ValueNotifier<int> _ayah = ValueNotifier(1);
  final ValueNotifier<bool> _isCut = ValueNotifier(false);
  final ValueNotifier<double> _sheetHeight = ValueNotifier(0);

  /// The size of the window.
  Size? _window;

  /// The first ayah on the page, once it is known.
  int? _top;

  /// Whether what is on screen counts as the place where the user reads. On a
  /// visit not before he scrolls on.
  bool _isReading = true;

  /// On a visit, the saved reading place from before it: surah and ayah.
  (int, int)? _placeBefore;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) {
      _followWindow();
      return;
    }
    final scope = AppScope.of(context);
    _repo = scope.repo;
    _store = scope.store;
    _nav = AppNav.of(context);
    _words = WordController(repo: _repo, store: _store);
    _settings = _store.settings.value;
    followWhileVisible(_store.settings, _onSettings);
    _nav.readerTarget.addListener(_onTarget);
    if (_nav.isVisit.value) {
      _isReading = false;
      _placeBefore = (_settings.lastSurah, _settings.lastAyah);
    }
    _nav.isVisit.addListener(_onVisit);
    _window = MediaQuery.sizeOf(context);
    if (_nav.readerTarget.value != null) {
      _onTarget();
    } else {
      _goTo(_settings.lastSurah, _settings.lastAyah);
    }
    _ready = true;
  }

  @override
  void dispose() {
    _nav.isVisit.removeListener(_onVisit);
    _nav.readerTarget.removeListener(_onTarget);
    _words.dispose();
    _ayah.dispose();
    _isCut.dispose();
    _sheetHeight.dispose();
    super.dispose();
  }

  /// Settings change with every ayah that is read; only these matter here.
  void _onSettings() {
    final next = _store.settings.value;
    final now = _settings;
    if (next.showTranslation == now.showTranslation &&
        next.showGloss == now.showGloss &&
        next.arabicScale == now.arabicScale) {
      return;
    }
    setState(() => _settings = next);
  }

  /// A window without room for the word pane gets the sheet, which must not
  /// stand on the selected word.
  void _followWindow() {
    final window = MediaQuery.sizeOf(context);
    if (window == _window) return;
    _window = window;
    final word = _words.word;
    if (word == null) return;
    // The sheet keeps its share of the page, and tells its new height later.
    final height = _pageHeight ?? 0;
    final share = height > 0 ? _sheetHeight.value / height : 0.0;
    _clearOfSheet(word.loc, always: false, share: share);
  }

  double? get _pageHeight {
    final page = _page.currentContext?.findRenderObject();
    return page is RenderBox && page.hasSize ? page.size.height : null;
  }

  // ------------------------------------------------------------------- place

  void _onTarget() {
    final target = _nav.readerTarget.value;
    if (target == null) return;
    _goTo(target.surah, target.ayah, word: target.word);
    _nav.readerTarget.value = null;
  }

  /// Shows [ayah] at the top. With [word], also selects and opens that word;
  /// without, nothing stays selected.
  void _goTo(int surah, int ayah, {int? word}) {
    final jump = ++_jumps;
    if (_place == null) _surah = _repo.meta(surah);
    final loaded = _repo.surahIfLoaded(surah);
    if (loaded != null) {
      _show(loaded, ayah, word);
    } else {
      _repo.surah(surah).then((surah) {
        if (mounted && jump == _jumps) _show(surah, ayah, word);
      });
    }
  }

  void _show(Surah surah, int ayah, int? word) {
    final number = ayah.clamp(1, surah.ayahs.length);
    final words = surah.ayah(number).words;
    final target = word == null ? null : words[word.clamp(1, words.length) - 1];
    void change() {
      _place = ReaderPlace(surah, ayah: number, word: target?.loc.word);
      _surah = surah.meta;
      _surahsOpen = false;
      _ayah.value = number;
    }

    _ready ? setState(change) : change();
    if (target == null) {
      _words.close();
    } else {
      _words.open(target);
      if (_ready) _clearOfSheet(target.loc, always: false);
    }
  }

  /// The surah on the page again, in the other language. It is the same place:
  /// nothing is scrolled, opened or closed. One that is still being read comes
  /// in the right language by itself.
  @override
  void onDataLanguage() {
    final number = _place?.surah.meta.number;
    if (number == null) return;
    void show(Surah surah) {
      if (!mounted || _place!.surah.meta.number != number) return;
      setState(() => _place = _place!.inSurah(surah));
    }

    final loaded = _repo.surahIfLoaded(number);
    if (loaded != null) {
      show(loaded);
    } else {
      _repo.surah(number).then(show).ignore(); // the old one stays
    }
  }

  void _onRest(int top, int current) {
    _ayah.value = current;
    _top = top;
    if (_isReading) _savePlace(_surah.number, top);
  }

  void _savePlace(int surah, int ayah) {
    final settings = _store.settings.value;
    if (settings.lastSurah == surah && settings.lastAyah == ayah) return;
    _store.updateSettings((s) => s.copyWith(lastSurah: surah, lastAyah: ayah));
  }

  /// The user stays at the place he visited: from now on he reads there.
  void _onVisit() {
    if (_nav.isVisit.value) return;
    setState(() {
      _isReading = true;
      _placeBefore = null;
    });
    final place = _place;
    if (place != null) _savePlace(_surah.number, _top ?? place.ayah);
  }

  /// The visit is over: he reads where he did before.
  void _onClosed() {
    final before = _placeBefore;
    if (before != null) _savePlace(before.$1, before.$2);
  }

  // ------------------------------------------------------------------- words

  bool _canCollect(Word word) {
    final lemma = _repo.lemmaOf(word);
    return lemma != null && !_store.markOf(lemma).collected;
  }

  void _collect(Word word) {
    final lemma = _repo.lemmaOf(word)!;
    final before = _store.entryOf(lemma);
    _store.collect(lemma, at: word.loc);
    UndoBar.tell(
      context,
      () => l10n.common.collectedNow,
      word: AppScope.of(context).script.plainTextOf(word),
      onUndo: () => _store.restore(lemma, before),
    );
  }

  /// A tap opens the word, or closes it when it is the open one.
  void _tap(Word word) {
    if (_words.word?.loc == word.loc) {
      _words.close();
      return;
    }
    _open(word);
    if (_store.settings.value.collectOnTap && _canCollect(word)) _collect(word);
  }

  /// A long press collects without opening. A word that cannot be collected
  /// (any more) opens.
  void _hold(Word word) => _canCollect(word) ? _collect(word) : _open(word);

  void _open(Word word) {
    if (_surahsOpen) setState(() => _surahsOpen = false); // it covers the word pane
    final wasOpen = _words.word != null;
    _words.open(word);
    _clearOfSheet(word.loc, always: !wasOpen);
  }

  /// Once the sheet has its room: scrolls the word clear of it. [share] is
  /// the part of the page it had before the window changed.
  void _clearOfSheet(WordLoc loc, {required bool always, double? share}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _words.word?.loc != loc || WindowClass.of(context).hasWordPane) return;
      final height = _pageHeight;
      if (height == null) return;
      _text.currentState?.showWord(
        loc,
        // The sheet may have been dragged higher, but never opens lower.
        covered: math.max(
          share == null ? _sheetHeight.value : share * height,
          WordSheet.openExtent * height,
        ),
        always: always,
        resized: share != null,
      );
    });
  }

  // ------------------------------------------------------------------ surahs

  void _toggleSurahs() {
    // Below 760 the list takes the whole page, so the sheet has to go.
    if (!WindowClass.of(context).hasWordPane) _words.close();
    setState(() => _surahsOpen = !_surahsOpen);
  }

  void _closeSurahs() {
    if (_surahsOpen) setState(() => _surahsOpen = false);
  }

  void _pick(int surah, int? ayah) {
    // The surah being read stays where it is; its row says so.
    if (ayah == null && surah == _surah.number) {
      _closeSurahs();
    } else {
      _nav.stay();
      _goTo(surah, ayah ?? 1);
    }
  }

  Widget _surahs({required bool asPage}) => FocusTraversalGroup(
    child: SurahList(
      current: _surah.number,
      ayah: _ayah,
      onPick: _pick,
      onBack: asPage ? _closeSurahs : null,
    ),
  );

  // ---------------------------------------------------------------- building

  @override
  Widget build(BuildContext context) {
    final place = _place;
    final window = WindowClass.of(context);
    final hasListPane = WindowClass.readerHasListPane(MediaQuery.widthOf(context));
    final surahsCover = _surahsOpen && !hasListPane;
    if (window.hasWordPane && _sheetHeight.value > 0) {
      // The window grew: there is no sheet any more.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && WindowClass.of(this.context).hasWordPane) _sheetHeight.value = 0;
      });
    }

    final text = place == null
        ? const SizedBox.expand()
        : ReaderText(
            key: _text,
            place: place,
            settings: _settings,
            words: _words,
            covered: _sheetHeight,
            isCut: _isCut,
            onTap: _tap,
            onHold: _hold,
            onCollect: (word) {
              if (_canCollect(word)) _collect(word);
            },
            onRest: _onRest,
            onScroll: () => _isReading = true,
          );
    final reader = FocusTraversalGroup(
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final gutter = ReaderMetrics.gutterFor(window, constraints.maxWidth);
            return UndoBarRegion(
              gutter: gutter,
              child: Column(
                children: [
                  ReaderBar(
                    surah: _surah,
                    settings: _settings,
                    gutter: gutter,
                    isVisit: _nav.isVisit.value,
                    isCut: _isCut,
                    onSurahs: hasListPane ? null : _toggleSurahs,
                    onTranslation: () => _store.updateSettings(
                      (s) => s.copyWith(showTranslation: !s.showTranslation),
                    ),
                    onGloss: () =>
                        _store.updateSettings((s) => s.copyWith(showGloss: !s.showGloss)),
                  ),
                  Expanded(child: text),
                ],
              ),
            );
          },
        ),
      ),
    );

    return PopScope(
      canPop: !surahsCover,
      onPopInvokedWithResult: (didPop, _) {
        didPop ? _onClosed() : _closeSurahs();
      },
      child: Row(
        key: _page,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasListPane) ...[
            SizedBox(width: WindowClass.listPaneWidth - 1, child: _surahs(asPage: false)),
            const Hairline.vertical(),
          ],
          Expanded(
            key: const ValueKey('reader'),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ExcludeFocus(excluding: surahsCover && !window.hasWordPane, child: reader),
                if (!window.hasWordPane) ...[
                  if (surahsCover) StandingRoom(child: _surahs(asPage: true)),
                  WordSheet(controller: _words, onHeight: (height) => _sheetHeight.value = height),
                ],
              ],
            ),
          ),
          if (window.hasWordPane)
            SizedBox(
              width: window.wordPaneWidth,
              child: Row(
                children: [
                  const Hairline.vertical(),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ExcludeFocus(
                          excluding: surahsCover,
                          // Not "Tap a word" for a moment before the word is there.
                          child: place == null
                              ? ColoredBox(color: AppColors.of(context).surface)
                              : WordPanel(controller: _words),
                        ),
                        SlideOver(isOpen: surahsCover, child: _surahs(asPage: true)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
