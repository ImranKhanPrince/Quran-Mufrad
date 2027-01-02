import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/l10n/l10n.dart';

/// The meanings of harf and pronouns (assets/data/pieces.json, from
/// tool/pieces/*.tsv by tool/build_pieces.py): over the whole Quran, at the
/// places the table names, and at forty places chosen by hand.
///
/// The wording of the table is still being changed, so the tests compare with
/// the table itself, or assert the kind of a piece by its code.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  final words = <Word>[];
  final byPacked = <int, Word>{};
  final rows = _Tsv.read('tool/pieces/meanings.tsv');
  final places = _Tsv.read('tool/pieces/places.tsv');
  setUpAll(() async {
    repo = await QuranRepo.load(pieceNotes: true);
    for (var s = 1; s <= 114; s++) {
      for (final ayah in (await repo.surah(s)).ayahs) {
        words.addAll(ayah.words);
      }
    }
    for (final w in words) {
      byPacked[w.loc.packed] = w;
    }
  });
  tearDown(() => setAppLanguage(AppLanguage.en));

  String at(Word w, int i) => '${w.loc.label} piece $i ${w.segments[i].form}';

  /// Whether piece [i] of [w] is a harf or a pronoun: the rule by which the
  /// table was made (pieces.tsv of this round), written again here.
  bool isParticleOrPronoun(Word w, int i) {
    final tags = w.segments[i].tags;
    if (tags.pos == 'P' || tags.isPrefix || tags.isSuffix) return true;
    if (tags.pos == 'N' && const {'PRON', 'DEM', 'REL', 'INTG', 'COND'}.any(tags.has)) {
      return true;
    }
    if (i != w.mainSegment || !w.hasLemma) return false;
    final lemma = repo.lemmas[w.lemmaId];
    return lemma.rootId < 0 &&
        lemma.kind != 'PN' &&
        (lemma.pos == 'P' ||
            const {'PRON', 'DEM', 'REL', 'T', 'LOC', 'NV'}.contains(lemma.kind) ||
            const {
              'ماذا|', 'أَيْن|', 'كَم|', 'مَتَى|', 'أَنَّى|', 'كَأَيِّن|', 'مَهْما|', 'أَيّان|', //
            }.contains(lemma.key));
  }

  /// The row of the table that piece [i] of [w] joins, by the key of
  /// pieces-meanings.md, section 1.
  final rowByKey = {
    for (final r in rows.lines)
      if (r['row_type'] == 'piece')
        '${r['piece_stored']}\t${r['tags']}\t${r['lemma_key']}\t${r['attachment']}': r,
  };
  Map<String, String>? rowOf(Word w, int i) {
    final s = w.segments[i];
    final attachment = s.tags.isPrefix
        ? 'attached-prefix'
        : s.tags.isSuffix
        ? 'attached-suffix'
        : w.segments.length == 1
        ? 'whole word'
        : 'stem of a word with attachments';
    final key = i == w.mainSegment && w.hasLemma ? repo.lemmas[w.lemmaId].key : '';
    return rowByKey['${s.form}\t${s.tags}\t$key\t$attachment'];
  }

  final lineAt = {for (final p in places.lines) '${p['packed']} ${p['piece_index']}': p};

  /// The texts the table gives piece [i] of [w] in [lang] ('en' or 'bn'), as
  /// (code, label, meaning, remark): the row's, the role's and the line's.
  (String, String, String, String) expected(Word w, int i, String lang) {
    final r = rowOf(w, i)!;
    var code = r['kind_code']!, label = r['label_$lang']!;
    var show = r['show']!, text = r['meaning_$lang']!;
    if (r['roles']!.isNotEmpty) {
      final role = debugPieceRole(w, i)!;
      text = _byRole(r['by_role_$lang']!)[role]!;
      code = code.startsWith('PIYYA')
          ? code
          : switch (role) {
              'subject' => 'PSUBJ',
              'alone' => 'PALONE',
              _ => 'PATT',
            };
      label = _kindLabel(rows, code, lang);
    }
    final line = lineAt['${w.loc.packed} $i'];
    if (line != null) {
      if (line['show']!.isNotEmpty) (show, text) = (line['show']!, line['meaning_$lang']!);
      if (line['kind_code']!.isNotEmpty) (code, label) = (line['kind_code']!, line['label_$lang']!);
    }
    return show == 'remark' ? (code, label, '', text) : (code, label, text, '');
  }

  group('over the whole Quran', () {
    test('every harf and pronoun has a note in both languages, and nothing else', () {
      final counted = <String, int>{};
      var others = 0;
      for (final w in words) {
        for (var i = 0; i < w.segments.length; i++) {
          setAppLanguage(AppLanguage.en);
          final en = pieceNote(w, i);
          setAppLanguage(AppLanguage.bn);
          final bn = pieceNote(w, i);
          if (!isParticleOrPronoun(w, i)) {
            others++;
            expect((en, bn), (null, null), reason: at(w, i));
            continue;
          }
          expect(en, isNotNull, reason: at(w, i));
          expect(bn, isNotNull, reason: at(w, i));
          for (final note in [en!, bn!]) {
            expect(note.label, isNotEmpty, reason: at(w, i));
            expect(note.kind, isNotEmpty, reason: at(w, i));
            expect(note.meaning.isEmpty != note.remark.isEmpty, isTrue, reason: at(w, i));
          }
          expect(bn.label, matches(RegExp('[\u0980-\u09FF]')), reason: at(w, i));
          expect('${bn.label}${bn.meaning}${bn.remark}', isNot(matches(RegExp('[A-Za-z0-9]'))));
          final code = pieceKindCode(w, i)!;
          counted[code] = (counted[code] ?? 0) + 1;
        }
      }
      final total = counted.values.fold(0, (a, b) => a + b);
      final inTable = rows.lines
          .where((r) => r['row_type'] == 'piece')
          .fold(0, (n, r) => n + int.parse(r['places']!));
      expect(total, inTable);
      expect(total, greaterThan(70000)); // 78,745 with the table of this round
      expect(others, greaterThan(50000));
      printOnFailure('pieces with a note by kind: $counted');
    });

    test('each note is what its row, the role of the pronoun and its place line say', () {
      for (final lang in ['en', 'bn']) {
        setAppLanguage(lang == 'bn' ? AppLanguage.bn : AppLanguage.en);
        for (final w in words) {
          for (var i = 0; i < w.segments.length; i++) {
            if (rowOf(w, i) == null) continue;
            final (code, label, meaning, remark) = expected(w, i, lang);
            final note = pieceNote(w, i)!;
            expect(
              (pieceKindCode(w, i), note.label, note.meaning, note.remark),
              (code, label, meaning, remark),
              reason: '$lang ${at(w, i)}',
            );
          }
        }
      }
    });

    test('every place line is the note at its place', () {
      expect(places.lines.length, greaterThan(1000));
      for (final lang in ['en', 'bn']) {
        setAppLanguage(lang == 'bn' ? AppLanguage.bn : AppLanguage.en);
        for (final line in places.lines) {
          final w = byPacked[int.parse(line['packed']!)]!;
          final i = int.parse(line['piece_index']!);
          final where = '$lang ${line['place']} piece $i';
          expect(w.segments[i].form, line['piece_stored'], reason: where);
          final note = pieceNote(w, i)!;
          if (line['show']!.isNotEmpty) {
            final text = line['meaning_$lang']!;
            expect(line['show'] == 'remark' ? note.remark : note.meaning, text, reason: where);
          }
          if (line['kind_code']!.isNotEmpty) {
            expect(pieceKindCode(w, i), line['kind_code'], reason: where);
            expect(note.label, line['label_$lang'], reason: where);
            expect(note.kind, line['kind_$lang'], reason: where);
            expect(note.term, line['term_ar'], reason: where);
          }
        }
      }
    });

    test('the role of every pronoun is the one the table counted', () {
      final found = <Map<String, String>, Map<String, int>>{};
      for (final w in words) {
        for (var i = 0; i < w.segments.length; i++) {
          final r = rowOf(w, i);
          if (r == null || r['roles']!.isEmpty) continue;
          final role = debugPieceRole(w, i)!;
          final counts = found[r] ??= {};
          counts[role] = (counts[role] ?? 0) + 1;
        }
      }
      final pronounRows = rows.lines.where((r) => r['roles']!.isNotEmpty).toList();
      expect(found.length, pronounRows.length);
      for (final r in pronounRows) {
        final counts = {
          for (final part in r['roles']!.split('; '))
            part.substring(0, part.lastIndexOf(' ')): int.parse(
              part.substring(part.lastIndexOf(' ') + 1),
            ),
        };
        expect(found[r], counts, reason: 'row ${r['row']} ${r['piece_stored']} ${r['tags']}');
      }
      // The role is the same in Bangla, where segmentLabel speaks Bangla.
      setAppLanguage(AppLanguage.bn);
      for (final w in words.take(8000)) {
        for (var i = 0; i < w.segments.length; i++) {
          final r = rowOf(w, i);
          if (r == null || r['roles']!.isEmpty) continue;
          expect(found[r]!.containsKey(debugPieceRole(w, i)), isTrue, reason: at(w, i));
        }
      }
    });
  });

  group('at single places', () {
    Word word(String place) {
      final [s, a, n] = place.split(':').map(int.parse).toList();
      return byPacked[WordLoc(s, a, n).packed]!;
    }

    // Place, piece, kind code and, where it says something, the role.
    const chosen = [
      ('1:1:1', 0, 'P', null), // بِ of بِسْمِ
      ('1:1:3', 0, 'DET', null),
      ('1:5:1', 0, 'PIYYA', 'object'), // إِيَّاكَ
      ('1:5:3', 0, 'CONJ', null),
      ('1:6:1', 1, 'PATT', 'object'), // ٱهْدِنَا
      ('1:7:2', 0, 'NREL', null),
      ('1:7:3', 1, 'PSUBJ', 'subject'), // أَنْعَمْتَ
      ('1:7:4', 1, 'PATT', 'after-harf'), // عَلَيْهِمْ
      ('2:1:1', 0, 'INL', null), // الٓمٓ
      ('2:2:1', 1, 'DIST', null), // the lām of ذَٰلِكَ
      ('2:2:1', 2, 'ADDR', null), // the kāf of ذَٰلِكَ
      ('2:2:3', 0, 'NEGJINS', null), // لَا رَيْبَ
      ('2:2:5', 0, 'P', null), // فِي of فِيهِ
      ('2:2:5', 1, 'PATT', 'after-harf'), // هِ of فِيهِ
      ('2:4:9', 1, 'PATT', 'place-noun'), // قَبْلِكَ
      ('2:4:11', 0, 'PALONE', 'alone'), // هُمْ
      ('2:5:5', 1, 'PATT', 'possessive'), // رَّبِّهِمْ
      ('2:6:1', 0, 'ACC', null), // إِنَّ
      ('2:6:8', 0, 'LAM', null), // لَمْ تُنذِرْهُمْ
      ('2:8:11', 0, 'P', null), // the extra بِ of بِمُؤْمِنِينَ
      ('2:11:4', 0, 'PRO', null), // لَا تُفْسِدُوا۟
      ('2:12:2', 1, 'PATT', 'after-inna'), // إِنَّهُمْ
      ('2:23:1', 1, 'CONDJ', null), // وَإِن
      ('2:24:4', 1, 'LAN', null), // وَلَن
      ('2:26:5', 0, 'AN', null), // أَن يَضْرِبَ
      ('2:26:8', 0, 'SUP', null), // مَثَلًا مَّا
      ('2:35:16', 0, 'CAUSL', null), // فَتَكُونَا
      ('2:38:6', 1, 'EMPHNH', null), // يَأْتِيَنَّكُم
      ('2:58:19', 1, 'FUT', null), // سَ
      ('2:76:18', 0, 'PRP', null), // لِيُحَآجُّوكُم
      ('2:143:39', 0, 'PRPJ', null), // لِيُضِيعَ after مَا كَانَ
      ('2:185:17', 1, 'IMPV', null), // فَلْيَصُمْهُ
      ('2:258:9', 0, 'ANN', null), // أَنْ ءَاتَىٰهُ
      ('4:65:2', 0, 'OATH', null), // وَرَبِّكَ
      ('4:176:45', 0, 'AN', null), // أَن تَضِلُّوا۟: "lest"
      ('9:48:9', 0, 'HATTAP', null), // حَتَّىٰ before a past verb
      ('12:32:17', 3, 'EMPHNL', null), // وَلَيَكُونًا: the light nūn
      ('12:35:10', 0, 'HATTA', null), // حَتَّىٰ حِينٍ
      ('34:24:11', 0, 'PIYYAJ', 'object'), // إِيَّاكُمْ
      ('51:45:3', 0, 'P', null), // the extra مِنْ of مِن قِيَامٍ
    ];

    test('forty places have the kind and the role they should', () {
      expect(chosen, hasLength(40));
      for (final (place, i, code, role) in chosen) {
        final w = word(place);
        expect(pieceKindCode(w, i), code, reason: '$place $i');
        expect(debugPieceRole(w, i), role, reason: '$place $i');
        expect(pieceNote(w, i), isNotNull);
      }
    });

    test('what the labels say of them', () {
      String label(String place, int i) => pieceNote(word(place), i)!.label;
      expect(label('1:1:1', 0), 'harf of jarr');
      expect(label('2:6:1', 0), 'harf of nasb');
      expect(label('2:6:8', 0), 'makes the verb lightest');
      expect(label('2:26:5', 0), 'makes the verb light');
      expect(label('2:24:4', 1), 'makes the verb light');
      expect(label('2:258:9', 0), isNot(label('2:26:5', 0))); // no light verb after it
      expect(label('12:32:17', 3), 'light nūn of emphasis');
      expect(label('2:38:6', 1), 'heavy nūn of emphasis');
      expect(label('1:7:3', 1), 'pronoun inside the verb');
      expect(label('2:4:11', 0), 'pronoun, standing alone');
      expect(label('2:2:5', 1), 'pronoun, attached');
    });

    test('a pronoun is worded by its role: "them" after a harf, and in Bangla "তাদের"', () {
      final fihi = pieceNote(word('2:2:5'), 1)!; // فِيهِ
      expect(fihi.meaning, isNot(contains('his'))); // "in it", not "in its"
      setAppLanguage(AppLanguage.bn);
      expect(pieceNote(word('1:7:4'), 1)!.meaning, 'তাদের'); // عَلَيْهِمْ
      expect(pieceNote(word('2:4:11'), 0)!.meaning, 'তারা'); // هُمْ
    });

    test('4:176:45 أَنْ is "lest"; an extra بِ is a remark; an extra مِنْ has its own wording', () {
      expect(pieceNote(word('4:176:45'), 0)!.meaning, contains('lest'));
      final ba = pieceNote(word('2:8:11'), 0)!;
      expect((ba.meaning, ba.remark.isNotEmpty), ('', true));
      final min = pieceNote(word('51:45:3'), 0)!;
      final plainMin = pieceNote(word('2:3:6'), 1)!; // وَمِمَّا
      expect(min.meaning, isNot(plainMin.meaning));
      expect(min.label, plainMin.label);
      final letters = pieceNote(word('2:1:1'), 0)!;
      expect((letters.meaning, letters.remark.isNotEmpty), ('', true));
    });

    test('a change of language changes the answers at once', () {
      final w = word('1:1:1');
      final en = pieceNote(w, 0)!;
      setAppLanguage(AppLanguage.bn);
      final bn = pieceNote(w, 0)!;
      expect(bn.label, isNot(en.label));
      expect(bn.meaning, isNot(en.meaning));
      expect(bn.term, en.term); // the Arabic term is the same
      setAppLanguage(AppLanguage.en);
      expect(pieceNote(w, 0), en);
    });

    test('the test hook wins over the table, and the table is there again after it', () {
      final w = word('1:1:1');
      final real = pieceNote(w, 0);
      addTearDown(() => debugPieceNotes = null);
      debugPieceNotes = (_, _) => null;
      expect(pieceNote(w, 0), isNull);
      debugPieceNotes = null;
      expect(pieceNote(w, 0), real);
    });

    test('a whole-word particle without a row of its own has that of its dictionary word', () {
      final la = repo.lemmaByKey('لا|')!;
      final note = dictionaryPieceNote(la)!;
      expect(note.meaning, isNotEmpty);
      expect(dictionaryPieceNote(repo.lemmaByKey(repo.lemmas.first.key)!), isNull);
      // A piece of لا that is not in the table: found by its dictionary word.
      final made = Word(
        loc: const WordLoc(1, 1, 1),
        text: 'لا',
        gloss: 'not',
        translit: 'lā',
        lemmaId: la.id,
        mainSegment: 0,
        segments: const [
          Segment('لا', TagSet(['P', 'NEG', 'X'])),
        ],
      );
      expect(pieceNote(made, 0), note);
      expect(pieceKindCode(made, 0), isNotNull);
    });
  });

  group('the asset', () {
    test('is what tool/build_pieces.py makes of the tables, byte for byte', () {
      final result = Process.runSync('python3', ['-B', 'tool/build_pieces.py', '--check']);
      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
    });

    test('is bundled, small, and quickly read', () async {
      final data = await rootBundle.load('assets/data/pieces.json');
      final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      expect(bytes, File('assets/data/pieces.json').readAsBytesSync());
      // 91 KB with the table of this round; about 115 KB once all single
      // places of the prepositions are in.
      expect(bytes.length, lessThan(200 * 1024));
      final clock = Stopwatch()..start();
      final table = PieceTable.fromJson(jsonDecode(utf8.decode(bytes)));
      installPieceTable(table, (key) => repo.lemmaByKey(key)?.id);
      clock.stop();
      printOnFailure('read and joined in ${clock.elapsedMilliseconds} ms: ${table.size}');
      // Some 10 to 20 ms on a laptop; much slower on a loaded machine.
      expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
      expect(table.size.rows + table.size.dictionary, rows.lines.length);
      expect(table.size.places, places.lines.length);
    });

    testWidgets('missing or broken: the app starts all the same, with no notes', (tester) async {
      addTearDown(() => installPieceTable(null, (_) => null));
      for (final broken in [false, true]) {
        late QuranRepo without;
        late UserStore store;
        await tester.runAsync(() async {
          without = await QuranRepo.load(
            bundle: _WithoutPieces(broken: broken),
            pieceNotes: true,
            firstSurah: 1,
          );
          store = await UserStore.open(repo: without, storage: MemoryStorage(), autosave: false);
        });
        expect(hasPieceNotes, isFalse);
        final w = without.surahIfLoaded(1)!.ayah(1).words.first;
        expect(pieceNote(w, 0), isNull);
        expect(pieceKindCode(w, 0), isNull);
        await tester.pumpWidget(MufradatApp(repo: without, store: store));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        store.dispose();
      }
      // And back: with the file there it is read when asked for.
      await tester.runAsync(() async => expect(await repo.loadPieceNotes(), isTrue));
      expect(pieceNote(words.first, 0), isNotNull);
    });

    test('is not read at the start unless it is asked for', () async {
      final bundle = _WithoutPieces(broken: false, missing: false);
      await QuranRepo.load(bundle: bundle);
      expect(bundle.read, isNot(contains('assets/data/pieces.json')));
      await QuranRepo.load(bundle: bundle, pieceNotes: true);
      expect(bundle.read, contains('assets/data/pieces.json'));
      expect(hasPieceNotes, isTrue);
    });
  });
}

