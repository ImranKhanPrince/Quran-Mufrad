import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/settings/settings_screen.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/main.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/back_link.dart';

import 'app_driver.dart';
import 'support/bangla.dart';
import 'support/shots.dart';

/// The Quran data (meanings, translation, names of the surahs) follows the
/// language of the settings, and the links out of the app.
void main() {
  group('the Quran data follows the language', () {
    testWidgets('the switch in Settings reaches the data, and nothing is started again', (
      tester,
    ) async {
      final app = await AppDriver.start(tester, ShotSize.phone);
      final repo = app.env.repo;
      final surah = repo.meta(app.env.store.settings.value.lastSurah);
      expect(repo.language.value, AppLanguage.en);
      final english = surah.name;
      expect(find.text(english), findsWidgets);
      final reader = tester.state(find.byType(ReaderScreen));

      await app.tapText('Settings');
      final settings = tester.state(find.byType(SettingsScreen));
      await tester.tap(find.text('বাংলা'));
      await dataIn(tester, repo, AppLanguage.bn);
      expect(repo.language.value, AppLanguage.bn);
      expect(tester.state(find.byType(SettingsScreen)), same(settings));

      await app.tapText('পড়ুন');
      final bangla = surah.name;
      expect(bangla, isNot(english));
      expect(BanglaText.isBangla(bangla), isTrue);
      expect(find.text(bangla), findsWidgets, reason: 'the name in the bar is built again');
      expect(find.text(english), findsNothing);
      expect(tester.state(find.byType(ReaderScreen)), same(reader));
      final word = await tester.runAsync(() => repo.wordAt(const WordLoc(2, 2, 2)));
      expect(BanglaText.isBangla(word!.gloss), isTrue, reason: word.gloss);

      await app.tapText('সেটিংস');
      await tester.tap(find.text('English'));
      await dataIn(tester, repo, AppLanguage.en);
      await app.tapText('Read');
      expect(find.text(english), findsWidgets);
      expect(find.text(bangla), findsNothing);
      await app.finish();
    });

    testWidgets('who keeps words of the Quran is told to read them again', (tester) async {
      final env = await ShotEnv.load(tester);
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, child: const _Keeper()),
        ShotSize.phone,
      );
      final english = env.repo.surahIfLoaded(1)!.ayah(1).words.first.gloss;
      expect(find.text(english), findsOneWidget);
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      await dataIn(tester, env.repo, AppLanguage.bn);
      final word = await tester.runAsync(() => env.repo.wordAt(const WordLoc(1, 1, 1)));
      await tester.pump();
      expect(word!.gloss, 'নামে');
      expect(find.text('নামে'), findsOneWidget);
      expect(find.text(english), findsNothing);
    });

    testWidgets('a store in Bangla has the data brought into Bangla', (tester) async {
      final env = await ShotEnv.load(tester);
      expect(env.repo.language.value, AppLanguage.en);
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, child: const SizedBox()),
        ShotSize.phone,
      );
      // AppData has asked for it; the files are read outside the test's clock.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.runAsync(() => env.repo.setLanguage(AppLanguage.bn));
      expect(env.repo.language.value, AppLanguage.bn);
    });

    testWidgets('the next test finds the data in English again', (tester) async {
      final env = await ShotEnv.load(tester);
      expect(env.repo.language.value, AppLanguage.en);
      expect(env.repo.meta(1).name, 'Al-Fatihah');
    });

    testWidgets('a test that is about Bangla asks for it', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      expect(env.repo.language.value, AppLanguage.bn);
      expect(env.store.settings.value.language, AppLanguage.bn);
      expect(env.repo.meta(1).name, 'আল-ফাতিহা');
      expect(env.repo.surahIfLoaded(2)!.ayah(2).translation, isNot(contains('Book')));
    });

    testWidgets('the app starts with the data of the saved language', (tester) async {
      rootBundle.clear();
      await tester.runAsync(() async {
        for (final language in AppLanguage.values) {
          final storage = MemoryStorage()
            ..settings = '{"settings":{"language":"${language.name}"}}';
          final (repo, store) = await loadApp(storage: storage);
          expect(repo.language.value, language);
          expect(BanglaText.isBangla(repo.meta(1).name), language == AppLanguage.bn);
          store.dispose();
        }
      });
    });
  });

  group('the way back', () {
    testWidgets('names the place, or is the plain one', (tester) async {
      final env = await ShotEnv.load(tester);
      await pumpShot(
        tester,
        AppFrame(
          repo: env.repo,
          store: env.store,
          child: const Column(children: [BackLink.plain(), BackLink('Library')]),
        ),
        ShotSize.phone,
      );
      expect(find.text('Back'), findsOneWidget);
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      expect(find.bySemanticsLabel('Back to Library'), findsOneWidget);
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      await settle(tester);
      expect(find.text('ফিরে যান'), findsOneWidget);
      expect(find.bySemanticsLabel('ফিরে যান'), findsOneWidget);
      expect(find.bySemanticsLabel('ফিরে যান: Library'), findsOneWidget);
    });
  });

  group('links out of the app', () {
    test('the tafsir of an ayah, in the language of the app', () {
      expect(
        '${tafsirOf(2, 255, AppLanguage.bn)}',
        'https://quran.com/bn/2:255/tafsirs/bn-tafseer-ibn-e-kaseer',
      );
      expect(
        '${tafsirOf(2, 255, AppLanguage.en)}',
        'https://quran.com/2:255/tafsirs/en-tafisr-ibn-kathir',
      );
    });

    test('pictures are searched for the first sense of a meaning', () {
      expect(pictureWords('to strike; to set forth (an example)'), 'to strike');
      expect(pictureWords('book, scripture'), 'book, scripture');
      expect(pictureWords('(the) sun'), 'sun');
      expect(pictureWords('  camel  [female]  '), 'camel');
      expect(pictureWords('(of)'), '(of)', reason: 'rather the brackets than nothing');
      final link = pictureSearch('to prostrate; to bow down');
      expect((link.host, link.path), ('www.google.com', '/search'));
      expect(link.queryParameters, {'tbm': 'isch', 'q': 'to prostrate'});
    });

    test('a link is opened by the opener, and a failure is told as false', () async {
      final opened = <Uri>[];
      addTearDown(() => debugLinkOpener = null);
      debugLinkOpener = (link) async {
        opened.add(link);
        return true;
      };
      expect(await openLink(tafsirOf(1, 1, AppLanguage.en)), isTrue);
      expect(opened, [tafsirOf(1, 1, AppLanguage.en)]);
      debugLinkOpener = (link) async => false;
      expect(await openLink(tafsirOf(1, 1, AppLanguage.en)), isFalse);
      debugLinkOpener = (link) => throw StateError('no browser');
      expect(await openLink(tafsirOf(1, 1, AppLanguage.en)), isFalse);
    });

    test('the texts of the links', () {
      expect(L10n.en.links.openTafsir(255), 'Open the tafsir of ayah 255 in the browser');
      expect(L10n.bn.links.openTafsir(255), 'আয়াত ২৫৫-এর তাফসীর ব্রাউজারে খুলুন');
    });
  });

  group('a note of a harf or a pronoun', () {
    testWidgets('comes from the test hook until the table is there', (tester) async {
      final env = await ShotEnv.load(tester);
      final word = env.repo.surahIfLoaded(1)!.ayah(1).words.first;
      await tester.runAsync(env.repo.loadPieceNotes);
      expect(pieceNote(word, 0)?.label, 'harf of jarr');
      addTearDown(() => debugPieceNotes = null);
      const note = PieceNote(label: 'harf of jarr', kind: 'k', meaning: 'with');
      debugPieceNotes = (word, index) => index == 0 ? note : null;
      expect(pieceNote(word, 0), note);
      expect(pieceNote(word, 1), isNull);
    });
  });
}

class _Keeper extends StatefulWidget {
  const _Keeper();

  @override
  State<_Keeper> createState() => _KeeperState();
}

class _KeeperState extends State<_Keeper> with FollowsDataLanguage {
  late Word _word = AppScope.of(context).repo.surahIfLoaded(1)!.ayah(1).words.first;

  @override
  void onDataLanguage() {
    AppScope.of(context).repo.wordAt(_word.loc).then((word) {
      if (mounted) setState(() => _word = word);
    });
  }

  @override
  Widget build(BuildContext context) => Text(_word.gloss);
}
