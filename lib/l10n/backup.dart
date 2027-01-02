/// Text of backup, export and import, and what is told after a damaged save.
///
/// Every paragraph that Settings can show is one member here, with its values
/// as arguments: the English used to be joined from pieces, which Bangla
/// cannot follow.
///
/// How to add one: docs/design/l10n.md.
library;

import 'common.dart';

abstract interface class BackupText {
  // ------------------------------------------------------ for the system only

  /// The subject of the share sheet for an exported copy.
  String get shareSubject;

  /// The title of the system's file picker for an import.
  String get pickerTitle;

  // --------------------------------------------------------- the section

  /// The label of the section in Settings.
  String get section;
  String get exportCopy;
  String get import;

  /// [import] where the long one has no room. The prose quotes [import].
  String get importShort;
  String get exportFailed;

  // ------------------------------------------------------- how the backup is

  String get nothingToSave;
  String get savedByThemselves;
  String get saved;
  String get savedOnThisPhone;
  String get savedJustNow;
  String savedMinutesAgo(int n);
  String savedHoursAgo(int n);
  String savedDaysAgo(int n);
  String get savedInBrowser;
  String get exportToKeepSafe;

  /// The last changes could not be saved; [inBrowser] on the web.
  String get saveFailedTitle;
  String saveFailedText({required bool inBrowser});

  /// The backup could not be written; under it one of the three below.
  String get backupFailedTitle;

  /// The shared Documents folder was off limits: the backup is in the app's own folder.
  String get backupInAppFolder;

  /// Something in the backup folder takes too long.
  String get backupFolderSlow;

  /// The backup file could not be written at all.
  String get backupNotWritten;

  /// While no word is collected: how to import the words of before.
  String usedBefore({required bool inBrowser});

  // ----------------------------------------------- after a damaged save

  /// For the link under a message.
  String get hideMessage;

  /// Words that the dictionary had twice were made one: [merged] of them. A
  /// copy of the file of before is kept unless [copyLost].
  String mergedTitle(int merged);
  String mergedText(int merged, {required bool copyLost});

  /// The backup could not be read, at a start that was fine otherwise, and
  /// at a start without words.
  String get backupUnreadTitle;
  String get backupUnreadHereText;

  /// The backup has changes that are not here.
  String get backupHasMoreTitle;
  String get backupHasMoreText;

  /// [records] words or notes could not be read; the backup of before was
  /// [backupKept] beside it.
  String get damagedTitle;
  String damagedText(int records, {required bool backupKept});

  /// The words came from the save before the last one; [records] of them or
  /// of the notes could not be read, if any.
  String get restoredTitle;
  String restoredText(int records);

  /// The words came from the backup.
  String get restoredFromBackupTitle;
  String restoredFromBackupText(int records);

  /// The app started without the backup, which could not be read.
  String startedWithoutBackupText({required bool backupKept});

  /// The app started without the saved words, which could not be read.
  String get wordsUnreadTitle;
  String startedWithoutWordsText({required bool backupKept});

  /// Where a file is kept: [path] as a file manager shows it.
  String damagedFileKept(String path);
  String backupKept(String path);

  /// The file of before merging; [inBrowser] it is an entry of the browser's
  /// storage.
  String wordsBeforeKept(String path, {required bool inBrowser});

  /// A backup that this install cannot open by itself.
  String get earlierBackupTitle;
  String get earlierBackupText;

  // ------------------------------------------------------------- import

  String get notABackup;
  String importTitle(int words);
  String get importText;
  String get replaceInstead;
  String get replaceTitle;

  /// What replacing deletes: the [here] words, or the notes and settings if
  /// there are none.
  String replaceText(int here, {required bool inBrowser});
  String get replace;
  String imported(int words);
}

final class BackupEn implements BackupText {
  const BackupEn();

  static const _common = CommonEn();

  /// For a file that he may have imported before the app took note of that: a
  /// second import cannot know what he has removed in between.
  static const _importedBefore =
      'If you have imported it before, tap OK: words you removed since would come back.';

  @override
  String get shareSubject => 'Iqra backup';
  @override
  String get pickerTitle => 'Choose an Iqra backup';

  @override
  String get section => 'Backup';
  @override
  String get exportCopy => 'Export a copy';
  @override
  String get import => 'Import';
  @override
  String get importShort => 'Import';
  @override
  String get exportFailed => 'The copy could not be exported.';

