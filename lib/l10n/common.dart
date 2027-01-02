/// Text that more than one area uses: numbers, counted things, lists, dates,
/// the names of the three marks, and the buttons that are everywhere.
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/user_store.dart' show Flag;
import '../core/word_stage.dart' show WordStage;

/// A number with what it counts: "9" and " words", "৯টি" and " শব্দ".
///
/// Most places want [text]. Where the number is drawn bolder than its unit,
/// [number] and [rest] are the two spans; an ending that belongs to the number
/// is in [number], and the space is in [rest].
final class Counted {
  const Counted(this.number, this.rest);

  final String number;
  final String rest;

  String get text => '$number$rest';

  @override
  String toString() => text;
}

abstract interface class CommonText {
  // ----------------------------------------------------------------- numbers

  /// [n] with its thousands apart: "1,651", "77,429".
  String number(int n);

  /// [text] with its digits as the language writes them, and nothing else
  /// changed: for a number that is not grouped, or a place such as "2:255".
  String digits(String text);

  /// "90%".
  String percent(int n);

  /// A place in the Quran, "2:255".
  String place(int surah, int ayah);

  /// "90×", for a column of numbers and where room is short. In a sentence
  /// and for screen readers use [uses].
  String times(int n);

  /// "3 of 20": which one of how many, or how many of how many, where room is
  /// short. Write a whole sentence of its own where it is read as one.
  Counted ofTotal(int n, int total);

  // ----------------------------------------------------------- counted things

  Counted words(int n);
  Counted roots(int n);

  /// Places in the Quran where a word occurs.
  Counted places(int n);

  /// How often a word or a root occurs.
  Counted uses(int n);
  Counted ayahs(int n);
  Counted minutes(int n);
  Counted hours(int n);
  Counted days(int n);
  Counted months(int n);

  /// Graded cards: "74 reviews".
  Counted reviews(int n);

  // ------------------------------------------------------- lists and sentences

  /// "root, family and meaning".
  String and(List<String> items);

  /// "root, family, meaning": a plain row of things.
  String list(List<String> items);

  /// [text] as the beginning of a sentence. Bangla has no capitals, so never
  /// call `toUpperCase` on a text of the app.
  String sentence(String text);

  // ------------------------------------------------------------------- dates

  /// "2 January 2027".
  String date(DateTime day);

  /// "2 Jan", for charts.
  String dateShort(DateTime day);

  /// "30 December", for a day of the last weeks.
  String dayMonth(DateTime day);

  /// "Sat", for charts.
  String weekdayShort(DateTime day);
  String get today;
  String get yesterday;
  String get tomorrow;

  // ------------------------------------------------- root, family and meaning

  /// The name of a mark as a label: "Root".
  String flag(Flag flag);

  /// The same inside a sentence: "root".
  String flagInSentence(Flag flag);

  /// The name of a stage of revision, as a label: "Settling". In the word
  /// panel and on Statistics.
  String stage(WordStage stage);

  // ------------------------------------------------------------------ screens

  String get read;
  String get revise;
  String get library;
  String get dictionary;
  String get settings;

  // ------------------------------------------------------------------ buttons

  String get ok;
  String get cancel;
  String get close;
  String get undo;
  String get details;
  String get tryAgain;
  String get show;
  String get clearSearch;
  String get openReader;

  /// The plain way back, as label and for screen readers.
  String get back;

  /// [back] where its whole word does not fit, such as the way back of a visit
  /// in the reader's bar.
  String get backShort;

  /// For screen readers: the way back to [label], which is what is seen.
  String backTo(String label);

  // ------------------------------------------ words, their marks and the notes

  /// The state of a word, and the label of its button.
  String get collected;

  /// Tells that a word was collected just now; the word itself comes after it.
  String get collectedNow;
  String get notCollected;
  String get learning;
  String get remembered;
  String get markRemembered;
  String get markedRemembered;
  String get backToLearning;

  /// The two sides of a toggle "I know this".
  String get known;
  String get notYet;
  String get noRoot;
  String get translation;
  String get formsInQuran;
  String get rootNote;
  String get addRootMeaning;
  String get addNote;
  String get morphNote;
  String get addMorphNote;

  /// For screen readers: [root] with its letters apart, and how often it
  /// occurs.
  String openRootPage(String root, int uses);

  // ------------------------------------------ for who comes from another device

  String get usedBefore;
  String get importInSettings;
}

