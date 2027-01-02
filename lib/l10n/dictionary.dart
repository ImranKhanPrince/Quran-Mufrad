/// Text of the Dictionary and the list of all places of a word.
///
/// How to add one: docs/design/l10n.md.
library;

import 'common.dart';

abstract interface class DictionaryText {
  // ------------------------------------------------------------------ the list

  /// The two orders of the list, as segments and as rows of the desktop pane.
  String get orderAlphabetical;
  String get orderMostUsed;

  /// The hint of the search field.
  String get searchHint;

  /// How many roots are listed: the line over the list and under a letter.
  String roots(int n);

  /// What a search found: roots, and words that have no root.
  String found({required int roots, required int words});

  /// When a search finds nothing.
  String get noMatch;

  /// For screen readers: one letter of the strip or the grid.
  String letterSpoken(String letter);

  // --------------------------------------------------------- the rows of roots

  /// "879× · 15 words · 4 collected"
  String rootFigures({required int uses, required int words, required int collected});

  /// The same for screen readers.
  String rootFiguresSpoken({required int uses, required int words, required int collected});

  /// "77× · proper noun": the line of a word that has no root.
  String wordFigures(int uses, String kind);

  /// The same for screen readers.
  String wordFiguresSpoken(int uses, String kind);

  /// The word that a search found and the meaning shown does not have, after
  /// that meaning or alone.
  String alsoMatched(String word, {required bool afterGloss});

  /// For screen readers, after a root.
  String get rootKnown;
  String get rootNotKnown;

  /// For screen readers: a whole row of a root. [word] is the one a search
  /// found it through, [state] is [rootKnown], [rootNotKnown] or empty.
  String rootRowSpoken({
    required String root,
    String? word,
    required String meanings,
    required String figures,
    required String state,
  });

  /// For screen readers: a whole row of a word without a root, with what its
  /// mark says.
  String wordRowSpoken({
    required String word,
    required String meanings,
    required String figures,
    required String mark,
  });

  // ------------------------------------------------- the places of one word

  /// "537 places in the Quran"
  String placesInQuran(int n);

  /// For screen readers: the link to the page of [root], its letters apart.
  String openRootPage(String root);
}

final class DictionaryEn implements DictionaryText {
  const DictionaryEn();

  static const _common = CommonEn();

  @override
  String get orderAlphabetical => 'A to Z';
  @override
  String get orderMostUsed => 'Most used';
  @override
  String get searchHint => 'Root, word or meaning';
  @override
  String roots(int n) => _common.roots(n).text;
  @override
  String found({required int roots, required int words}) => [
    if (roots > 0 || words == 0) this.roots(roots),
    if (words > 0) _common.words(words).text,
  ].join(' · ');
  @override
  String get noMatch => 'No root or word matches.';
  @override
  String letterSpoken(String letter) => 'Letter $letter';

  @override
  String rootFigures({required int uses, required int words, required int collected}) => [
    _common.times(uses),
    _common.words(words).text,
    if (collected > 0) '$collected collected',
  ].join(' · ');
  @override
  String rootFiguresSpoken({required int uses, required int words, required int collected}) =>
      rootFigures(uses: uses, words: words, collected: collected);
  @override
  String wordFigures(int uses, String kind) => '${_common.times(uses)} · $kind';
  @override
  String wordFiguresSpoken(int uses, String kind) => wordFigures(uses, kind);
  @override
  String alsoMatched(String word, {required bool afterGloss}) =>
      afterGloss ? ', also “$word”' : 'also “$word”';
  @override
  String get rootKnown => 'Root known.';
  @override
  String get rootNotKnown => 'Root not known yet.';
  @override
  String rootRowSpoken({
    required String root,
    String? word,
    required String meanings,
    required String figures,
    required String state,
  }) => [root, ?word, meanings, figures, state].join('. ');
  @override
  String wordRowSpoken({
    required String word,
    required String meanings,
    required String figures,
    required String mark,
  }) => '$word. $meanings. $figures. $mark';

  @override
  String placesInQuran(int n) => '${_common.places(n).text} in the Quran';
  @override
  String openRootPage(String root) => 'Open root page, $root';
}

final class DictionaryBn implements DictionaryText {
  const DictionaryBn();

  static const _common = CommonBn();

  @override
  String get orderAlphabetical => 'আরবি বর্ণক্রম';
  @override
  String get orderMostUsed => 'বেশি ব্যবহৃত';
  @override
  String get searchHint => 'আরবি, অর্থ বা মূল';
  @override
  String roots(int n) => n == 0 ? 'কোনো মূল নেই' : _common.roots(n).text;
  @override
  String found({required int roots, required int words}) => [
    if (roots > 0 || words == 0) this.roots(roots),
    if (words > 0) _common.words(words).text,
  ].join(' · ');
  @override
  String get noMatch => 'কোনো মূল বা শব্দ মেলেনি।';
  @override
  String letterSpoken(String letter) => 'অক্ষর $letter';

  List<String> _rootFigures(int uses, int words, int collected) => [
    _common.uses(uses).text,
    _common.words(words).text,
    if (collected > 0) '${_common.number(collected)}টি সংগ্রহে',
  ];

  /// A row that is too narrow for the line takes a second one, and breaks it
  /// after a dot, not inside a fact: the other spaces do not break.
  static String _facts(List<String> facts) =>
      [for (final fact in facts) fact.replaceAll(' ', '\u00A0')].join('\u00A0· ');

  @override
  String rootFigures({required int uses, required int words, required int collected}) =>
      _facts(_rootFigures(uses, words, collected));
  @override
  String rootFiguresSpoken({required int uses, required int words, required int collected}) =>
      _rootFigures(uses, words, collected).join(', ');
  @override
  String wordFigures(int uses, String kind) =>
      '${_common.uses(uses).text.replaceAll(' ', '\u00A0')}\u00A0· $kind';
  @override
  String wordFiguresSpoken(int uses, String kind) => '${_common.uses(uses).text}, $kind';
  @override
  String alsoMatched(String word, {required bool afterGloss}) =>
      afterGloss ? ', এ ছাড়া “$word”' : 'এ ছাড়া “$word”';
  @override
  String get rootKnown => 'মূল জানা।';
  @override
  String get rootNotKnown => 'মূল এখনো অজানা।';

  /// The parts of a row one after the other, each ended by a danda that it
  /// does not have yet. Empty parts are left out.
  static String _sentences(List<String> parts) {
    final said = [
      for (final part in parts)
        if (part.isNotEmpty) part,
    ];
    return [
      for (final (i, part) in said.indexed)
        if (i == said.length - 1) part else if (part.endsWith('।')) '$part ' else '$part। ',
    ].join();
  }

  @override
  String rootRowSpoken({
    required String root,
    String? word,
    required String meanings,
    required String figures,
    required String state,
  }) => _sentences([root, ?word, meanings, figures, state]);
  @override
  String wordRowSpoken({
    required String word,
    required String meanings,
    required String figures,
    required String mark,
  }) => _sentences([word, meanings, figures, mark]);

  @override
  String placesInQuran(int n) => 'কুরআনে ${_common.number(n)}টি জায়গায় আছে';
  @override
  String openRootPage(String root) => 'মূলের পাতা খুলুন: $root';
}
