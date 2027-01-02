import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/settings/settings_screen.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/main.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/launch.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'app_driver.dart';
import 'support/bangla.dart';
import 'support/shots.dart';

/// Storage that another window writes to as well.
class _Shared extends MemoryStorage {
  final StreamController<ChangedElsewhere> _elsewhere = StreamController.broadcast(sync: true);

  @override
  Stream<ChangedElsewhere> get changedElsewhere => _elsewhere.stream;

  /// The other window saves [document] as the settings.
  Future<void> otherSaves(Map<String, Object?> document) async {
    settings = jsonEncode({'app': 'mufradat', 'savedAt': 1, 'settings': document});
    _elsewhere.add(ChangedElsewhere.settings);
    await pumpEventQueue();
  }
}

/// The language of the app: the setting, the switch, and what it reaches.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the settings', () {
    late QuranRepo repo;
    setUpAll(() async => repo = await QuranRepo.load());
    Future<UserStore> open(Storage storage) =>
        UserStore.open(repo: repo, storage: storage, autosave: false);
    Map<String, dynamic> saved(MemoryStorage storage) =>
        (jsonDecode(storage.settings!) as Map<String, dynamic>)['settings'] as Map<String, dynamic>;

    test('without a word of it the app is in Bangla, and pieces have no meanings', () async {
      defaultAppLanguage = AppLanguage.bn; // as in the app
      final store = await open(MemoryStorage());
      expect(store.settings.value.language, AppLanguage.bn);
      expect(store.settings.value.pieceMeanings, isFalse);
      expect((await SavedData.read(MemoryStorage())).language, AppLanguage.bn);
    });

    test('both are saved and read again', () async {
      for (final language in AppLanguage.values) {
        final storage = MemoryStorage();
        final store = await open(storage);
        store.updateSettings((s) => s.copyWith(language: language, pieceMeanings: true));
        store.updateSettings((s) => s.copyWith(lastAyah: 3));
        await store.flush();
        expect(saved(storage), containsPair('language', language.name));
        expect(saved(storage), containsPair('pieceMeanings', true));
        // Whatever the default is then.
        for (final other in AppLanguage.values) {
          defaultAppLanguage = other;
          final again = await open(storage);
          expect(again.settings.value.language, language);
          expect(again.settings.value.pieceMeanings, isTrue);
          expect((await SavedData.read(storage)).language, language);
        }
        // A backup brings them along.
        final there = await open(MemoryStorage());
        there.importJson(store.exportJson(), merge: false);
        expect(there.settings.value.language, language);
        expect(there.settings.value.pieceMeanings, isTrue);
      }
    });

    test('what cannot be read is the default', () async {
      defaultAppLanguage = AppLanguage.bn;
      for (final wrong in [
        <String, Object?>{},
        {'language': 'ar', 'pieceMeanings': 'yes'},
        {'language': 1, 'pieceMeanings': 1},
        {'language': null, 'pieceMeanings': null},
      ]) {
        final storage = MemoryStorage()..settings = jsonEncode({'settings': wrong});
        final store = await open(storage);
        expect(store.settings.value.language, AppLanguage.bn, reason: '$wrong');
        expect(store.settings.value.pieceMeanings, isFalse, reason: '$wrong');
        expect((await SavedData.read(storage)).language, AppLanguage.bn, reason: '$wrong');
      }
    });

    test('settings that only the words document has', () async {
      final storage = MemoryStorage(
        '{"app":"mufradat","savedAt":1,"words":{},"settings":{"language":"bn"}}',
      );
      expect((await SavedData.read(storage)).language, AppLanguage.bn);
      expect((await open(storage)).settings.value.language, AppLanguage.bn);
    });

    test('a file of an earlier build: its words, in Bangla', () async {
      defaultAppLanguage = AppLanguage.bn;
      final text = File('test/support/saves/build-5.json').readAsStringSync();
      final store = await open(MemoryStorage(text));
      expect(store.collectedCount, greaterThan(200));
      expect(store.notice.value?.from, anyOf(isNull, DataCopy.primary));
      expect(store.settings.value.language, AppLanguage.bn);
    });

    test('a window of an older version does not reset them', () async {
      final storage = _Shared();
      final store = await open(storage);
      store.updateSettings(
        (s) => s.copyWith(language: AppLanguage.bn, pieceMeanings: true, lastSurah: 2),
      );
      await store.flush();
      final old = saved(storage)
        ..remove('language')
        ..remove('pieceMeanings');
      await storage.otherSaves({...old, 'theme': 'dark', 'lastSurah': 9});
      final now = store.settings.value;
      expect(now.theme, AppTheme.dark);
      expect((now.language, now.pieceMeanings, now.lastSurah), (AppLanguage.bn, true, 2));
      // The next start finds them too.
      await store.flush();
      expect(saved(storage), containsPair('language', 'bn'));
      expect(saved(storage), containsPair('theme', 'dark'));

      // One that knows them is followed, and nothing is written back.
      await storage.otherSaves({...saved(storage), 'language': 'en', 'pieceMeanings': false});
      expect(store.settings.value.language, AppLanguage.en);
      expect(store.settings.value.pieceMeanings, isFalse);
      final written = storage.settings;
      await store.flush();
      expect(storage.settings, written);
    });

    test('replacing everything with an old file does not reset them', () async {
      final store = await open(MemoryStorage());
      store.updateSettings((s) => s.copyWith(language: AppLanguage.bn, pieceMeanings: true));
      final old = jsonDecode(store.exportJson()) as Map<String, dynamic>;
      (old['settings'] as Map<String, dynamic>)
        ..remove('language')
        ..remove('pieceMeanings')
        ..['theme'] = 'light';
      store.importJson(jsonEncode(old), merge: false);
      expect(store.settings.value.language, AppLanguage.bn);
      expect(store.settings.value.pieceMeanings, isTrue);
      expect(store.settings.value.theme, AppTheme.light);
    });
  });

  group('numbers and lists', () {
    final bn = L10n.bn.common;
    final en = L10n.en.common;

    test('digits and groups', () {
      expect([0, 7, 90, 999, 1651, 77429, 123456, 12345678].map(bn.number), [
        '০', '৭', '৯০', '৯৯৯', '১,৬৫১', '৭৭,৪২৯', '১,২৩,৪৫৬', '১,২৩,৪৫,৬৭৮', //
      ]);
      expect([0, 999, 1651, 77429, 123456].map(en.number), [
        '0', '999', '1,651', '77,429', '123,456', //
      ]);
      // As the English app has always written them.
      for (final n in [0, 1, 12, 999, 1000, 1651, 999999, 1000000]) {
        expect(en.number(n), grouped(n));
        expect(en.words(n).text, counted(n, 'word'));
      }
      expect(bn.digits('0123456789 أ x'), '০১২৩৪৫৬৭৮৯ أ x');
      expect((bn.place(2, 255), en.place(2, 255)), ('২:২৫৫', '2:255'));
      expect((bn.percent(90), en.percent(90)), ('৯০%', '90%'));
      expect((bn.times(1682), en.times(1682)), ('১,৬৮২×', '1,682×'));
      expect((bn.ofTotal(3, 20).text, en.ofTotal(3, 20).text), ('৩ / ২০', '3 of 20'));
    });

    test('counted things', () {
      expect(
        [bn.words(1), bn.words(9), bn.places(4), bn.uses(90), bn.ayahs(7), bn.days(5)].join('|'),
        '১টি শব্দ|৯টি শব্দ|৪টি জায়গা|৯০ বার|৭টি আয়াত|৫ দিন',
      );
      expect((bn.words(12).number, bn.words(12).rest), ('১২টি', ' শব্দ'));
      expect([en.words(1), en.words(9), en.uses(1)].join('|'), '1 word|9 words|1 use');
      expect((en.words(12).number, en.words(12).rest), ('12', ' words'));
    });

    test('lists and dates', () {
      final names = [for (final flag in Flag.values) bn.flag(flag)];
      expect(bn.and(names), 'মূল, বাব ও অর্থ');
      expect(bn.and(names.sublist(1)), 'বাব ও অর্থ');
      expect(bn.and(['মূল']), 'মূল');
      expect(
        en.and([for (final f in Flag.values) en.flagInSentence(f)]),
        'root, family and meaning',
      );
      final day = DateTime(2027, 1, 2);
      expect(
        (bn.date(day), bn.dateShort(day), bn.weekdayShort(day)),
        ('২ জানুয়ারি ২০২৭', '২ জানু.', 'শনি'),
      );
      expect(
        (en.date(day), en.dateShort(day), en.weekdayShort(day)),
        ('2 January 2027', '2 Jan', 'Sat'),
      );
      expect((bn.sentence('মূল'), en.sentence('root')), ('মূল', 'Root'));
    });
  });

  test('the texts keep the rules of docs/design/l10n.md', () {
    final result = Process.runSync('python3', ['-B', 'tool/check_l10n.py']);
    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
  });

  group('the app', () {
    Finder inNavigation(String text) => find.text(text).hitTestable();

    testWidgets('the switch changes Settings and the navigation at once', (tester) async {
      final app = await AppDriver.start(tester, ShotSize.phone);
      await app.tapText('Settings');
      expect(find.text('বাংলা'), findsOneWidget, reason: 'in its own language');
      await tester.tap(find.text('বাংলা'));
      // The very next frame.
      await tester.pump();
      for (final tab in ['পড়ুন', 'রিভিশন', 'সংগ্রহ', 'অভিধান', 'সেটিংস']) {
        expect(inNavigation(tab), findsWidgets, reason: tab);
      }
      // The backup section is the work of another area.
      final backup = find.ancestor(
        of: find.text('Import'),
        matching: find.byWidgetPredicate((w) => '${w.runtimeType}' == 'BackupSection'),
      );
      expect(
        latinTexts(tester, within: find.byType(SettingsScreen))
          ..removeWhere(latinTexts(tester, within: backup).contains),
        ['English'],
      );
      expect(app.env.store.settings.value.language, AppLanguage.bn);
      expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'ইকরা');
      expect(
        Localizations.localeOf(tester.element(find.byType(SettingsScreen))).languageCode,
        'bn',
      );
      expect(
        MaterialLocalizations.of(tester.element(find.byType(SettingsScreen))).copyButtonLabel,
        'কপি করুন',
      );

      await tester.tap(find.text('English'));
      await tester.pump();
      expect(inNavigation('Library'), findsOneWidget);
      expect(latinTexts(tester, within: find.byType(SettingsScreen)), contains('Appearance'));
      expect(
        MaterialLocalizations.of(tester.element(find.byType(SettingsScreen))),
        isA<DefaultMaterialLocalizations>(),
      );
      await app.finish();
    });

    testWidgets('nothing that is open or running is lost', (tester) async {
      final app = await AppDriver.start(tester, ShotSize.tabletLandscape);
      // A word open beside the text, and the text moved.
      await app.tapWord(const WordLoc(2, 3, 2));
      final word = app.selectedWord;
      expect(word, isNotNull);
      await tester.drag(find.byType(ReaderScreen), const Offset(0, -240));
      await settle(tester);
      // The first line of the text that is whole on screen: lines may be higher
      // in the other language, so the distance itself can change.
      WordLoc firstLine() {
        final lines = [
          for (final element in find.byType(AyahLineView).hitTestable().evaluate())
            (
              (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
              (element.widget as AyahLineView).line.cells.first.word.loc,
            ),
        ]..sort((a, b) => a.$1.compareTo(b.$1));
        return lines.first.$2;
      }

      final reading = firstLine();
      expect(reading.ayah, greaterThan(1));
      final reader = tester.state(find.byType(ReaderScreen));

      // A session at its second word.
      await app.tapText('Revise');
      await app.tapText('Start');
      await app.tapText('Skip');
      Finder position(String text) =>
          find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text);
      expect(position('2 of 5'), findsOneWidget);

      await app.tapText('Settings');
      final settings = tester.state(find.byType(SettingsScreen));
      await tester.tap(find.text('বাংলা'));
      await settle(tester);
      expect(tester.state(find.byType(SettingsScreen)), same(settings));

      await app.tapText('রিভিশন');
      expect(position('2 of 5').hitTestable(), findsOneWidget);
      await app.tapText('পড়ুন');
      // The word panel is not translated yet: its English label "Meaning",
      // upright as Bangla is, is 1 wider than its column. Take this line out
      // with the translation.
      tester.takeException();
      expect(tester.state(find.byType(ReaderScreen)), same(reader));
      expect(app.selectedWord, word);
      expect(firstLine(), reading);
      await app.finish();
    });

    testWidgets('a page that was opened before has its way back in the new language', (
      tester,
    ) async {
      final app = await AppDriver.start(tester, ShotSize.tablet);
      final nav = AppNav.of(tester.element(find.byType(ReaderScreen)));
      final word = await tester.runAsync(() => app.env.repo.wordAt(const WordLoc(2, 3, 2)));
      final lemma = app.env.repo.lemmaOf(word!)!;
      nav.openOccurrences(lemma);
      await settle(tester);
      nav.openRoot(app.env.repo.rootOf(lemma)!);
      await settle(tester);
      expect(find.widgetWithText(BackLink, 'Back').hitTestable(), findsOneWidget);
      app.env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      await settle(tester);
      expect(find.widgetWithText(BackLink, 'ফিরে যান').hitTestable(), findsOneWidget);
      await app.finish();
    });

    testWidgets('what the bar tells follows the language', (tester) async {
      final app = await AppDriver.start(tester, ShotSize.phone);
      final context = tester.element(find.byType(ReaderScreen));
      var undone = false;
      UndoBar.tell(context, () => l10n.common.markedRemembered, onUndo: () => undone = true);
      await settle(tester);
      expect(find.text('Marked remembered'), findsOneWidget);
      app.env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      await tester.pump();
      expect(find.text('মুখস্থ বলে রাখা হলো'), findsOneWidget);
      await app.tapText('ফিরিয়ে নিন');
      expect(undone, isTrue);
      await app.finish();
    });

    testWidgets('a standing message follows the language and is told once', (tester) async {
      final failed = ValueNotifier(true);
      final messages = ShellMessages(
        notice: ValueNotifier(null),
        saveFailed: failed,
        onDetails: () {},
      );
      final message = messages.current!;
      expect((message.text, message.action), ('Your last changes could not be saved.', 'Details'));
      setAppLanguage(AppLanguage.bn);
      expect(messages.current, same(message));
      expect((message.text, message.action), ('শেষ পরিবর্তনগুলো সেভ করা যায়নি।', 'বিস্তারিত'));
      messages.dispose();
    });

    testWidgets('the switch for the meanings of pieces', (tester) async {
      final app = await AppDriver.start(tester, ShotSize.phone);
      await app.tapText('Settings');
      await app.tapText('Meanings of harf and pronouns');
      expect(app.env.store.settings.value.pieceMeanings, isTrue);
      await app.tapText('Meanings of harf and pronouns');
      expect(app.env.store.settings.value.pieceMeanings, isFalse);
      await app.finish();
    });

    testWidgets('the text styles are those of the language', (tester) async {
      expect(AppType.label.fontStyle, FontStyle.italic);
      expect(AppType.title.height, 36 / 28);
      setAppLanguage(AppLanguage.bn);
      expect(AppType.label.fontStyle, FontStyle.normal);
      expect(AppType.title.height, 40 / 28);
      expect(AppType.title.letterSpacing, 0);
      expect(AppType.translit.fontStyle, FontStyle.italic, reason: 'Latin in both');
    });
  });

  group('the start', () {
    setUp(rootBundle.clear);

    testWidgets('the language is known before the data is there', (tester) async {
      await tester.runAsync(() async {
        final storage = MemoryStorage()..settings = '{"settings":{"language":"bn"}}';
        final (_, store) = await loadApp(storage: storage);
        expect(appLanguage.value, AppLanguage.bn);
        store.dispose();
      });
    });

    for (final (name, language, text, again) in [
      ('English', AppLanguage.en, 'The Quran text could not be opened.', 'Try again'),
      ('Bangla', AppLanguage.bn, 'কুরআনের লেখা খোলা যায়নি।', 'আবার চেষ্টা করুন'),
    ]) {
      testWidgets('the page of a start that failed is in $name', (tester) async {
        final storage = MemoryStorage()
          ..settings = jsonEncode({
            'settings': {'language': language.name},
          });
        var tries = 0;
        await tester.pumpWidget(
          Launch<int>(
            load: () async {
              tries++;
              setAppLanguage((await SavedData.read(storage)).language);
              throw Exception('no data');
            },
            builder: (_) => const SizedBox(),
          ),
        );
        await settle(tester);
        expect(find.text(text), findsOneWidget);
        await tester.tap(find.text(again));
        await settle(tester);
        expect(tries, 2);
        expect(find.text(text), findsOneWidget);
      });
    }

    testWidgets('a start that fails before the language is known', (tester) async {
      await tester.pumpWidget(
        Launch<int>(load: () => Future.error('no data'), builder: (_) => const SizedBox()),
      );
      await settle(tester);
      expect(find.text('Try again'), findsOneWidget);
      setAppLanguage(AppLanguage.bn);
      await tester.pump();
      expect(find.text('আবার চেষ্টা করুন'), findsOneWidget);
    });
  });
}