/// "subject=they; after-harf=them" as a map.
Map<String, String> _byRole(String list) => {
  for (final part in list.split('; ')) part.split('=').first: part.substring(part.indexOf('=') + 1),
};

/// The label of [code] in [lang], from a row or a place line that has it.
String _kindLabel(_Tsv rows, String code, String lang) =>
    rows.lines.firstWhere((r) => r['kind_code'] == code)['label_$lang']!;

/// A table of tool/pieces.
class _Tsv {
  _Tsv(this.lines);

  factory _Tsv.read(String path) {
    final text = File(path).readAsLinesSync();
    final head = text.first.split('\t');
    return _Tsv([
      for (final line in text.skip(1))
        if (line.isNotEmpty) Map.fromIterables(head, line.split('\t')),
    ]);
  }

  final List<Map<String, String>> lines;
}

/// The bundle of the app, where pieces.json is missing or is no JSON.
class _WithoutPieces extends AssetBundle {
  _WithoutPieces({required this.broken, this.missing = true});

  final bool broken;
  final bool missing;
  final List<String> read = [];

  @override
  Future<ByteData> load(String key) async {
    read.add(key);
    if (key.endsWith('pieces.json') && missing) {
      if (broken) return ByteData.sublistView(utf8.encode('{"texts": [1, 2'));
      throw FlutterError('no $key');
    }
    return rootBundle.load(key);
  }

  @override
  Future<T> loadStructuredData<T>(String key, Future<T> Function(String value) parser) =>
      rootBundle.loadStructuredData(key, parser);
}
