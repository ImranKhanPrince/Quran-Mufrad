import '../../core/core.dart';

/// The word of a card as it stands in the Quran, with its ayah.
typedef CardPlace = ({Ayah ayah, Word word});

/// The place to show for [lemma], if its surah is already in memory.
CardPlace? cardPlaceIfLoaded(QuranRepo repo, UserStore store, Lemma lemma) {
  final sources = store.entryOf(lemma)?.sources ?? const [];
  return sources.isEmpty ? null : _placeAt(repo, sources.first, lemma);
}

/// The place where [lemma] was collected, or its first occurrence.
Future<CardPlace> loadCardPlace(QuranRepo repo, UserStore store, Lemma lemma) async {
  // A change of the language in the middle empties what is in memory: look
  // again, so that the place does not give way to the first occurrence.
  while (true) {
    final language = repo.language.value;
    final place = await _findPlace(repo, store, lemma);
    if (language == repo.language.value) return place;
  }
}

/// The place at [loc] in the language the Quran data is in now: an [Ayah] and a
/// [Word] stay in the language they were read in.
Future<CardPlace> readCardPlace(QuranRepo repo, WordLoc loc) async {
  final ayah = await repo.ayahAt(loc);
  return (ayah: ayah, word: ayah.words[loc.word - 1]);
}

Future<CardPlace> _findPlace(QuranRepo repo, UserStore store, Lemma lemma) async {
  final entry = store.entryOf(lemma);
  if (entry != null) {
    final loc = await store.cardLocation(entry);
    await repo.surah(loc.surah);
    final place = _placeAt(repo, loc, lemma);
    if (place != null) return place;
  }
  final first = await repo.firstOccurrence(lemma);
  return (ayah: await repo.ayahAt(first), word: await repo.wordAt(first));
}

/// Null if the surah is not loaded, or if a place from an old backup does not
/// hold this word any more.
CardPlace? _placeAt(QuranRepo repo, WordLoc loc, Lemma lemma) {
  final surah = repo.surahIfLoaded(loc.surah);
  if (surah == null || loc.ayah < 1 || loc.ayah > surah.ayahs.length) return null;
  final ayah = surah.ayah(loc.ayah);
  if (loc.word < 1 || loc.word > ayah.words.length) return null;
  final word = ayah.words[loc.word - 1];
  return word.lemmaId == lemma.id ? (ayah: ayah, word: word) : null;
}
