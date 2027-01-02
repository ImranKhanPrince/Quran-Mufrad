/// Text of Settings (without the backup), of the navigation, and of what the
/// shell says: at the start, in the undo bar and about the user's saved words.
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/app_language.dart';

/// Each language in its own name, whatever the app is in: whoever cannot read
/// the language he is in must still find his own.
const Map<AppLanguage, String> languageNames = {AppLanguage.bn: 'বাংলা', AppLanguage.en: 'English'};

abstract interface class SettingsText {
  /// The name of the app, as the system shows it for the window.
  String get appName;

  // ---------------------------------------------------------------- language

  String get language;

  // -------------------------------------------------------------- appearance

  String get appearance;
  String get theme;

  /// The theme of the phone, or [onWeb] of the computer or phone with the
  /// browser.
  String themeSystem({required bool onWeb});
  String get themeLight;
  String get themeDark;
  String get arabicFont;
  String get madinah;
  String get amiri;
  String get fontNotLoaded;
  String get arabicSize;

  // ----------------------------------------------------------------- reading

  String get reading;
  String get collectOnTap;
  String get collectOnTapHint;
  String get glossUnderWords;
  String get guessFirst;
  String get guessFirstHint;
  String get pieceMeanings;
  String get pieceMeaningsHint;

  // --------------------------------------------------- the marks and licences

  String get marks;
  String get licences;

  /// Headings of the licences page.
  String get licencesOfText;
  String get licencesOfFonts;

  /// What the app took from where.
  String get quranAndGrammar;
  String get quranAndGrammarFrom;
  String get verbForms;
  String get verbFormsFrom;
  String get wordText;
  String get wordTextMadinah;
  String get wordTextMadinahFrom;

  /// What each font is for.
  String get madinahUse;
  String get amiriUse;

  /// A font of the app that is a part of the font [original].
  String cutFrom(String original);

  // --------------------------------------------------- at the start of the app

  String get quranNotOpened;

  // ------------------------------- about the user's words, one line in the bar

  String get changesNotSaved;

  /// That [n] words that were there more than once are one each now.
  String wordsMerged(int n);
  String get wordsRestored;
  String get backupNotRead;
  String get backupHasMore;
  String get someDamaged;
  String get wordsNotRead;
}

final class SettingsEn implements SettingsText {
  const SettingsEn();

  @override
  String get appName => 'Iqra';

  @override
  String get language => 'Language';

  @override
  String get appearance => 'Appearance';
  @override
  String get theme => 'Theme';
  @override
  String themeSystem({required bool onWeb}) => 'System';
  @override
  String get themeLight => 'Light';
  @override
  String get themeDark => 'Dark';
  @override
  String get arabicFont => 'Arabic font';
  @override
  String get madinah => 'Madinah';
  @override
  String get amiri => 'Amiri';
  @override
  String get fontNotLoaded => 'That font could not be loaded.';
  @override
  String get arabicSize => 'Arabic size';

  @override
  String get reading => 'Reading';
  @override
  String get collectOnTap => 'Collect on tap';
  @override
  String get collectOnTapHint => 'Tapping a word adds it to your words';
  @override
  String get glossUnderWords => 'Gloss under each word';
  @override
  String get guessFirst => 'Guess first';
  @override
  String get guessFirstHint => 'Root, family and meaning start hidden';
  @override
  String get pieceMeanings => 'Meanings of harf and pronouns';
  @override
  String get pieceMeaningsHint =>
      'In the breakdown of a word, show what each harf and pronoun means';

  @override
  String get marks => 'The marks';
  @override
  String get licences => 'Text, fonts and licences';

  @override
  String get licencesOfText => 'Text';
  @override
  String get licencesOfFonts => 'Fonts';
  @override
  String get quranAndGrammar => 'Quran text and grammar';
  @override
  String get quranAndGrammarFrom =>
      'Quranic Arabic Corpus morphology, via the quran-morphology project';
  @override
  String get verbForms => 'Dictionary forms of verbs';
  @override
  String get verbFormsFrom => 'Wiktionary via kaikki.org, CC BY-SA 4.0, and Qutrub, GPL';
  @override
  String get wordText => 'Word text, glosses and transliteration';
  @override
  String get wordTextMadinah => 'Word text for the Madinah font';
  @override
  String get wordTextMadinahFrom => 'Quran.com, its QPC Hafs text';
  @override
  String get madinahUse =>
      '“Madinah” in Settings: the words of the Quran and of the dictionary, in the text that '
      'Quran.com calls QPC Hafs. By the King Fahd Glorious Quran Printing Complex.';
  @override
  String get amiriUse =>
      '“Amiri” in Settings. Roots, single letters and surah names are always in this font.';
  @override
  String cutFrom(String original) => '$original, cut to the characters the app needs';

  @override
  String get quranNotOpened => 'The Quran text could not be opened.';

