/// Links out of the app, opened in the browser: the tafsir of an ayah, and
/// pictures for the meaning of a word.
library;

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_language.dart';

/// An image search for the English meaning of a word ([glossEn], as
/// `Lemma.glossEn` has it): pictures of "to prostrate" say more than a second
/// translation does. The search is for the first sense, without what stands in
/// brackets: of "to strike; to set forth (an example)" it is "to strike".
Uri pictureSearch(String glossEn) =>
    Uri.https('www.google.com', '/search', {'tbm': 'isch', 'q': pictureWords(glossEn)});

/// What [pictureSearch] looks for.
@visibleForTesting
String pictureWords(String glossEn) {
  String tidy(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final plain = glossEn.replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ');
  final first = tidy(plain.split(';').first);
  return first.isNotEmpty ? first : tidy(glossEn);
}

/// The page with the tafsir of Ibn Kathir for [ayah] of [surah] on quran.com,
/// in [language].
Uri tafsirOf(int surah, int ayah, AppLanguage language) => Uri.parse(switch (language) {
  AppLanguage.bn => 'https://quran.com/bn/$surah:$ayah/tafsirs/bn-tafseer-ibn-e-kaseer',
  AppLanguage.en => 'https://quran.com/$surah:$ayah/tafsirs/en-tafisr-ibn-kathir',
});

/// Opens [link] in the browser, outside the app. False if that could not be
/// done: the caller tells the user (`l10n.links.noBrowser`).
Future<bool> openLink(Uri link) async {
  try {
    return await (debugLinkOpener ?? _inBrowser)(link);
  } on Object catch (e) {
    debugPrint('Mufradat: $link could not be opened: $e');
    return false;
  }
}

Future<bool> _inBrowser(Uri link) => launchUrl(link, mode: LaunchMode.externalApplication);

/// A test puts its own opener here, and null again when it is done:
///
/// ```dart
/// final opened = <Uri>[];
/// debugLinkOpener = (link) async => opened.add(link) == null;
/// addTearDown(() => debugLinkOpener = null);
/// ```
@visibleForTesting
Future<bool> Function(Uri link)? debugLinkOpener;
