import 'package:flutter/foundation.dart';

import '../../core/core.dart';

/// One result of the surah search: a surah, or one ayah in it.
@immutable
class SurahHit {
  const SurahHit(this.surah, [this.ayah]);

  final SurahMeta surah;

  /// Set when the user typed a place such as "2:255".
  final int? ayah;

  @override
  bool operator ==(Object other) =>
      other is SurahHit && other.surah.number == surah.number && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah.number, ayah);

  @override
  String toString() => ayah == null ? '${surah.number}' : '${surah.number}:$ayah';
}

/// Many Bangla keyboards give ঃ for the colon.
final RegExp _place = RegExp(r'^(\d{1,3})\s*[:.,ঃ\s]\s*(\d{0,3})$');
final RegExp _number = RegExp(r'^\d{1,3}$');
final RegExp _joints = RegExp(r"[\s\-'’ʿʾ]");

/// Finds surahs by what the user typed: a name in Latin or Arabic letters or
/// its English meaning (vowel marks, diacritics, hyphens and apostrophes do
/// not matter), a number, or a place such as "2:255", in digits of any of the three
/// scripts. While the app is in Bangla also a name in Bangla letters, however it is
/// spelled, or the Bangla meaning.
///
/// An empty [query] gives all of [surahs]. A place that does not exist gives
/// nothing.
List<SurahHit> searchSurahs(List<SurahMeta> surahs, String query) {
  final text = _western(query).trim();
  if (text.isEmpty) return [for (final s in surahs) SurahHit(s)];

  final place = _place.firstMatch(text);
  if (place != null) {
    final number = int.parse(place[1]!);
    if (number < 1 || number > surahs.length) return const [];
    final surah = surahs[number - 1];
    final ayah = int.tryParse(place[2]!);
    if (ayah == null) return [SurahHit(surah)];
    return ayah >= 1 && ayah <= surah.ayahCount ? [SurahHit(surah, ayah)] : const [];
  }
  if (_number.hasMatch(text)) {
    return [
      for (final s in surahs)
        if ('${s.number}'.startsWith(text)) SurahHit(s),
    ];
  }

  final wanted = _fold(text);
  if (wanted.isEmpty) return const [];
  bool matches(String name) => _fold(name).contains(wanted);
  return [
    for (final s in surahs)
      if (matches(s.nameEn) ||
          matches(s.meaningEn) ||
          matches(s.nameAr) ||
          matches(s.name) ||
          matches(s.meaning) ||
          s.otherNames.any(matches))
        SurahHit(s),
  ];
}

String _fold(String text) => BanglaText.isBangla(text)
    ? BanglaText.surahName(text)
    : foldForSearch(text).replaceAll(_joints, '');

/// Arabic and Bangla digits as Western ones.
String _western(String text) => String.fromCharCodes([
  for (final rune in text.runes)
    if (rune >= 0x660 && rune <= 0x669)
      rune - 0x660 + 0x30
    else if (rune >= 0x9E6 && rune <= 0x9EF)
      rune - 0x9E6 + 0x30
    else
      rune,
]);
