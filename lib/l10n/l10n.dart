/// The app's own text in Bangla and English (docs/design/l10n.md).
///
/// ```dart
/// Text(l10n.settings.theme)
/// Text(l10n.common.words(9).text) // "9 words", "৯টি শব্দ"
/// ```
///
/// [l10n] needs no `BuildContext`, so code of `lib/core` can use it as well.
/// Read it where the text is drawn and keep no finished sentence: when the
/// language changes, everything on screen is built again (`LanguageScope`).
library;

import 'package:flutter/foundation.dart';

import '../core/app_language.dart';
import 'backup.dart';
import 'card.dart';
import 'common.dart';
import 'dictionary.dart';
import 'grammar.dart';
import 'library.dart';
import 'links.dart';
import 'pieces.dart';
import 'reader.dart';
import 'revise.dart';
import 'settings.dart';
import 'statistics.dart';
import 'word.dart';

export '../core/app_language.dart';
export 'common.dart' show Counted;
export 'settings.dart' show languageNames;

/// All texts of one language, by area. One area is one file.
@immutable
final class L10n {
  const L10n._({
    required this.common,
    required this.settings,
    required this.grammar,
    required this.backup,
    required this.word,
    required this.revise,
    required this.card,
    required this.library,
    required this.reader,
    required this.dictionary,
    required this.statistics,
    required this.pieces,
    required this.links,
  });

  static const L10n en = L10n._(
    common: CommonEn(),
    settings: SettingsEn(),
    grammar: GrammarEn(),
    backup: BackupEn(),
    word: WordEn(),
    revise: ReviseEn(),
    card: CardEn(),
    library: LibraryEn(),
    reader: ReaderEn(),
    dictionary: DictionaryEn(),
    statistics: StatisticsEn(),
    pieces: PiecesEn(),
    links: LinksEn(),
  );

  static const L10n bn = L10n._(
    common: CommonBn(),
    settings: SettingsBn(),
    grammar: GrammarBn(),
    backup: BackupBn(),
    word: WordBn(),
    revise: ReviseBn(),
    card: CardBn(),
    library: LibraryBn(),
    reader: ReaderBn(),
    dictionary: DictionaryBn(),
    statistics: StatisticsBn(),
    pieces: PiecesBn(),
    links: LinksBn(),
  );

  /// The texts of one language, whatever the app is in.
  static L10n of(AppLanguage language) => switch (language) {
    AppLanguage.bn => bn,
    AppLanguage.en => en,
  };

  /// Numbers, counted things, names and buttons that more than one area uses.
  final CommonText common;

  /// Settings (without the backup), the navigation and the shell's messages.
  final SettingsText settings;

  /// What kind of word or piece it is, and its form (`lib/core/grammar.dart`).
  final GrammarText grammar;

  /// Backup, export and import.
  final BackupText backup;

  /// The word panel.
  final WordText word;

  /// The revise start screen, the session and its summary.
  final ReviseText revise;

  /// The flashcard.
  final CardText card;

  /// The list of collected words and roots, the page of a root, the marks.
  final LibraryText library;

  /// The reader and the list of surahs.
  final ReaderText reader;

  final DictionaryText dictionary;

  /// The statistics page.
  final StatisticsText statistics;

  /// Meanings of harf and pronouns in the breakdown of a word.
  final PiecesText pieces;

  /// Links out of the app: tafsir, image search.
  final LinksText links;
}

final ValueNotifier<AppLanguage> _language = ValueNotifier(defaultAppLanguage);

/// The language the app is in.
ValueListenable<AppLanguage> get appLanguage => _language;

/// Changes the language of [l10n]. In the app only the setting does this:
/// `AppData` follows it, so change `Settings.language` instead.
void setAppLanguage(AppLanguage language) => _language.value = language;

/// The texts of the language the app is in.
L10n get l10n => L10n.of(_language.value);