  @override
  String get nothingToSave => 'Nothing to save yet';
  @override
  String get savedByThemselves => 'Words you collect are saved by themselves.';
  @override
  String get saved => 'Saved';
  @override
  String get savedOnThisPhone => 'Every change is saved on this phone by itself';
  @override
  String get savedJustNow => 'Saved just now';
  @override
  String savedMinutesAgo(int n) => 'Saved ${_common.minutes(n)} ago';
  @override
  String savedHoursAgo(int n) => 'Saved ${_common.hours(n)} ago';
  @override
  String savedDaysAgo(int n) => 'Saved ${_common.days(n)} ago';
  @override
  String get savedInBrowser => 'Saved in this browser';
  @override
  String get exportToKeepSafe => 'Export a copy to keep it safe';

  @override
  String get saveFailedTitle => 'Your last changes could not be saved';
  @override
  String saveFailedText({required bool inBrowser}) => inBrowser
      ? 'The browser does not allow it, or its storage is full. Export a copy, or they are lost '
            'when the app closes.'
      : 'The storage of this phone may be full. Export a copy, or they are lost when the app '
            'closes.';

  @override
  String get backupFailedTitle => 'The last backup did not work';
  @override
  String get backupInAppFolder =>
      'The shared Documents folder could not be written, so the backup is kept in the app '
      'folder. It will not survive uninstalling the app; use Export too.';
  @override
  String get backupFolderSlow => 'The backup folder does not answer. Use Export to save a copy.';
  @override
  String get backupNotWritten => 'The backup file could not be written. Use Export to save a copy.';

  @override
  String usedBefore({required bool inBrowser}) => inBrowser
      ? 'Used Iqra before? Tap Import and pick the file you exported.'
      : 'Used Iqra before? Tap Import and pick the newest mufradat-backup file. It is usually '
            'in Documents/Mufradat.';

  @override
  String get hideMessage => 'OK, hide this message';

  @override
  String mergedTitle(int merged) => merged == 1
      ? 'A word listed more than once is now one'
      : 'Words listed more than once are now one';
  @override
  String mergedText(int merged, {required bool copyLost}) {
    final text = merged == 1
        ? '1 word was in the dictionary more than once and is one word now. Its marks and notes '
              'were put together.'
        : '${_common.number(merged)} words were in the dictionary more than once and are now '
              'one each. Their marks and notes were put together.';
    return copyLost ? '$text A copy of your words from before could not be kept.' : text;
  }

  /// That [records] could not be read, one or more.
  static String _records(int records) => records == 1
      ? '1 record could not be read. It stays in the saved file as it is.'
      : '${_common.number(records)} records could not be read. They stay in the saved file as '
            'they are.';

  /// The same after a sentence, or nothing if there are none.
  static String _andRecords(int records) => records == 0 ? '' : ' ${_records(records)}';

  @override
  String get backupUnreadTitle => 'The backup could not be read';
  @override
  String get backupUnreadHereText =>
      'Your words here are safe, and a new backup takes its place. If something is missing, '
      'try Import with the old file.';

  @override
  String get backupHasMoreTitle => 'The backup has changes that are not here';
  @override
  String get backupHasMoreText => 'To add them, tap Import and pick this file. $_importedBefore';

  @override
  String get damagedTitle => 'Some of your words or notes are damaged';
  @override
  String damagedText(int records, {required bool backupKept}) =>
      '${_records(records)} Everything else is here. '
      '${backupKept ? 'The backup from before' : 'A copy you exported earlier'} may still have '
      'what is missing: use Import.';

  @override
  String get restoredTitle => 'Your words were restored';
  @override
  String restoredText(int records) =>
      'The app could not open the last save, so it opened the one before it. Your last changes '
      'may be missing.${_andRecords(records)}';

  @override
  String get restoredFromBackupTitle => 'Your words were restored from the backup';
  @override
  String restoredFromBackupText(int records) =>
      'The app could not open the last save, so it opened the backup. Your last changes may be '
      'missing.${_andRecords(records)}';

  @override
  String startedWithoutBackupText({required bool backupKept}) => backupKept
      ? 'The app started without it. If words are missing, try Import with the old backup, or '
            'with a copy you exported.'
      : 'The app started without it. If words are missing, use Import with a copy you exported.';

