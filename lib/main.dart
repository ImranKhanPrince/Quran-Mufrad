import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/core.dart';
import 'l10n/l10n.dart';
import 'ui/shell/launch.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const Launch<(QuranRepo, UserStore)>(load: loadApp, builder: _app));
}

/// Everything the first frame shows, read side by side: the Quran data, the
/// user's words, the surah he left off in, so that the reader opens with its
/// text, and the Arabic font he chose, so that no other shows first. The
/// language is known before all that, also to the page that says that the data
/// could not be read, and the Quran data is read in it.
@visibleForTesting
Future<(QuranRepo, UserStore)> loadApp({Storage? storage}) async {
  final place = storage ?? Storage.platform();
  final saved = SavedData.read(place).then((data) {
    setAppLanguage(data.language);
    return data;
  });
  final repo = await QuranRepo.load(
    language: saved.then((data) => data.language),
    firstSurah: saved.then((data) => data.lastSurah),
    arabicFont: saved.then((data) => data.arabicFont),
    pieceNotes: true,
  );
  final store = await UserStore.open(repo: repo, storage: place, saved: saved);
  // In memory already, unless the saved place was not a sound one.
  await repo.surah(store.settings.value.lastSurah);
  // Once the first screen stands: the first place of every word, so that the
  // word panel and the root page open words at once. They load it themselves
  // if this fails.
  WidgetsBinding.instance.addPostFrameCallback((_) => repo.warmUp().ignore());
  return (repo, store);
}

Widget _app((QuranRepo, UserStore) data) {
  final (repo, store) = data;
  return SaveOnPause(
    store: store,
    child: MufradatApp(repo: repo, store: store),
  );
}
