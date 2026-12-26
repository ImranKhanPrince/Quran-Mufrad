/// The hidden text the searches of the Dictionary and the Library look through,
/// and the rules they share.
library;

import 'grammar.dart';
import 'models.dart';

/// For every dictionary word the spellings it has in the Quran and the English
/// words that translate it. Lists are indexed by [Lemma.id].
///
/// The full index is an asset made by tool/search_index.py, see
/// `QuranRepo.loadSearchIndex`. [SearchIndex.basic] stands in for it until it
/// is there; it knows only the dictionary words and their glosses.
class SearchIndex {
  const SearchIndex._(
    this.forms,
    this.looseForms,
    this.meanings,
    this.functionWords, [
    this.names = const {},
  ]);

  /// The index as it is stored. What its [looseForms] need is done later, in
  /// slices, by [SearchIndex.withLooseForms].
  factory SearchIndex.fromJson(Object? json) {
    final data = json as Map<String, dynamic>;
    return SearchIndex._(
      [for (final f in data['forms'] as List) ' $f '],
      const [],
      [for (final w in data['words'] as List) ' $w '],
      {for (final w in data['skip'] as List) w as String},
      {for (final w in data['names'] as List) w as String},
    );
  }

  /// An index made on the spot from what is always in memory.
  factory SearchIndex.basic(List<Lemma> lemmas) {
    final forms = [
      for (final l in lemmas)
        ' ${[l.text, l.imperfect, l.imperative].where((f) => f.isNotEmpty).map(foldArabic).join(' ')} ',
    ];
    return SearchIndex._(
      forms,
      [for (final f in forms) withoutHamza(f)],
      [for (final l in lemmas) ' ${englishWords(l.gloss).join(' ')} '],
      const {'to', 'he', 'she', 'it', 'they', 'the', 'a', 'an', 'is', 'was', 'will', 'has', 'and'},
    );
  }

  /// Spellings between spaces, folded by [foldArabic]: " كتب كتاب الكتب ". The
  /// dictionary word itself is the first.
  final List<String> forms;

  /// [forms] without the difference between hamza and alif.
  final List<String> looseForms;

  /// English words between spaces, each with how often it translates the word
  /// if that is more than once, most first: " book=203 record=9 decree ". Those
  /// that stand for few of its places are left out, and the English name of a
  /// person or a book is added: " musa=136 moses=136 ".
  final List<String> meanings;

  /// Words like "to" and "he", which are left out of [meanings] unless a word
  /// means just that.
  final Set<String> functionWords;

  /// The words of [meanings] that are names, in lower case as there.
  final Set<String> names;

  SearchIndex withLooseForms(List<String> looseForms) =>
      SearchIndex._(forms, looseForms, meanings, functionWords, names);
}

final _notInWord = RegExp('[^a-z0-9]+');

/// The words of an English [text], folded.
List<String> englishWords(String text) =>
    foldForSearch(text).split(_notInWord).where((w) => w.isNotEmpty).toList();

/// How the Dictionary and the Library read what was typed. What each of them
/// does with it, and in which order, is its own affair.
abstract final class SearchRules {
  static final _arabic = RegExp('[\u0621-\u064A]');
  static final _seatAtEnd = RegExp(r'(?<=^.)ئ$');
  static final _joined = RegExp('^[وف]');
  static final _attached = RegExp('^[بكلس]');
  static final _article = RegExp('^ال|^ل(?=ل)');

  /// The article after ل has lost its alif: للقلم is ل, ال and قلم.
  static final _articleAfterLam = RegExp('^ا?ل');

  /// Fewer letters than this are the start of too many words, and are never
  /// looked for inside one.
  static const int fewLetters = 3;

  /// Whether [folded], as [foldForSearch] or [foldArabic] gives it, is Arabic.
  static bool isArabic(String folded) => _arabic.hasMatch(folded);

  /// [typed] with شيء for شئ, as it is often typed.
  static String withLastHamza(String typed) => typed.replaceFirst(_seatAtEnd, 'يء');

  /// [typed], folded, without one, two or three prefixes, as long as three
  /// letters are left: "والكتاب", "الكتاب", "كتاب". A caller takes the first that
  /// is a word: "لليل" gives "ليل" before it could lose its own lam.
  static List<String> withoutPrefixes(String typed) {
    final out = <String>[];
    var rest = typed;
    var afterLam = false;
    for (final prefix in [_joined, _attached, null]) {
      final next = rest.replaceFirst(prefix ?? (afterLam ? _articleAfterLam : _article), '');
      if (next.length < fewLetters) break;
      afterLam = prefix == _attached && rest.startsWith('ل');
      if (next != rest) out.add(rest = next);
    }
    return out;
  }

  /// The English [typed] without words like "to" and "he", unless there are no
  /// others.
  static List<String> tellingWords(List<String> typed, SearchIndex index) {
    final telling = [
      for (final w in typed)
        if (!index.functionWords.contains(w)) w,
    ];
    return telling.isEmpty ? typed : telling;
  }

  /// Whether the last of the English [words] may be the start of a longer one
  /// at once: "in" is not the start of "invoke", unless nothing else is meant.
  static bool mayBeStart(List<String> words) => words.isNotEmpty && words.last.length > 2;

  /// Where [word] stands in [meanings], one of [SearchIndex.meanings], or -1:
  /// as a whole word, or with [starts] at the start of one.
  static int meaningAt(String meanings, String word, {required bool starts}) {
    var at = meanings.indexOf(' $word');
    while (!starts && at >= 0 && !_endsWord(meanings, at + 1 + word.length)) {
      at = meanings.indexOf(' $word', at + 1);
    }
    return at;
  }

  /// "believe=242 " or "decree "
  static bool _endsWord(String text, int at) {
    final unit = text.codeUnitAt(at);
    return unit == 0x20 || unit == 0x3D;
  }
}