  @override
  String get wordsUnreadTitle => 'Your saved words could not be read';
  @override
  String startedWithoutWordsText({required bool backupKept}) => backupKept
      ? 'The app started without them. To bring them back, try Import with the old backup, or '
            'with a copy you exported.'
      : 'The app started without them. To bring them back, use Import with a copy you exported.';

  @override
  String damagedFileKept(String path) => 'The damaged file is kept as $path';
  @override
  String backupKept(String path) => 'The backup is kept as $path';
  @override
  String wordsBeforeKept(String path, {required bool inBrowser}) => inBrowser
      ? 'Your words from before are kept in this browser as $path'
      : 'Your words from before are kept as $path';

  @override
  String get earlierBackupTitle => 'There is a backup from an earlier install';
  @override
  String get earlierBackupText =>
      'The app cannot open it by itself. To add its words, tap Import and pick this file. '
      '$_importedBefore';

  @override
  String get notABackup => 'This file is not an Iqra backup.';
  @override
  String importTitle(int words) => 'Import ${_common.words(words)}?';
  @override
  String get importText =>
      'They are added to your words. Where both have a word, the newer one is kept. Where the '
      'notes differ, both are kept.';
  @override
  String get replaceInstead => 'Replace everything instead';
  @override
  String get replaceTitle => 'Replace all your words?';
  @override
  String replaceText(int here, {required bool inBrowser}) {
    final place = inBrowser ? 'in this browser' : 'on this phone';
    return here == 0
        ? 'Your notes and settings $place will be replaced.'
        : 'The ${_common.words(here)} $place will be deleted.';
  }

  @override
  String get replace => 'Replace';
  @override
  String imported(int words) => 'Imported ${_common.words(words)}';
}

final class BackupBn implements BackupText {
  const BackupBn();

  static const _common = CommonBn();

  /// That [records] could not be read, one or more.
  static String _records(int records) =>
      '${_common.number(records)}টি তথ্য পড়া যায়নি। সেভ করা ফাইলে তা যেমন ছিল তেমনই আছে।';

  /// The same after a sentence, or nothing if there are none.
  static String _andRecords(int records) => records == 0 ? '' : ' ${_records(records)}';

  static const _importedBefore =
      'আগে ইমপোর্ট করে থাকলে ‘ঠিক আছে’ চাপুন: নইলে ইমপোর্টের পরে বাদ দেওয়া শব্দগুলো ফিরে আসবে।';

  @override
  String get shareSubject => 'ইকরা ব্যাকআপ';
  @override
  String get pickerTitle => 'ইকরা অ্যাপের ব্যাকআপ ফাইল বেছে নিন';

  @override
  String get section => 'ব্যাকআপ';
  @override
  String get exportCopy => 'কপি এক্সপোর্ট করুন';
  @override
  String get import => 'ইমপোর্ট করুন';
  @override
  String get importShort => 'ইমপোর্ট';
  @override
  String get exportFailed => 'কপিটি এক্সপোর্ট করা যায়নি।';

  @override
  String get nothingToSave => 'সেভ করার মতো এখনো কিছু নেই';
  @override
  String get savedByThemselves => 'সংগ্রহে রাখা শব্দ নিজে থেকেই সেভ হয়।';
  @override
  String get saved => 'সেভ হয়েছে';
  @override
  String get savedOnThisPhone => 'প্রতিটি পরিবর্তন নিজে থেকেই এই ফোনে সেভ হয়';
  @override
  String get savedJustNow => 'এইমাত্র সেভ হয়েছে';
  @override
  String savedMinutesAgo(int n) => '${_common.minutes(n)} আগে সেভ হয়েছে';
  @override
  String savedHoursAgo(int n) => '${_common.hours(n)} আগে সেভ হয়েছে';
  @override
  String savedDaysAgo(int n) => '${_common.days(n)} আগে সেভ হয়েছে';
  @override
  String get savedInBrowser => 'এই ব্রাউজারে সেভ হয়েছে';
  @override
  String get exportToKeepSafe => 'নিরাপদে রাখতে একটি কপি এক্সপোর্ট করুন';

  @override
  String get saveFailedTitle => 'শেষ পরিবর্তনগুলো সেভ করা যায়নি';
  @override
  String saveFailedText({required bool inBrowser}) => inBrowser
      ? 'ব্রাউজার সেভ করতে দিচ্ছে না, কিংবা ব্রাউজারের স্টোরেজ ভরে গেছে। ‘কপি এক্সপোর্ট করুন’ '
            'চাপুন, নইলে অ্যাপ বন্ধ হলে পরিবর্তনগুলো আর থাকবে না।'
      : 'এই ফোনের স্টোরেজ হয়তো ভরে গেছে। ‘কপি এক্সপোর্ট করুন’ চাপুন, নইলে অ্যাপ বন্ধ হলে '
            'পরিবর্তনগুলো আর থাকবে না।';

