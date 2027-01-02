/// Text of backup, export and import, and what is told after a damaged save.
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/storage.dart' show BackupProblem;
import 'common.dart';

abstract interface class BackupText {
  // ------------------------------------------------------------- the section

  /// The label of the section in Settings.
  String get title;
  String get exportCopy;

  /// The button, and its name where a sentence tells to tap it.
  String get import;

  /// The backup has not been written since the app started.
  String get saved;
  String get savedJustNow;
  String savedMinutesAgo(int minutes);
  String savedHoursAgo(int hours);
  String savedDaysAgo(int days);
  String get savedOnPhone;
  String get savedInBrowser;
  String get exportToKeepSafe;
  String get nothingToSave;
  String get savedByThemselves;
  String get saveFailed;

  /// Why the last changes could not be saved, and what to do.
  String saveFailedText({required bool inBrowser});
  String get backupFailed;
  String problem(BackupProblem problem);

  /// While no word is collected: how to bring back the words of an earlier
  /// install.
  String usedBeforeFile({required bool inBrowser});

  /// For screen readers: the link "OK" under a message.
  String get okHide;
  String get exportFailed;

  // ------------------------------------------- what is told after the start

  String get backupUnread;
  String get backupUnreadKept;
  String get backupNewer;
  String get backupNewerText;
  String get damaged;

  /// [records] is what [recordsUnread] says; [oldBackup] whether the backup
  /// from before was set aside.
  String damagedText(String records, {required bool oldBackup});

  /// The records of the saved file that could not be read; at least one.
  String recordsUnread(int records);
  String get restored;
  String restoredFromPrevious(String records);
  String get restoredFromBackup;
  String restoredFromBackupText(String records);
  String startedWithoutBackup({required bool oldBackup});
  String get savedUnread;
  String startedWithoutWords({required bool oldBackup});

  /// Words that the dictionary had twice are one now.
  String mergedTitle(int words);
  String mergedText(int words, {required bool copyLost});

  /// Lines under a message: where a file is. [path] is as a file manager shows
  /// it.
  String damagedKept(String path);
  String backupKept(String path);
  String wordsBeforeKept(String path, {required bool inBrowser});
  String get earlierInstall;
  String get earlierInstallText;

  // ----------------------------------------------------------------- import

  String get notABackup;
  String importQuestion(int words);
  String get importExplained;
  String get replaceInstead;
  String get replaceQuestion;
  String replaceNotes({required bool inBrowser});
  String replaceWords(int words, {required bool inBrowser});
  String get replace;
  String imported(int words);
}

final class BackupEn implements BackupText {
  const BackupEn();

  static const _common = CommonEn();

  String get _importedBefore =>
      'If you have imported it before, tap OK: words you removed since would come back.';
  String get _missing => 'Your last changes may be missing.';

  String _useImport(bool oldBackup) => oldBackup
      ? 'try Import with the old backup, or with a copy you exported'
      : 'use Import with a copy you exported';

