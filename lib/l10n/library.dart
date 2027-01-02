/// Text of the Library, the page of a root, and the marks.
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/user_store.dart' show Flag;
import 'common.dart';

abstract interface class LibraryText {
  // ---------------------------------------------------------------- controls

  /// The title over the list of words, and over that of roots.
  String get myWords;
  String get myRoots;

  /// The two sides of the switch between the lists. [rootsView] also names the
  /// way back from a root page.
  String get wordsView;
  String get rootsView;

  /// What the search field of the Library looks through.
  String get searchHint;

  /// The status filter that leaves every word in.
  String get allStatus;

  /// Before the filters for what a word does not have yet. [missingShort] is for
  /// a row of chips that has no room for [missing].
  String get missing;
  String get missingShort;

  /// The number on a filter.
  String filterCount(int n);

  /// Over the list on the desktop: which words it shows. [status] is the chosen
  /// status, null for all words; [missing] what they all lack.
  String listTitle({required String? status, required List<Flag> missing});

  /// Over the list of roots on the desktop.
  String get allRoots;

  /// The order of the list.
  String get newestFirst;

  /// "14 words from 11 roots"; without roots just the words.
  String summary(int words, int roots);

  // -------------------------------------------------------------------- rows

  /// Part of the line under a word: "Family IV · verb · remembered".
  String get rememberedInLine;

  /// Part of that line, for two entries that look alike.
  String get listedTwice;

  /// Under a root: how many of its words are collected.
  String collectedOfRoot(int collected, int total);

  // ------------------------------------------------------------ empty states

  String get noMatch;
  String get clearFilters;
  String get noWords;
  String get noRoots;

  // --------------------------------------------------------------- root note

  /// For screen readers: the note on a root, which a tap edits.
  String spokenRootNote(String note);

  // ------------------------------------------------------------------ hidden

  /// On a veil over an answer.
  String get tapToReveal;

  /// Under it, for a root that is known from another word.
  String get metBefore;

  // --------------------------------------------------------------- the marks

  String get marksKeyTitle;
  String get keyAllKnown;
  String get keyNoneKnown;
  String get keyNoFamily;
  String get keyMetRoot;
  String get holdToCollect;

  /// For screen readers, what a mark says.
  String get spokenRemembered;

  /// [flags] are those that apply to the word, each with whether it is known.
  String spokenLearning(List<(Flag, bool)> flags);
  String get spokenNotCollected;
  String get spokenMetRoot;
}

final class LibraryEn implements LibraryText {
  const LibraryEn();

  static const _common = CommonEn();

  @override
  String get myWords => 'My words';
  @override
  String get myRoots => 'My roots';
  @override
  String get wordsView => 'Words';
  @override
  String get rootsView => 'Roots';
  @override
  String get searchHint => 'Arabic, meaning or root';
  @override
  String get allStatus => 'All';
  @override
  String get missing => 'Missing';
  @override
  String get missingShort => 'Missing';
  @override
  String filterCount(int n) => '$n';
  @override
  String listTitle({required String? status, required List<Flag> missing}) => [
    status ?? 'All words',
    if (missing.isNotEmpty) 'missing ${_common.list(missing.map(_common.flagInSentence).toList())}',
  ].join(' · ');
  @override
  String get allRoots => 'All roots';
  @override
  String get newestFirst => 'Newest first';
  @override
  String summary(int words, int roots) => roots == 0
      ? _common.words(words).text
      : '${_common.words(words).text} from ${_common.roots(roots).text}';

  @override
  String get rememberedInLine => 'remembered';
  @override
  String get listedTwice => 'listed twice';
  @override
  String collectedOfRoot(int collected, int total) =>
      '$collected of ${_common.words(total).text} collected';

  @override
  String get noMatch => 'No words match.';
  @override
  String get clearFilters => 'Clear filters';
  @override
  String get noWords => 'Words you collect while reading appear here.';
  @override
  String get noRoots => 'Roots appear here once you collect a word.';

  @override
  String spokenRootNote(String note) => 'Root note: $note. Edit';

  @override
  String get tapToReveal => 'Tap to reveal';
  @override
  String get metBefore => 'Met before';