  @override
  String get backupFailedTitle => 'শেষবার ব্যাকআপ করা যায়নি';
  @override
  String get backupInAppFolder =>
      'ফোনের Documents ফোল্ডারে লেখা যায়নি, তাই ব্যাকআপটি অ্যাপের নিজের ফোল্ডারে রাখা হয়েছে। ' // l10n-ok: a folder name
      'অ্যাপ আনইনস্টল করলে এই ব্যাকআপ থাকবে না; ‘কপি এক্সপোর্ট করুন’ চেপে আলাদা কপিও রাখুন।';
  @override
  String get backupFolderSlow =>
      'ব্যাকআপের ফোল্ডার থেকে সাড়া মিলছে না। একটি কপি রাখতে ‘কপি এক্সপোর্ট করুন’ চাপুন।';
  @override
  String get backupNotWritten =>
      'ব্যাকআপ ফাইলটি লেখা যায়নি। একটি কপি রাখতে ‘কপি এক্সপোর্ট করুন’ চাপুন।';

  @override
  String usedBefore({required bool inBrowser}) => inBrowser
      ? 'আগে ইকরা ব্যবহার করেছেন? ‘ইমপোর্ট করুন’ চেপে আপনার এক্সপোর্ট করা ফাইলটি বেছে নিন।'
      : 'আগে ইকরা ব্যবহার করেছেন? ‘ইমপোর্ট করুন’ চেপে সবচেয়ে নতুন mufradat-backup ফাইলটি বেছে '
            'নিন। ফাইলটি সাধারণত Documents/Mufradat ফোল্ডারে থাকে।';

  @override
  String get hideMessage => 'ঠিক আছে, এই বার্তাটি আড়াল করুন';

  @override
  String mergedTitle(int merged) => merged == 1
      ? 'একই শব্দ একাধিকবার ছিল, এখন একটিই'
      : 'কিছু শব্দ একাধিকবার ছিল, এখন একবার করেই আছে';
  @override
  String mergedText(int merged, {required bool copyLost}) {
    final text =
        'অভিধানে ${_common.words(merged)} একাধিকবার ছিল, এখন একবার করেই আছে। চিহ্ন ও নোট '
        'একসঙ্গে রাখা হয়েছে।';
    return copyLost ? '$text আপনার শব্দগুলোর আগের কোনো কপি রাখা যায়নি।' : text;
  }

  @override
  String get backupUnreadTitle => 'ব্যাকআপটি পড়া যায়নি';
  @override
  String get backupUnreadHereText =>
      'এখানে আপনার শব্দগুলো নিরাপদ আছে, আর পুরোনো ব্যাকআপটির জায়গায় নতুন একটি রাখা হবে। কিছু '
      'না পেলে ‘ইমপোর্ট করুন’ চেপে পুরোনো ফাইলটি বেছে দেখুন।';

  @override
  String get backupHasMoreTitle => 'ব্যাকআপে এমন পরিবর্তন আছে যা এখানে নেই';
  @override
  String get backupHasMoreText =>
      'পরিবর্তনগুলো যোগ করতে ‘ইমপোর্ট করুন’ চেপে এই ফাইলটি বেছে নিন। $_importedBefore';

  @override
  String get damagedTitle => 'আপনার কিছু শব্দ বা নোট নষ্ট হয়েছে';
  @override
  String damagedText(int records, {required bool backupKept}) =>
      '${_records(records)} অন্য সবকিছু এখানে আছে। যা নেই, তা '
      '${backupKept ? 'আগের ব্যাকআপটিতে' : 'আগে এক্সপোর্ট করা কোনো কপিতে'} থাকতে পারে: '
      '‘ইমপোর্ট করুন’ চেপে ফাইলটি বেছে নিন।';

  @override
  String get restoredTitle => 'আপনার শব্দগুলো ফিরিয়ে আনা হয়েছে';
  @override
  String restoredText(int records) =>
      'শেষ সেভটি খোলা যায়নি, তাই তার আগেরটি খোলা হয়েছে। শেষ কিছু পরিবর্তন না-ও থাকতে '
      'পারে।${_andRecords(records)}';