final class CommonEn implements CommonText {
  const CommonEn();

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', //
    'October', 'November', 'December',
  ];
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static final _thousands = RegExp(r'\B(?=(\d{3})+$)');

  Counted _counted(int n, String one) => Counted(number(n), n == 1 ? ' $one' : ' ${one}s');

  @override
  String number(int n) => '$n'.replaceAll(_thousands, ',');
  @override
  String digits(String text) => text;
  @override
  String percent(int n) => '$n%';
  @override
  String place(int surah, int ayah) => '$surah:$ayah';
  @override
  String times(int n) => '${number(n)}×';
  @override
  Counted ofTotal(int n, int total) => Counted(number(n), ' of ${number(total)}');

  @override
  Counted words(int n) => _counted(n, 'word');
  @override
  Counted roots(int n) => _counted(n, 'root');
  @override
  Counted places(int n) => _counted(n, 'place');
  @override
  Counted uses(int n) => _counted(n, 'use');
  @override
  Counted ayahs(int n) => _counted(n, 'ayah');
  @override
  Counted minutes(int n) => _counted(n, 'minute');
  @override
  Counted hours(int n) => _counted(n, 'hour');
  @override
  Counted days(int n) => _counted(n, 'day');
  @override
  Counted months(int n) => _counted(n, 'month');
  @override
  Counted reviews(int n) => _counted(n, 'review');

  @override
  String and(List<String> items) => items.length < 2
      ? items.join()
      : '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
  @override
  String list(List<String> items) => items.join(', ');
  @override
  String sentence(String text) =>
      text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

  @override
  String date(DateTime day) => '${day.day} ${_months[day.month - 1]} ${day.year}';
  @override
  String dateShort(DateTime day) => '${day.day} ${_months[day.month - 1].substring(0, 3)}';
  @override
  String dayMonth(DateTime day) => '${day.day} ${_months[day.month - 1]}';
  @override
  String weekdayShort(DateTime day) => _weekdays[day.weekday - 1];
  @override
  String get today => 'Today';
  @override
  String get yesterday => 'Yesterday';
  @override
  String get tomorrow => 'Tomorrow';

  @override
  String flag(Flag flag) => switch (flag) {
    Flag.root => 'Root',
    Flag.family => 'Family',
    Flag.meaning => 'Meaning',
  };
  @override
  String flagInSentence(Flag flag) => switch (flag) {
    Flag.root => 'root',
    Flag.family => 'family',
    Flag.meaning => 'meaning',
  };
  @override
  String stage(WordStage stage) => switch (stage) {
    WordStage.starting => 'Starting',
    WordStage.fresh => 'Fresh',
    WordStage.settling => 'Settling',
    WordStage.firm => 'Firm',
    WordStage.remembered => remembered,
  };

  @override
  String get read => 'Read';
  @override
  String get revise => 'Revise';
  @override
  String get library => 'Library';
  @override
  String get dictionary => 'Dictionary';
  @override
  String get settings => 'Settings';

  @override
  String get ok => 'OK';
  @override
  String get cancel => 'Cancel';
  @override
  String get close => 'Close';
  @override
  String get undo => 'Undo';
  @override
  String get details => 'Details';
  @override
  String get tryAgain => 'Try again';
  @override
  String get show => 'Show';
  @override
  String get clearSearch => 'Clear search';
  @override
  String get openReader => 'Open the reader';
  @override
  String get back => 'Back';
  @override
  String get backShort => 'Back';
  @override
  String backTo(String label) => 'Back to $label';

  @override
  String get collected => 'Collected';
  @override
  String get collectedNow => 'Collected';
  @override
  String get notCollected => 'Not collected';
  @override
  String get learning => 'Learning';
  @override
  String get remembered => 'Remembered';
  @override
  String get markRemembered => 'Mark remembered';
  @override
  String get markedRemembered => 'Marked remembered';
  @override
  String get backToLearning => 'Back to learning';
  @override
  String get known => 'Known';
  @override
  String get notYet => 'Not yet';
  @override
  String get noRoot => 'No root';
  @override
  String get translation => 'Translation';
  @override
  String get formsInQuran => 'Forms in the Quran';
  @override
  String get rootNote => 'Root note';
  @override
  String get addRootMeaning => 'Add what this root means';
  @override
  String get addNote => 'Add a note';
  @override
  String get morphNote => 'Note on how it morphed';
  @override
  String get addMorphNote => 'Add how it morphed';
  @override
  String openRootPage(String root, int uses) => '$root. Open root page, $uses uses';

  @override
  String get usedBefore => 'Used Iqra before?';
  @override
  String get importInSettings => 'Import your words in Settings.';
}

final class CommonBn implements CommonText {
  const CommonBn();

  static const _months = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', //
    'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];
  static const _monthsShort = [
    'জানু.', 'ফেব্রু.', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টে.', 'অক্টো.', //
    'নভে.', 'ডিসে.',
  ];
  static const _weekdays = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহ.', 'শুক্র', 'শনি', 'রবি'];

  /// Three figures, then two and two: 1,23,456.
  static final _thousands = RegExp(r'\B(?=(\d{2})*\d{3}$)');
  static final _digit = RegExp(r'[0-9]');

  /// Things: the ending টি joins the number.
  Counted _things(int n, String one) => Counted('${number(n)}টি', ' $one');

  /// Times, minutes, days: without it.
  Counted _units(int n, String one) => Counted(number(n), ' $one');

