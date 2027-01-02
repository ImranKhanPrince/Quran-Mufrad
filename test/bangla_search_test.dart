import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/dictionary_rows.dart';
import 'package:mufradat/features/library/library_filter.dart';
import 'package:mufradat/features/reader/surah_search.dart';

/// The searches while the app is in Bangla. What they should find is taken from
/// the glosses under the words of the Quran, not from the wording of the
/// dictionary meanings.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo, english;
  late RootDictionary dictionary;
  setUpAll(() async {
    repo = await QuranRepo.load(language: AppLanguage.bn);
    english = await QuranRepo.load();
    dictionary = RootDictionary.of(repo);
    await dictionary.loadSearch();
    await RootDictionary.of(english).loadSearch();
  });

  /// The key of every word or root that [matches] name, a root by its letters.
  List<String> keysOf(List<RootMatch> matches) =>
      [for (final m in matches) m.root?.letters ?? m.via!.key.split('|').first];

  List<String> found(String query) => keysOf(dictionary.search(query));

  group('Bangla text', () {
    test('is read by the rules the index is made with', () {
      final lines = File('test/support/bangla_bases.txt').readAsLinesSync();
      expect(lines.length, greaterThan(500));
      for (final line in lines) {
        final words = line.split(' ');
        expect(BanglaText.bases(words.first), words.toSet(), reason: words.first);
      }
    });

    test('is the same in every encoding', () {
      // ড়, ঢ়, য় and ো as one character and as two.
      expect(BanglaText.normal('\u09DC\u09DD\u09DF'), '\u09A1\u09BC\u09A2\u09BC\u09AF\u09BC');
      expect(BanglaText.normal('ক\u09C7\u09BE'), 'ক\u09CB');
      expect(BanglaText.words('দ\u09DFা, ভ\u09DF'), BanglaText.words('দ\u09AF\u09BCা ভ\u09AF\u09BC'));
      expect(BanglaText.words("মু'মিন, মু’মিন (আল্লাহ্\u200Cর) ২:৫ and"), ['মুমিন', 'মুমিন', 'আল্লাহর']);
    });

    test('takes two spellings of one sound for one, but not two words', () {
      expect(BanglaText.near('নামায'), BanglaText.near('নামাজ'));
      expect(BanglaText.near('নবী'), BanglaText.near('নবি'));
      expect(BanglaText.near('মাছ'), isNot(BanglaText.near('মাস')));
      expect(BanglaText.near('ভয়'), BanglaText.normal('ভয়'));
      expect(BanglaText.near('সত্য'), 'সত্য');
    });
  });

  group('the Dictionary', () {
    test('finds a word by what the Quran glosses say', () {
      const expected = {
        'মূসা': 'مُوسَى',
        'পানি': 'موه',
        'পৃথিবী': 'أرض',
        'ফেরেশতা': 'ملك',
        'সূর্য': 'شمس',
        'চাঁদ': 'قمر',
        'আগুন': 'نور',
        'দিন': 'يوم',
        'মাছ': 'حوت',
        'মাস': 'شهر',
        'ক্ষমা': 'غفر',
        'মা': 'أمم',
      };
      expected.forEach((query, key) => expect(found(query).first, key, reason: query));
    });

    test('and nearly every word by the word it is glossed with most', () async {
      final index = (await repo.loadSearchIndex()).bangla!;
      var asked = 0;
      final missed = <String>[];
      for (var id = 0; id < repo.lemmas.length; id += 37) {
        final lemma = repo.lemmas[id];
        final said = <String, int>{};
        for (final loc in (await repo.occurrences(lemma)).take(40)) {
          final gloss = (await repo.wordAt(loc)).gloss.replaceAll(RegExp(r'\([^)]*\)?'), '');
          for (final word in index.telling(gloss)) {
            said[word] = (said[word] ?? 0) + 1;
          }
        }
        if (said.isEmpty) continue;
        final most = said.entries.reduce((a, b) => b.value > a.value ? b : a).key;
        asked++;
        if (!index.find(repo.lemmas, most).containsKey(id)) missed.add('${lemma.key} $most');
      }
      expect(asked, greaterThan(120));
      expect(missed.length, lessThanOrEqualTo(asked ~/ 50), reason: '$missed');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('with any ending, encoding and spelling, and from its start', () {
      final water = found('পানি').first;
      for (final query in ['পানির', 'পানিকে', 'পানিতে', ' পানি ', 'পান\u09BF,']) {
        expect(found(query).first, water, reason: query);
      }
      expect(found('মুসা').first, 'مُوسَى');
      expect(found('মুছা').first, 'مُوسَى');
      expect(found('চাদ').first, 'قمر');
      expect(found('নবি').first, found('নবী').first);
      expect(found('ফেরেস্তা').first, 'ملك');
      for (final query in ['ফেরে', 'ফেরেশ', 'ফেরেশত']) {
        expect(found(query), contains('ملك'), reason: query);
      }
      expect(found('ভ\u09DF').first, found('ভ\u09AF\u09BC').first);
    });

    test('a verb of two words by both of them, at every letter', () {
      final belief = found('বিশ্বাস').first;
      expect(belief, 'أمن');
      for (final query in ['বিশ্বাস ', 'বিশ্বাস ক', 'বিশ্বাস কর', 'বিশ্বাস করা', 'বিশ্বাস করো']) {
        expect(found(query).first, belief, reason: query);
      }
    });

    test('not by what only looks like it', () {
      expect(found('মাছ'), isNot(contains('شهر')));
      expect(found('মাস'), isNot(contains('حوت')));
      // মাটি and মানুষ only begin with it.
      expect(found('মা'), isNot(contains('ترب')));
      expect(found('মা'), isNot(contains('أنس')));
      expect(found('কম্পিউটার'), isEmpty);
      expect(found('ব্যাংক'), isEmpty);
      // Neighbours: "of Musa" stands in the glosses of other words as well.
      expect(found('পৃথিবী').length, lessThan(6));
    });

    test('a phrase that no word means by each of its words', () {
      expect(found('সূর্য ও চাঁদ').take(2), unorderedEquals(['شمس', 'قمر']));
    });

    test('and a root by the note the user wrote', () {
      final root = repo.rootByLetters('كتب')!;
      String note(RootInfo r) => r == root ? 'লেখালেখির ম\u09C2ল' : '';
      for (final query in ['মূল', 'মুল', 'লেখালেখি']) {
        final match = dictionary.search(query, noteOf: note).firstWhere((m) => m.root == root);
        expect(match.kind, RootMatchKind.note, reason: query);
      }
    });

    test('before the full index is there, by the dictionary meanings', () async {
      final early = RootDictionary.of(await QuranRepo.load(language: AppLanguage.bn));
      expect(early.searchReady.value, isFalse);
      final word = early.repo.lemmaByKey('مُوسَى|')!;
      expect(early.search(word.gloss).first.via, word);
    });

    test('a row says why it is listed', () {
      for (final query in ['পানি', 'আগুন', 'সত্য', 'মুসা', 'দেশ']) {
        for (final match in dictionary.search(query)) {
          final (:gloss, :also) = matchedMeaning(match, query);
          expect(gloss, match.via!.gloss);
          expect('$gloss $also'.trim(), isNotEmpty);
          if (also.isEmpty) {
            expect(BanglaText.says(gloss, match.english, query), isTrue, reason: '$query $gloss');
          } else {
            expect(also, match.english);
            expect(BanglaText.words(gloss), isNot(contains(also)));
          }
        }
      }
    });

    test('English and Arabic are found as in English mode', () {
      final other = RootDictionary.of(english);
      for (final query in [
        'believe', 'believers', 'said', 'to go', 'moses', 'village', 'day of judgment', 'bel', 'in',
        'آمن', 'كتب', 'يؤمنون', 'xyz', 'colour',
      ]) {
        List<Object?> of(RootDictionary d) => [
              for (final m in d.search(query)) (m.root?.letters, m.via?.key, m.kind, m.english),
            ];
        expect(of(dictionary), of(other), reason: query);
        for (final (i, m) in dictionary.search(query).take(5).indexed) {
          final there = other.search(query)[i];
          expect(matchedMeaning(m, query).also, matchedMeaning(there, query).also, reason: query);
        }
      }
    });

    test('in English mode Bangla finds nothing, and a change is felt at once', () async {
      final d = RootDictionary.of(english);
      expect(d.search('মূসা'), isEmpty);
      await english.setLanguage(AppLanguage.bn);
      expect(d.searchReady.value, isTrue);
      expect(keysOf(d.search('মূসা')).first, 'مُوسَى');
      await english.setLanguage(AppLanguage.en);
      expect(d.search('মূসা'), isEmpty);
    });
  });

  group('the Library', () {
    late SearchIndex index;
    late List<WordEntry> entries;
    setUpAll(() async {
      index = await repo.loadSearchIndex();
      final store = await UserStore.open(repo: repo, storage: MemoryStorage());
      addTearDown(store.dispose);
      for (final key in ['مُوسَى|', 'شَمْس|شمس', 'قَمَر|قمر', 'حُوت|حوت', 'شَهْر|شهر', 'آمَنَ|أمن']) {
        store.setFlag(repo.lemmaByKey(key)!, Flag.meaning, true);
      }
      entries = store.entries;
    });

    List<String> words(String query, [SearchIndex? index]) => [
          for (final e in filterWords(repo, entries, LibraryFilter(search: query), index: index))
            e.lemma.text,
        ]..sort();

    test('finds the words of the user', () {
      expect(words('', index), hasLength(6));
      expect(words('মূসা', index), ['مُوسَى']);
      expect(words('মুছা', index), ['مُوسَى']);
      expect(words('সূর্যের', index), ['شَمْس']);
      expect(words('মাছ', index), ['حُوت']);
      expect(words('বিশ্বাস করা', index), ['آمَنَ']);
      expect(words('সূর্য ও চাঁদ', index), ['شَمْس', 'قَمَر']);
      expect(words('কম্পিউটার', index), isEmpty);
      expect(words('believe', index), ['آمَنَ']);
      expect(words('قمر', index), ['قَمَر']);
    });

    test('also before the index is there', () {
      expect(words(repo.lemmaByKey('مُوسَى|')!.gloss), ['مُوسَى']);
      expect(words('believ'), ['آمَنَ']);
      expect(words('কম্পিউটার'), isEmpty);
    });

    test('and roots by their notes', () {
      final roots = <CollectedRoot>[(root: repo.rootByLetters('قمر')!, words: const [])];
      List<CollectedRoot> of(String query) => filterRoots(
            repo,
            roots,
            query,
            noteOf: (_) => 'আকাশের আলো',
            index: index,
          );
      expect(of('আলো'), roots);
      expect(of('মাটি'), isEmpty);
    });
  });

  group('the surah search', () {
    List<String> surahs(String query, [QuranRepo? from]) =>
        [for (final hit in searchSurahs((from ?? repo).surahs, query)) '$hit'];

    test('knows a surah by its Bangla names and its meaning', () {
      const expected = {
        'বাকারা': '2', 'আল-বাকারা': '2', 'আল বাকারাহ': '2', 'সূরা বাকারা': '2', 'সুরা বাকারা': '2',
        'গাভী': '2', 'ফাতেহা': '1', 'ইয়াসিন': '36', 'ইয়াছিন': '36', 'তাহা': '20', 'কাফেরুন': '109',
        'বনি ইসরাইল': '17', 'ইনশিরাহ': '94', 'দাহর': '76', 'লাহাব': '111', 'মুজাম্মিল': '73',
        'ইব্রাহিম': '14', 'মোহাম্মদ': '47', 'এখলাস': '112', 'কোরাইশ': '106', 'আর রাহমান': '55',
      };
      expected.forEach((query, number) => expect(surahs(query), [number], reason: query));
      expect(surahs('জুমার'), contains('39'));
      for (final surah in repo.surahs) {
        for (final name in [surah.name, surah.meaning, ...surah.otherNames]) {
          expect(surahs(name), contains('${surah.number}'), reason: name);
        }
      }
      expect(surahs('কম্পিউটার'), isEmpty);
    });

    test('reads Bangla digits, in both languages of the app', () {
      for (final from in [repo, english]) {
        expect(surahs('২:২৫৫', from), ['2:255']);
        expect(surahs('২ঃ২৫৫', from), ['2:255']);
        expect(surahs('১১৪', from), ['114']);
        expect(surahs('২:২৮৭', from), isEmpty);
        expect(surahs('১১', from), surahs('11', from));
        expect(surahs('٢:٢٥٥', from), ['2:255']);
      }
    });

    test('finds Latin and Arabic names as before', () {
      for (final query in ['baqarah', 'cow', 'البقرة', 'ya sin', 'Al-', 'light', '2:5', '']) {
        expect(surahs(query), surahs(query, english), reason: query);
      }
      expect(surahs('বাকারা', english), isEmpty);
    });
  });
}