  @override
  String get restoredFromBackupTitle => 'ব্যাকআপ থেকে আপনার শব্দগুলো ফিরিয়ে আনা হয়েছে';
  @override
  String restoredFromBackupText(int records) =>
      'শেষ সেভটি খোলা যায়নি, তাই ব্যাকআপটি খোলা হয়েছে। শেষ কিছু পরিবর্তন না-ও থাকতে '
      'পারে।${_andRecords(records)}';

  @override
  String startedWithoutBackupText({required bool backupKept}) => backupKept
      ? 'অ্যাপটি ব্যাকআপ ছাড়াই চালু হয়েছে। কোনো শব্দ না পেলে, ‘ইমপোর্ট করুন’ চেপে পুরোনো '
            'ব্যাকআপটি, কিংবা আগে এক্সপোর্ট করা কোনো কপি বেছে দেখুন।'
      : 'অ্যাপটি ব্যাকআপ ছাড়াই চালু হয়েছে। কোনো শব্দ না পেলে, আগে এক্সপোর্ট করা কোনো কপি '
            'থাকলে ‘ইমপোর্ট করুন’ চেপে সেটি বেছে নিন।';

  @override
  String get wordsUnreadTitle => 'আপনার সেভ করা শব্দগুলো পড়া যায়নি';
  @override
  String startedWithoutWordsText({required bool backupKept}) => backupKept
      ? 'অ্যাপটি শব্দগুলো ছাড়াই চালু হয়েছে। সেগুলো ফিরিয়ে আনতে, ‘ইমপোর্ট করুন’ চেপে পুরোনো '
            'ব্যাকআপটি, কিংবা আগে এক্সপোর্ট করা কোনো কপি বেছে দেখুন।'
      : 'অ্যাপটি শব্দগুলো ছাড়াই চালু হয়েছে। সেগুলো ফিরিয়ে আনতে, আগে এক্সপোর্ট করা কোনো কপি '
            'থাকলে ‘ইমপোর্ট করুন’ চেপে সেটি বেছে নিন।';

  @override
  String damagedFileKept(String path) => 'নষ্ট ফাইলটি রাখা আছে: $path';
  @override
  String backupKept(String path) => 'ব্যাকআপটি রাখা আছে: $path';
  @override
  String wordsBeforeKept(String path, {required bool inBrowser}) => inBrowser
      ? 'আপনার শব্দগুলোর আগের কপি এই ব্রাউজারে রাখা আছে: $path'
      : 'আপনার শব্দগুলোর আগের কপি রাখা আছে: $path';

  @override
  String get earlierBackupTitle => 'আগে ইনস্টল করা অ্যাপের একটি ব্যাকআপ আছে';
  @override
  String get earlierBackupText =>
      'অ্যাপ নিজে থেকে ব্যাকআপটি খুলতে পারে না। এর শব্দগুলো যোগ করতে ‘ইমপোর্ট করুন’ চেপে এই '
      'ফাইলটি বেছে নিন। $_importedBefore';

  @override
  String get notABackup => 'এই ফাইলটি ইকরা অ্যাপের ব্যাকআপ নয়।';
  @override
  String importTitle(int words) => '${_common.words(words)} ইমপোর্ট করবেন?';
  @override
  String get importText =>
      'ফাইলের শব্দ আপনার শব্দের সঙ্গে যোগ হবে। একই শব্দ দুই জায়গাতেই থাকলে যেটি নতুন, সেটি '
      'রাখা হবে। নোট আলাদা হলে দুটি নোটই রাখা হবে।';
  @override
  String get replaceInstead => 'বরং সব বদলে দিন';
  @override
  String get replaceTitle => 'আপনার সব শব্দ বদলে দেবেন?';
  @override
  String replaceText(int here, {required bool inBrowser}) => switch ((here, inBrowser)) {
    (0, false) => 'এই ফোনের নোট ও সেটিংস বদলে যাবে।',
    (0, true) => 'এই ব্রাউজারের নোট ও সেটিংস বদলে যাবে।',
    (_, false) => 'এই ফোনের ${_common.words(here)} মুছে যাবে।',
    (_, true) => 'এই ব্রাউজারের ${_common.words(here)} মুছে যাবে।',
  };

  @override
  String get replace => 'বদলে দিন';
  @override
  String imported(int words) => '${_common.words(words)} ইমপোর্ট হয়েছে';
}