  @override
  String get changesNotSaved => 'Your last changes could not be saved.';
  @override
  String wordsMerged(int n) => n == 1
      ? 'A word listed more than once is now one.'
      : 'Words listed more than once are now one.';
  @override
  String get wordsRestored => 'Your words were restored from a backup copy.';
  @override
  String get backupNotRead => 'The backup could not be read.';
  @override
  String get backupHasMore => 'The backup has changes that are not here.';
  @override
  String get someDamaged => 'Some of your words or notes are damaged.';
  @override
  String get wordsNotRead => 'Your saved words could not be read.';
}

final class SettingsBn implements SettingsText {
  const SettingsBn();

  @override
  String get appName => 'ইকরা';

  @override
  String get language => 'ভাষা';

  @override
  String get appearance => 'চেহারা';
  @override
  String get theme => 'থিম';
  @override
  String themeSystem({required bool onWeb}) => onWeb ? 'সিস্টেমের মতো' : 'ফোনের মতো';
  @override
  String get themeLight => 'হালকা রং';
  @override
  String get themeDark => 'গাঢ় রং';
  @override
  String get arabicFont => 'আরবি ফন্ট';
  @override
  String get madinah => 'মাদানী';
  @override
  String get amiri => 'আমিরি';
  @override
  String get fontNotLoaded => 'ফন্টটি খোলা যায়নি।';
  @override
  String get arabicSize => 'আরবি লেখার আকার';

  @override
  String get reading => 'পড়া';
  @override
  String get collectOnTap => 'চাপলেই সংগ্রহে';
  @override
  String get collectOnTapHint => 'কোনো শব্দে চাপলে সেটি আপনার সংগ্রহে চলে আসবে';
  @override
  String get glossUnderWords => 'প্রতিটি শব্দের নিচে অর্থ';
  @override
  String get guessFirst => 'আগে ভাবুন';
  @override
  String get guessFirstHint => 'মূল, বাব ও অর্থ শুরুতে আড়ালে থাকবে';
  @override
  String get pieceMeanings => 'হারফ ও যমীরের অর্থ';
  @override
  String get pieceMeaningsHint => 'শব্দের অংশে হারফ ও যমীরের অর্থ দেখাবে';

  @override
  String get marks => 'চিহ্নগুলো';
  @override
  String get licences => 'লেখা, ফন্ট ও লাইসেন্স';

  @override
  String get licencesOfText => 'লেখা';
  @override
  String get licencesOfFonts => 'ফন্ট';
  @override
  String get quranAndGrammar => 'কুরআনের লেখা ও ব্যাকরণ';
  @override
  String get quranAndGrammarFrom =>
      'Quranic Arabic Corpus-এর শব্দ বিশ্লেষণ, quran-morphology প্রকল্পের মাধ্যমে';
  @override
  String get verbForms => 'ফে’লের অভিধানের রূপ';
  @override
  String get verbFormsFrom => 'kaikki.org-এর মাধ্যমে Wiktionary, CC BY-SA 4.0; আর Qutrub, GPL';
  @override
  String get wordText => 'শব্দের লেখা, শব্দার্থ ও লাতিন অক্ষরে উচ্চারণ';
  @override
  String get wordTextMadinah => 'মাদানী ফন্টের জন্য শব্দের লেখা';
  @override
  String get wordTextMadinahFrom => 'Quran.com-এর QPC Hafs লেখা';
  @override
  String get madinahUse =>
      'সেটিংসে “মাদানী”: কুরআন ও অভিধানের শব্দ, যে লেখাকে Quran.com বলে QPC Hafs। '
      'তৈরি করেছে King Fahd Glorious Quran Printing Complex।';
  @override
  String get amiriUse => 'সেটিংসে “আমিরি”। মূল, একক অক্ষর ও সূরার নাম সব সময় এই ফন্টে থাকে।';
  @override
  String cutFrom(String original) => '$original, শুধু অ্যাপের দরকারি অক্ষরগুলো নিয়ে';

  @override
  String get quranNotOpened => 'কুরআনের লেখা খোলা যায়নি।';

  @override
  String get changesNotSaved => 'শেষ পরিবর্তনগুলো সেভ করা যায়নি।';
  @override
  String wordsMerged(int n) => n == 1
      ? 'একই শব্দ একাধিকবার ছিল, এখন একটিই।'
      : 'কিছু শব্দ একাধিকবার ছিল, এখন একবার করেই আছে।';
  @override
  String get wordsRestored => 'ব্যাকআপ কপি থেকে আপনার শব্দগুলো ফিরিয়ে আনা হয়েছে।';
  @override
  String get backupNotRead => 'ব্যাকআপ পড়া যায়নি।';
  @override
  String get backupHasMore => 'ব্যাকআপে এমন কিছু পরিবর্তন আছে, যা এখানে নেই।';
  @override
  String get someDamaged => 'আপনার কিছু শব্দ বা নোট নষ্ট হয়ে গেছে।';
  @override
  String get wordsNotRead => 'আপনার সেভ করা শব্দগুলো পড়া যায়নি।';
}