  @override
  String number(int n) => digits('$n'.replaceAll(_thousands, ','));
  @override
  String digits(String text) => text.replaceAllMapped(
    _digit,
    (m) => String.fromCharCode(0x09E6 + text.codeUnitAt(m.start) - 0x30),
  );
  @override
  String percent(int n) => digits('$n%');
  @override
  String place(int surah, int ayah) => digits('$surah:$ayah');
  @override
  String times(int n) => '${number(n)}×';
  @override
  Counted ofTotal(int n, int total) => Counted(number(n), ' / ${number(total)}');

  @override
  Counted words(int n) => _things(n, 'শব্দ');
  @override
  Counted roots(int n) => _things(n, 'মূল');
  @override
  Counted places(int n) => _things(n, 'জায়গা');
  @override
  Counted uses(int n) => _units(n, 'বার');
  @override
  Counted ayahs(int n) => _things(n, 'আয়াত');
  @override
  Counted minutes(int n) => _units(n, 'মিনিট');
  @override
  Counted hours(int n) => _units(n, 'ঘণ্টা');
  @override
  Counted days(int n) => _units(n, 'দিন');
  @override
  Counted months(int n) => _units(n, 'মাস');
  @override
  Counted reviews(int n) => _things(n, 'উত্তর');

  @override
  String and(List<String> items) => items.length < 2
      ? items.join()
      : '${items.sublist(0, items.length - 1).join(', ')} ও ${items.last}';
  @override
  String list(List<String> items) => items.join(', ');
  @override
  String sentence(String text) => text;

  @override
  String date(DateTime day) => digits('${day.day} ${_months[day.month - 1]} ${day.year}');
  @override
  String dateShort(DateTime day) => digits('${day.day} ${_monthsShort[day.month - 1]}');
  @override
  String dayMonth(DateTime day) => digits('${day.day} ${_months[day.month - 1]}');
  @override
  String weekdayShort(DateTime day) => _weekdays[day.weekday - 1];
  @override
  String get today => 'আজ';
  @override
  String get yesterday => 'গতকাল';
  @override
  String get tomorrow => 'আগামীকাল';

  @override
  String flag(Flag flag) => switch (flag) {
    Flag.root => 'মূল',
    Flag.family => 'বাব',
    Flag.meaning => 'অর্থ',
  };
  @override
  String flagInSentence(Flag flag) => this.flag(flag);
  @override
  String stage(WordStage stage) => switch (stage) {
    WordStage.starting => 'শুরু',
    WordStage.fresh => 'কাঁচা',
    WordStage.settling => 'পাকছে',
    WordStage.firm => 'পাকা',
    WordStage.remembered => remembered,
  };

  @override
  String get read => 'পড়ুন';
  @override
  String get revise => 'রিভিশন';
  @override
  String get library => 'সংগ্রহ';
  @override
  String get dictionary => 'অভিধান';
  @override
  String get settings => 'সেটিংস';

  @override
  String get ok => 'ঠিক আছে';
  @override
  String get cancel => 'থাক';
  @override
  String get close => 'বন্ধ করুন';
  @override
  String get undo => 'ফিরিয়ে নিন';
  @override
  String get details => 'বিস্তারিত';
  @override
  String get tryAgain => 'আবার চেষ্টা করুন';
  @override
  String get show => 'দেখুন';
  @override
  String get clearSearch => 'লেখা মুছুন';
  @override
  String get openReader => 'কুরআন খুলুন';
  @override
  String get back => 'ফিরে যান';
  @override
  String get backShort => 'ফিরুন';
  @override
  String backTo(String label) => 'ফিরে যান: $label';

  @override
  String get collected => 'সংগ্রহে আছে';
  @override
  String get collectedNow => 'সংগ্রহে রাখা হলো:';
  @override
  String get notCollected => 'সংগ্রহে নেই';
  @override
  String get learning => 'শিখছি';
  @override
  String get remembered => 'মুখস্থ';
  @override
  String get markRemembered => 'মুখস্থ হয়েছে';
  @override
  String get markedRemembered => 'মুখস্থ বলে রাখা হলো';
  @override
  String get backToLearning => 'আবার শিখব';
  @override
  String get known => 'জানি';
  @override
  String get notYet => 'এখনো না';
  @override
  String get noRoot => 'মূল নেই';
  @override
  String get translation => 'অনুবাদ';
  @override
  String get formsInQuran => 'কুরআনে যেসব রূপ আছে';
  @override
  String get rootNote => 'মূলের নোট';
  @override
  String get addRootMeaning => 'মূলটির অর্থ লিখুন';
  @override
  String get addNote => 'নোট লিখুন';
  @override
  String get morphNote => 'শব্দটি কীভাবে বদলেছে, তার নোট';
  @override
  String get addMorphNote => 'শব্দটি কীভাবে বদলেছে, লিখুন';
  @override
  String openRootPage(String root, int uses) =>
      '$root। মূলের পাতা খুলুন, কুরআনে ${number(uses)} বার';

  @override
  String get usedBefore => 'আগে ইকরা ব্যবহার করেছেন?';
  @override
  String get importInSettings => 'সেটিংসে গিয়ে আপনার শব্দগুলো ইমপোর্ট করুন।';
}
