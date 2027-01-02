import 'package:flutter/foundation.dart';

import '../../core/core.dart';

/// Where the word in the panel was opened from.
enum WordOrigin {
  reader,

  /// A row in the Library. The row already shows the meaning, so nothing
  /// starts hidden.
  library,

  /// A row on the root page. Nothing starts hidden.
  rootPage,

  /// A form in the word panel itself.
  form,

  /// A row of "Worth another look" on Statistics. The row gives no answer, so
  /// the word opens hidden, as from the reader; unlike there, its heading
  /// leads to the ayah.
  statistics,
}

/// The selected word, what is still hidden about it (design spec, section 8),
/// and what the user can do with it.
///
/// Each screen that shows words has one, gives it to its [WordPanel] or
/// `WordSheet`, and listens to it to draw the selection. It notifies when the
/// word, what is hidden, [showsPieceNotes] or [isEditing] changes, and when
/// [word] is read again in another language; for the flags listen to
/// `store.watch(lemma)`.
class WordController extends ChangeNotifier {
  WordController({required this.repo, required this.store}) {
    _selfTest = store.settings.value.selfTest;
    _pieceMeanings = store.settings.value.pieceMeanings;
    store.settings.addListener(_onSettings);
    repo.language.addListener(_onDataLanguage);
  }

  final QuranRepo repo;
  final UserStore store;

  Word? _word;
  WordOrigin _origin = WordOrigin.reader;

  /// Answers of the current word that have not been revealed. Counts only
  /// while "Guess first" is on.
  final Set<Flag> _guessing = {};
  bool _translationsShown = false;
  bool _grammarShown = false;
  late bool _selfTest;
  late bool _pieceMeanings;
  bool _disposed = false;
  VoidCallback? _saveNote;

  /// The selected occurrence, or null.
  Word? get word => _word;
  WordOrigin get origin => _origin;

  /// The dictionary word of [word]; null without a word, and for the
  /// disconnected letters.
  Lemma? get lemma {
    final word = _word;
    return word == null ? null : repo.lemmaOf(word);
  }

  void _onSettings() {
    final Settings(:selfTest, :pieceMeanings) = store.settings.value;
    if (selfTest == _selfTest && pieceMeanings == _pieceMeanings) return;
    _selfTest = selfTest;
    _pieceMeanings = pieceMeanings;
    notifyListeners();
  }

  /// The Quran data is in another language: the same word again, with what it
  /// means there. All the rest stays as it is.
  Future<void> _onDataLanguage() async {
    final loc = _word?.loc;
    if (loc == null) return;
    final Word again;
    try {
      again = repo.wordIfLoaded(loc) ?? await repo.wordAt(loc);
    } on Object catch (e) {
      debugPrint('Mufradat: $loc could not be read again: $e');
      return;
    }
    if (_disposed || _word?.loc != loc || identical(_word, again)) return;
    _word = again;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _saveNote = null; // the field saves itself when it leaves the screen
    repo.language.removeListener(_onDataLanguage);
    store.settings.removeListener(_onSettings);
    super.dispose();
  }

  // -------------------------------------------------------------- selection

  /// Selects [word] and decides what starts hidden: everything that applies,
  /// except for a remembered word or one opened from a list that already
  /// shows the answers (the Library, the root page; not Statistics, whose rows
  /// show none). A note being edited is saved first. Opening the word
  /// that is already open changes nothing.
  void open(Word word, {WordOrigin origin = WordOrigin.reader}) {
    if (_word?.loc == word.loc && _origin == origin) return;
    endEditing();
    _word = word;
    _origin = origin;
    _translationsShown = false;
    _grammarShown = false;
    _guessing.clear();
    final lemma = repo.lemmaOf(word);
    final revealed =
        lemma == null ||
        origin == WordOrigin.library ||
        origin == WordOrigin.rootPage ||
        store.markOf(lemma).remembered;
    if (!revealed) {
      final mark = store.markOf(lemma);
      _guessing.addAll(Flag.values.where(mark.applicable));
    }
    notifyListeners();
  }

  /// Clears the selection.
  void close() {
    if (_word == null) return;
    endEditing();
    _word = null;
    _guessing.clear();
    notifyListeners();
  }