  @override
  String get title => 'Backup';
  @override
  String get exportCopy => 'Export a copy';
  @override
  String get import => 'Import';
  @override
  String get saved => 'Saved';
  @override
  String get savedJustNow => 'Saved just now';
  @override
  String savedMinutesAgo(int minutes) => 'Saved ${_common.minutes(minutes)} ago';
  @override
  String savedHoursAgo(int hours) => 'Saved ${_common.hours(hours)} ago';
  @override
  String savedDaysAgo(int days) => 'Saved ${_common.days(days)} ago';
  @override
  String get savedOnPhone => 'Every change is saved on this phone by itself';
  @override
  String get savedInBrowser => 'Saved in this browser';
  @override
  String get exportToKeepSafe => 'Export a copy to keep it safe';
  @override
  String get nothingToSave => 'Nothing to save yet';
  @override
  String get savedByThemselves => 'Words you collect are saved by themselves.';
  @override
  String get saveFailed => 'Your last changes could not be saved';
  @override
  String saveFailedText({required bool inBrowser}) =>
      '${inBrowser ? 'The browser does not allow it, or its storage is full.' : 'The storage of '
                'this phone may be full.'} '
      'Export a copy, or they are lost when the app closes.';
  @override
  String get backupFailed => 'The last backup did not work';
  @override
  String problem(BackupProblem problem) => switch (problem) {
    BackupProblem.inAppFolder =>
      'The shared Documents folder could not be written, so the backup is kept in the app '
          'folder. It will not survive uninstalling the app; use Export too.',
    BackupProblem.notWritten => 'The backup file could not be written. Use Export to save a copy.',
    BackupProblem.noAnswer => 'The backup folder does not answer. Use Export to save a copy.',
  };
  @override
  String usedBeforeFile({required bool inBrowser}) => inBrowser
      ? '${_common.usedBefore} Tap Import and pick the file you exported.'
      : '${_common.usedBefore} Tap Import and pick the newest mufradat-backup file. It is '
            'usually in Documents/Mufradat.';
  @override
  String get okHide => 'OK, hide this message';
  @override
  String get exportFailed => 'The copy could not be exported.';

  @override
  String get backupUnread => 'The backup could not be read';
  @override
  String get backupUnreadKept =>
      'Your words here are safe, and a new backup takes its place. If something is missing, '
      'try Import with the old file.';
  @override
  String get backupNewer => 'The backup has changes that are not here';
  @override
  String get backupNewerText => 'To add them, tap Import and pick this file. $_importedBefore';
  @override
  String get damaged => 'Some of your words or notes are damaged';
  @override
  String damagedText(String records, {required bool oldBackup}) =>
      '$records Everything else is here. '
      '${oldBackup ? 'The backup from before' : 'A copy you exported earlier'} '
      'may still have what is missing: use Import.';
  @override
  String recordsUnread(int records) => records == 1
      ? '1 record could not be read. It stays in the saved file as it is.'
      : '${_common.number(records)} records could not be read. They stay in the saved file as '
            'they are.';
  @override
  String get restored => 'Your words were restored';
  @override
  String restoredFromPrevious(String records) =>
      'The app could not open the last save, so it opened the one before it. $_missing $records'
          .trimRight();
  @override
  String get restoredFromBackup => 'Your words were restored from the backup';
  @override
  String restoredFromBackupText(String records) =>
      'The app could not open the last save, so it opened the backup. $_missing $records'
          .trimRight();
  @override
  String startedWithoutBackup({required bool oldBackup}) =>
      'The app started without it. If words are missing, ${_useImport(oldBackup)}.';
  @override
  String get savedUnread => 'Your saved words could not be read';
  @override
  String startedWithoutWords({required bool oldBackup}) =>
      'The app started without them. To bring them back, ${_useImport(oldBackup)}.';
  @override
  String mergedTitle(int words) => words == 1
      ? 'A word listed more than once is now one'
      : 'Words listed more than once are now one';
  @override
  String mergedText(int words, {required bool copyLost}) {
    final one = words == 1;
    return '${one ? '1 word was' : '${_common.number(words)} words were'} in the dictionary more '
        'than once and ${one ? 'is one word now. Its' : 'are now one each. Their'} marks and notes '
        'were put together.'
        '${copyLost ? ' A copy of your words from before could not be kept.' : ''}';
  }

  @override
  String damagedKept(String path) => 'The damaged file is kept as $path';
  @override
  String backupKept(String path) => 'The backup is kept as $path';
  @override
  String wordsBeforeKept(String path, {required bool inBrowser}) =>
      'Your words from before are kept ${inBrowser ? 'in this browser ' : ''}as $path';
  @override
  String get earlierInstall => 'There is a backup from an earlier install';
  @override
  String get earlierInstallText =>
      'The app cannot open it by itself. To add its words, tap Import and pick this file. '
      '$_importedBefore';

  @override
  String get notABackup => 'This file is not an Iqra backup.';
  @override
  String importQuestion(int words) => 'Import ${_common.words(words)}?';
  @override
  String get importExplained =>
      'They are added to your words. Where both have a word, the newer one is kept. Where '
      'the notes differ, both are kept.';
  @override
  String get replaceInstead => 'Replace everything instead';
  @override
  String get replaceQuestion => 'Replace all your words?';
  @override
  String replaceNotes({required bool inBrowser}) =>
      'Your notes and settings ${inBrowser ? 'in this browser' : 'on this phone'} will be '
      'replaced.';
  @override
  String replaceWords(int words, {required bool inBrowser}) =>
      'The ${_common.words(words)} ${inBrowser ? 'in this browser' : 'on this phone'} will be '
      'deleted.';
  @override
  String get replace => 'Replace';
  @override
  String imported(int words) => 'Imported ${_common.words(words)}';
}

final class BackupBn implements BackupText {
  const BackupBn();

  static const _common = CommonBn();

  /// A button named in a sentence, with exactly its text.
  String get _tapImport => '‘ইমপোর্ট করুন’ চেপে';
  String get _importedBefore =>
      'আগে ইমপোর্ট করে থাকলে ‘ঠিক আছে’ চাপুন: নইলে বাদ দেওয়া শব্দগুলো ফিরে আসবে।';
  String get _missing => 'শেষ কিছু পরিবর্তন না-ও থাকতে পারে।';

  String _trim(String text) => text.trimRight();