  @override
  String get marksKeyTitle => 'The marks, always root, family, meaning';
  @override
  String get keyAllKnown => 'Root, family and meaning known';
  @override
  String get keyNoneKnown => 'Learning, none known yet';
  @override
  String get keyNoFamily => 'Family does not apply';
  @override
  String get keyMetRoot => 'Not collected, but you have met its root';
  @override
  String get holdToCollect => 'Hold a word to collect it';

  @override
  String get spokenRemembered => 'Remembered.';
  @override
  String spokenLearning(List<(Flag, bool)> flags) {
    final parts = _common.list([
      for (final (flag, known) in flags)
        '${_common.flagInSentence(flag)} ${known ? 'known' : 'not yet'}',
    ]);
    return 'Learning. ${_common.sentence(parts)}.';
  }

  @override
  String get spokenNotCollected => 'Not collected.';
  @override
  String get spokenMetRoot => 'Not collected. You have met its root.';
}

final class LibraryBn implements LibraryText {
  const LibraryBn();

  static const _common = CommonBn();

  @override
  String get myWords => 'আমার শব্দ';
  @override
  String get myRoots => 'আমার মূল';
  @override
  String get wordsView => 'শব্দ';
  @override
  String get rootsView => 'মূল';
  @override
  String get searchHint => 'আরবি, অর্থ বা মূল';
  @override
  String get allStatus => 'সব';
  @override
  String get missing => 'এখনো অজানা';
  @override
  String get missingShort => 'অজানা';
  @override
  String filterCount(int n) => _common.number(n);
  @override
  String listTitle({required String? status, required List<Flag> missing}) => [
    status ?? 'সব শব্দ',
    if (missing.isNotEmpty)
      '${_common.and(missing.map(_common.flagInSentence).toList())} এখনো অজানা',
  ].join(' · ');
  @override
  String get allRoots => 'সব মূল';
  @override
  String get newestFirst => 'নতুনগুলো আগে';
  @override
  String summary(int words, int roots) => roots == 0
      ? _common.words(words).text
      : '${_common.roots(roots).number} মূলের ${_common.words(words).text}';

  @override
  String get rememberedInLine => 'মুখস্থ';
  @override
  String get listedTwice => 'দুবার আছে';
  @override
  String collectedOfRoot(int collected, int total) =>
      '${_common.words(total).number} শব্দের ${_common.words(collected).number} সংগ্রহে';

  @override
  String get noMatch => 'কোনো শব্দ মেলেনি।';
  @override
  String get clearFilters => 'ফিল্টার তুলে দিন';
  @override
  String get noWords => 'পড়ার সময় যে শব্দ সংগ্রহে রাখবেন, তা এখানে থাকবে।';
  @override
  String get noRoots => 'একটি শব্দ সংগ্রহে রাখলে তার মূল এখানে থাকবে।';

  @override
  String spokenRootNote(String note) {
    // A note that ends its own sentence needs no danda behind it.
    final stop = note.endsWith('।') || note.endsWith('.') || note.endsWith('?') ? '' : '।';
    return 'মূলের নোট: $note$stop বদলাতে চাপুন';
  }

  @override
  String get tapToReveal => 'দেখতে চাপুন';
  @override
  String get metBefore => 'আগে দেখা';

  @override
  String get marksKeyTitle => 'চিহ্নের ক্রম: মূল, বাব, অর্থ';
  @override
  String get keyAllKnown => 'মূল, বাব ও অর্থ জানা';
  @override
  String get keyNoneKnown => 'শিখছি, এখনো কোনোটি জানা নয়';
  @override
  String get keyNoFamily => 'বাব প্রযোজ্য নয়';
  @override
  String get keyMetRoot => 'সংগ্রহে নেই, তবে মূল আগে দেখেছেন';
  @override
  String get holdToCollect => 'সংগ্রহে রাখতে শব্দটি চেপে ধরুন';

  @override
  String get spokenRemembered => 'মুখস্থ।';
  @override
  String spokenLearning(List<(Flag, bool)> flags) {
    final parts = _common.list([
      for (final (flag, known) in flags)
        '${_common.flagInSentence(flag)} ${known ? 'জানা' : 'এখনো অজানা'}',
    ]);
    return 'শিখছি। $parts।';
  }

  @override
  String get spokenNotCollected => 'সংগ্রহে নেই।';
  @override
  String get spokenMetRoot => 'সংগ্রহে নেই। এর মূল আগে দেখেছেন।';
}