  // ------------------------------------------------------------ guess first

  /// Whether the answer to [flag] is still hidden. False for a flag that does
  /// not apply to the word.
  bool isHidden(Flag flag) => _selfTest && _guessing.contains(flag);

  /// Whether anything is still hidden.
  bool get isGuessing => _selfTest && _guessing.isNotEmpty;

  /// Shows the answer to [flag]. Never changes a flag.
  void reveal(Flag flag) {
    if (_guessing.remove(flag)) notifyListeners();
  }

  void revealAll() {
    if (_guessing.isEmpty) return;
    _guessing.clear();
    notifyListeners();
  }

  /// Whether the breakdown says what a harf or a pronoun means.
  bool get showsPieceNotes => _pieceMeanings;

  /// Whether the grammar is on show. It gives no answer away, so the user can
  /// open it while guessing.
  bool get showsGrammar => !isGuessing || _grammarShown;

  void showGrammar() {
    if (_grammarShown) return;
    _grammarShown = true;
    notifyListeners();
  }

  /// Whether the dictionary word and the forms are on show: only after root
  /// and family, which they would give away.
  bool get showsForms => !isHidden(Flag.root) && !isHidden(Flag.family);

  /// Whether the reader veils the translation of [ayah]: while the meaning is
  /// hidden, for every ayah with the selected dictionary word. A word without
  /// a root (مِن) is everywhere, so there only its own ayah counts.
  bool hidesTranslationOf(Ayah ayah) {
    final word = _word;
    if (word == null || _translationsShown || !isHidden(Flag.meaning)) return false;
    if (ayah.surah == word.loc.surah && ayah.number == word.loc.ayah) return true;
    return repo.lemmaOf(word)!.hasRoot && ayah.words.any((w) => w.lemmaId == word.lemmaId);
  }

  /// Whether the reader shows "· · ·" for the gloss of [word]: while the
  /// meaning is hidden, for every occurrence of the selected dictionary word.
  bool hidesGlossOf(Word word) =>
      isHidden(Flag.meaning) && word.hasLemma && word.lemmaId == _word?.lemmaId;

  /// The "Show" link on a veil: brings back every translation, and nothing
  /// else, until another word is selected.
  void showTranslations() {
    if (_translationsShown) return;
    _translationsShown = true;
    notifyListeners();
  }

  // ---------------------------------------------------------------- actions
  //
  // Each acts on the selected word and returns the way back: a callback that
  // restores its whole earlier record. Give that to `UndoBar.tell`.

  VoidCallback _act(void Function(Lemma lemma, WordLoc at) action) {
    final word = _word;
    final lemma = this.lemma;
    if (word == null || lemma == null) return () {};
    final before = store.entryOf(lemma);
    action(lemma, word.loc);
    return () => store.restore(lemma, before);
  }

  VoidCallback collect() => _act((lemma, at) => store.collect(lemma, at: at));

  /// Flips [flag]. Collects the word first if needed.
  VoidCallback toggleFlag(Flag flag) => _act((lemma, at) => store.toggleFlag(lemma, flag, at: at));

  VoidCallback markRemembered() => _act((lemma, at) => store.setRemembered(lemma, true, at: at));

  VoidCallback backToLearning() => _act((lemma, _) => store.setRemembered(lemma, false));

  VoidCallback remove() => _act((lemma, _) => store.remove(lemma));

  // ----------------------------------------------------------- note editing

  /// Whether a note in the panel is being edited. `WordSheet` grows to its
  /// full height for that.
  bool get isEditing => _saveNote != null;

  /// Called by a note when it becomes a field. [save] must store the text and
  /// turn the field back into a note.
  void beginEditing(VoidCallback save) {
    if (_saveNote == save) return;
    _saveNote?.call();
    _saveNote = save;
    notifyListeners();
  }

  /// Saves and closes the note being edited. False if there was none, so back
  /// handlers can write `if (!controller.endEditing()) controller.close();`.
  bool endEditing() {
    final save = _saveNote;
    if (save == null) return false;
    _saveNote = null;
    save();
    notifyListeners();
    return true;
  }
}