  @override
  String get title => 'ব্যাকআপ';
  @override
  String get exportCopy => 'কপি এক্সপোর্ট করুন';
  @override
  String get import => 'ইমপোর্ট করুন';
  @override
  String get saved => 'সেভ হয়েছে';
  @override
  String get savedJustNow => 'এইমাত্র সেভ হয়েছে';
  @override
  String savedMinutesAgo(int minutes) => '${_common.minutes(minutes)} আগে সেভ হয়েছে';
  @override
  String savedHoursAgo(int hours) => '${_common.hours(hours)} আগে সেভ হয়েছে';
  @override
  String savedDaysAgo(int days) => '${_common.days(days)} আগে সেভ হয়েছে';
  @override
  String get savedOnPhone => 'প্রতিটি পরিবর্তন এই ফোনে নিজে থেকেই সেভ হয়';
  @override
  String get savedInBrowser => 'এই ব্রাউজারে সেভ হয়েছে';
  @override
  String get exportToKeepSafe => 'নিরাপদ রাখতে একটি কপি এক্সপোর্ট করুন';
  @override
  String get nothingToSave => 'এখনো সেভ করার কিছু নেই';
  @override
  String get savedByThemselves => 'যে শব্দ সংগ্রহে রাখবেন, তা নিজে থেকেই সেভ হবে।';
  @override
  String get saveFailed => 'শেষ পরিবর্তনগুলো সেভ করা যায়নি';
  @override
  String saveFailedText({required bool inBrowser}) =>
      '${inBrowser ? 'ব্রাউজার তা করতে দিচ্ছে না, অথবা এর স্টোরেজ ভরে গেছে।' : 'এই ফোনের স্টোরেজ '
                'হয়তো ভরে গেছে।'} '
      'একটি কপি এক্সপোর্ট করুন, নইলে অ্যাপ বন্ধ হলে পরিবর্তনগুলো থাকবে না।';
  @override
  String get backupFailed => 'শেষ ব্যাকআপটি করা যায়নি';
  @override
  String problem(BackupProblem problem) => switch (problem) {
    BackupProblem.inAppFolder =>
      'Documents ফোল্ডারে লেখা যায়নি, তাই ব্যাকআপটি অ্যাপের নিজের ফোল্ডারে রাখা হয়েছে। ' // l10n-ok: the folder's name
          'অ্যাপ আনইনস্টল করলে তা মুছে যাবে, তাই এক্সপোর্টও করুন।',
    BackupProblem.notWritten => 'ব্যাকআপ ফাইলটি লেখা যায়নি। একটি কপি সেভ করতে এক্সপোর্ট করুন।',
    BackupProblem.noAnswer =>
      'ব্যাকআপের ফোল্ডার থেকে সাড়া মিলছে না। একটি কপি সেভ করতে এক্সপোর্ট করুন।',
  };
  @override
  String usedBeforeFile({required bool inBrowser}) => inBrowser
      ? '${_common.usedBefore} $_tapImport এক্সপোর্ট করা ফাইলটি বেছে নিন।'
      : '${_common.usedBefore} $_tapImport সবচেয়ে নতুন mufradat-backup ফাইলটি বেছে নিন। '
            'সাধারণত তা Documents/Mufradat ফোল্ডারে থাকে।';
  @override
  String get okHide => 'ঠিক আছে, বার্তাটি আড়াল করুন';
  @override
  String get exportFailed => 'কপিটি এক্সপোর্ট করা যায়নি।';

  @override
  String get backupUnread => 'ব্যাকআপটি পড়া যায়নি';
  @override
  String get backupUnreadKept =>
      'এখানে আপনার শব্দগুলো নিরাপদ আছে, আর তার জায়গায় নতুন একটি ব্যাকআপ হবে। কিছু না পেলে '
      'পুরোনো ফাইলটি ইমপোর্ট করে দেখুন।';
  @override
  String get backupNewer => 'ব্যাকআপে এমন পরিবর্তন আছে, যা এখানে নেই';
  @override
  String get backupNewerText => 'সেগুলো যোগ করতে $_tapImport এই ফাইলটি বেছে নিন। $_importedBefore';
  @override
  String get damaged => 'আপনার কিছু শব্দ বা নোট নষ্ট হয়েছে';
  @override
  String damagedText(String records, {required bool oldBackup}) =>
      '$records বাকি সব এখানে আছে। যা নেই, তা হয়তো '
      '${oldBackup ? 'আগের ব্যাকআপে' : 'আগে এক্সপোর্ট করা কোনো কপিতে'} আছে: সেটি ইমপোর্ট করুন।';
  @override
  String recordsUnread(int records) => records == 1
      ? '${_common.number(1)}টি তথ্য পড়া যায়নি। সেভ করা ফাইলে তা যেমন ছিল তেমনই আছে।'
      : '${_common.number(records)}টি তথ্য পড়া যায়নি। সেগুলো ফাইলে যেমন ছিল তেমনই আছে।';
  @override
  String get restored => 'আপনার শব্দগুলো ফিরিয়ে আনা হয়েছে';
  @override
  String restoredFromPrevious(String records) =>
      _trim('শেষ সেভটি খোলা যায়নি, তাই তার আগেরটি খোলা হয়েছে। $_missing $records');
  @override
  String get restoredFromBackup => 'আপনার শব্দগুলো ব্যাকআপ থেকে ফিরিয়ে আনা হয়েছে';
  @override
  String restoredFromBackupText(String records) =>
      _trim('শেষ সেভটি খোলা যায়নি, তাই ব্যাকআপটি খোলা হয়েছে। $_missing $records');
  @override
  String startedWithoutBackup({required bool oldBackup}) => oldBackup
      ? 'অ্যাপ তা ছাড়াই চালু হয়েছে। কোনো শব্দ না পেলে পুরোনো ব্যাকআপ বা আগে এক্সপোর্ট করা '
            'কোনো কপি ইমপোর্ট করে দেখুন।'
      : 'অ্যাপ তা ছাড়াই চালু হয়েছে। কোনো শব্দ না পেলে আগে এক্সপোর্ট করা কোনো কপি ইমপোর্ট '
            'করুন।';
  @override
  String get savedUnread => 'আপনার সেভ করা শব্দগুলো পড়া যায়নি';
  @override
  String startedWithoutWords({required bool oldBackup}) => oldBackup
      ? 'অ্যাপ সেগুলো ছাড়াই চালু হয়েছে। সেগুলো ফিরিয়ে আনতে পুরোনো ব্যাকআপ বা আগে এক্সপোর্ট '
            'করা কোনো কপি ইমপোর্ট করে দেখুন।'
      : 'অ্যাপ সেগুলো ছাড়াই চালু হয়েছে। সেগুলো ফিরিয়ে আনতে আগে এক্সপোর্ট করা কোনো কপি '
            'ইমপোর্ট করুন।';
  @override
  String mergedTitle(int words) => 'একাধিকবার থাকা শব্দ এখন একটিই';
  @override
  String mergedText(int words, {required bool copyLost}) {
    final lost = copyLost ? ' আগের শব্দগুলোর একটি কপি রাখা যায়নি।' : '';
    return words == 1
        ? 'অভিধানে ${_common.words(1)} একাধিকবার ছিল, এখন তা একটিই। এর চিহ্ন ও নোট একসঙ্গে '
              'রাখা হয়েছে।$lost'
        : 'অভিধানে ${_common.words(words)} একাধিকবার ছিল, এখন প্রতিটি একটিই। সেগুলোর চিহ্ন ও '
              'নোট একসঙ্গে রাখা হয়েছে।$lost';
  }

  @override
  String damagedKept(String path) => 'নষ্ট ফাইলটি রাখা আছে: $path';
  @override
  String backupKept(String path) => 'ব্যাকআপটি রাখা আছে: $path';
  @override
  String wordsBeforeKept(String path, {required bool inBrowser}) =>
      inBrowser ? 'আগের শব্দগুলো এই ব্রাউজারে রাখা আছে: $path' : 'আগের শব্দগুলো রাখা আছে: $path';
  @override
  String get earlierInstall => 'আগে ইনস্টল করা অ্যাপের একটি ব্যাকআপ আছে';
  @override
  String get earlierInstallText =>
      'অ্যাপ নিজে থেকে এটি খুলতে পারে না। এর শব্দগুলো যোগ করতে $_tapImport এই ফাইলটি বেছে '
      'নিন। $_importedBefore';

  @override
  String get notABackup => 'এই ফাইলটি ইকরা অ্যাপের ব্যাকআপ নয়।';
  @override
  String importQuestion(int words) => '${_common.words(words)} ইমপোর্ট করবেন?';
  @override
  String get importExplained =>
      'শব্দগুলো আপনার শব্দের সঙ্গে যোগ হবে। একই শব্দ দুই জায়গায় থাকলে নতুনটি রাখা হবে। নোট '
      'আলাদা হলে দুটিই রাখা হবে।';
  @override
  String get replaceInstead => 'বরং সব বদলে দিন';
  @override
  String get replaceQuestion => 'আপনার সব শব্দ বদলে দেবেন?';
  @override
  String replaceNotes({required bool inBrowser}) =>
      '${inBrowser ? 'এই ব্রাউজারের' : 'এই ফোনের'} নোট ও সেটিংস বদলে যাবে।';
  @override
  String replaceWords(int words, {required bool inBrowser}) =>
      '${inBrowser ? 'এই ব্রাউজারের' : 'এই ফোনের'} ${_common.words(words)} মুছে যাবে।';
  @override
  String get replace => 'বদলে দিন';
  @override
  String imported(int words) => '${_common.words(words)} ইমপোর্ট হয়েছে';
}
