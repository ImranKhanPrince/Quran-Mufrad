import 'dart:convert';
import 'dart:math';

// Comes with flutter_test, which itself is built on it.
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/core/storage.dart';

/// Random histories of a few starts each: words are collected, revised, noted,
/// removed and imported while saves fail, the shared folder is slow, silent or broken,
/// the clock is set back, and the app is killed at any moment. The seeds are
/// fixed, so a run always does the same. More of them:
///
///     flutter test --dart-define=HISTORIES=40000 test/store_histories_test.dart
///
/// About one history with imports in 60000 brings a removed word back, and
/// cannot do better: no save works in that run, he removes the word and then
/// replaces everything, and the app is killed before a backup of that is
/// written. All the words from before are back then. The histories with words
/// that were two come to that more often, about one in 6000, and one in 12000
/// of them with damaged saves ends with a note of before: no save worked while
/// the two notes of a word that had changed on both sides were joined, and the
/// backup with them was set aside for the next start. About one in 7000 of
/// those with imports ends in "told of changes, and none": he replaced
/// everything, and the old backup, whose joined notes no save ever had, is set
/// aside with the word that it has changes. Nothing is lost by that.
const _histories = int.fromEnvironment('HISTORIES', defaultValue: 700);
const _from = int.fromEnvironment('FROM');

/// Prints every step, to follow one history.
const _verbose = bool.fromEnvironment('VERBOSE');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  setUpAll(() async => repo = await QuranRepo.load());

  /// Runs [_histories] histories and says what went wrong in which.
  void check(_History Function(int seed) history) {
    final print = debugPrint;
    debugPrint = (_, {wrapWidth}) {};
    addTearDown(() => debugPrint = print);
    final wrong = <String, List<int>>{};
    for (var seed = _from; seed < _from + _histories; seed++) {
      final run = history(seed)..run();
      if (_verbose) run.log.forEach(print);
      for (final kind in run.wrong) {
        (wrong[kind] ??= []).add(seed);
      }
    }
    expect({for (final e in wrong.entries) e.key: '${e.value.length}: ${e.value.take(9)}'}, isEmpty);
  }

  for (final (what, imports, damage) in [
    ('and kills', false, false),
    ('and imports', true, false),
    ('and damaged saves', false, true),
  ]) {
    test('starts, failures $what: nothing is lost, comes back or is said wrongly', () {
      check((seed) => _History(repo, seed, imports: imports, damage: damage));
    }, timeout: Timeout.none);

    // The files he starts with are an older build's, which had some words
    // twice, and so were some of the files he imports.
    test('words that were two, $what: nothing is lost, comes back or is said wrongly', () {
      check((seed) => _History(repo, seed, imports: imports, damage: damage, twins: true));
    }, timeout: Timeout.none);
  }

  // A good folder and no failure: nothing but the copy of the save is kept, and
  // nothing is said of the backup.
  test('a start on the files of an older build that had words twice', () {
    check((seed) => _History(repo, seed, imports: false, damage: false, twins: true, quiet: true));
  }, timeout: Timeout.none);
}

/// One change by the user. The first ones are in the files he starts with.
class _Change {
  _Change(this.number, this.word, this.gone, {this.token});

  final int number;
  final int word;

  /// The token it has written into the note of [word]. Null for a removal.
  final String? token;

  /// The tokens that he saw there and that it took away.
  final Set<String> gone;

  /// Whether a document that has it has got as far as a file.
  bool reached = false;
}

/// One answer he gave.
typedef _Review = ({int word, DateTime at, int mask, bool later, bool known});

class _History {
  _History(
    this.repo,
    int seed, {
    required this.imports,
    required this.damage,
    this.twins = false,
    this.quiet = false,
  })  : random = Random(seed),
        _grades = Random(seed);

  final QuranRepo repo;
  final Random random;

  /// For the reviews alone.
  final Random _grades;
  final bool imports;
  final bool damage;

  /// Some of the words are ones that an older build had under two or three keys.
  final bool twins;

  /// One start only, with nothing done and nothing failing.
  final bool quiet;

  /// The words that are one now.
  late final List<int> several = [
    for (final key in repo.movedKeys.values.toSet()) repo.lemmaByKey(key)!.id,
  ];

  /// The words he works on: with [twins], six that were two, then six others.
  late final List<int> pool = twins
      ? [
          ...([...several]..shuffle(random)).take(6),
          ...[for (var i = 0; i < 12; i++) i].where((i) => !several.contains(i)).take(6),
        ]
      : [for (var i = 0; i < 12; i++) i];

  /// The keys a word was saved under, the one that stays first.
  List<String> keysOf(int word) {
    final stays = repo.lemmas[word].key;
    return [
      stays,
      for (final MapEntry(:key, :value) in repo.movedKeys.entries)
        if (value == stays) key,
    ];
  }

  /// The save he starts with, if it has two records of one word.
  String? twice;

  /// What he had removed before the update.
  final Set<String> before = {};

  /// Whether the backup he starts with has a word that the save has not, under
  /// any of its keys.
  bool removedWords = false;

  /// Whether none of what is in [before] may be there again: false where the
  /// backup has changes of its own to a word that the save has changed too,
  /// and their notes are joined.
  bool strict = false;

  /// He has tapped OK under what was said of the words that were two.
  bool read = false;

  /// Imports of files whose word was one that was two.
  int _old = 0;

  /// What survives the app.
  final MemoryStorage disk = MemoryStorage();
  final List<_Change> changes = [];
  int count = 0;

  /// The reviews of every run, and the row that each run was first seen to count in.
  final List<List<_Review>> reviews = [];
  final Map<String, int> runOf = {};

  /// The rows and answers that were in a save, and those in any file.
  Map<String, List<int>> mustRows = {};
  Map<String, Set<int>> mustAnswers = {};
  Map<String, List<int>> anyRows = {};

  /// Words that were away for a while: their answers may be gone.
  final Set<int> wereAway = {};

  /// How many changes had been made when a document was written.
  final Map<String, int> made = {};

  String _change(int word, Set<String> gone, {bool removal = false}) {
    final token = 't${count}t';
    if (removal) wereAway.add(word);
    changes.add(_Change(count++, word, gone, token: removal ? null : token));
    return token;
  }

  /// Every token that was in a save of the app's own.
  final Set<String> saved = {};

  /// The files he was told of.
  final Set<String> told = {};

  final Set<String> wrong = {};
  final List<String> log = [];

  static final _token = RegExp(r't\d+t');
  static Set<String> _tokens(String? text) =>
      {for (final match in _token.allMatches(text ?? '')) match[0]!};

  /// The tokens in the words of a document, not in what it says of the past.
  static Set<String> _tokensIn(String? document) => document == null
      ? {}
      : _tokens(jsonEncode((jsonDecode(document) as Map<String, dynamic>)['words']));

  void run() {
    final start = DateTime(2026, 1, 1, 9);
    FakeAsync(initialTime: start).run((async) {
      twins ? _beginTwins(start) : _begin(start);
      final starts = quiet ? 0 : 2 + random.nextInt(4);
      var behind = Duration.zero;
      for (var n = 0; n <= starts; n++) {
        if (random.nextInt(8) == 0) behind = Duration(minutes: random.nextInt(90));
        _start(async, () => async.getClock(start).now().subtract(behind), last: n == starts);
      }
    });
  }

  /// A first run, or the files of an earlier build.
  void _begin(DateTime at) {
    final kind = random.nextInt(6);
    if (kind > 2) return;
    String document(int savedAt, [String more = '']) => jsonEncode({
          'app': 'mufradat', 'schema': 1, 'savedAt': savedAt,
          'words': {
            for (final change in changes)
              repo.lemmas[change.word].key: {
                's': 'l', 'n': change.token, 'src': <int>[], 'a': 1, 'u': 1,
              },
          },
        }).replaceFirst(',"words"', '$more,"words"');
    for (var word = 0; word < 4; word++) {
      _change(word, {});
    }
    final time = at.millisecondsSinceEpoch - 60000;
    // Build 2 dated the backup a little later; build 4 left an old `unseen`.
    disk
      ..data = document(time, kind == 2 ? ',"unseen":${time - 60000}' : '')
      ..backup = document(kind == 0 ? time + 3 : time);
    saved.addAll(_tokensIn(disk.data));
    for (final change in changes) {
      change.reached = true;
    }
    log.add('from build ${kind + 2}');
  }

  /// What an older build left: words under keys that went too, in a save and a
  /// backup that agrees with it, is behind it or ahead of it.
  void _beginTwins(DateTime at) {
    final time = at.millisecondsSinceEpoch - 600000;
    final words = <String, int>{};
    Map<String, Object?> record(String token) =>
        {'s': 'l', 'n': token, 'src': <int>[], 'a': count, 'u': count};
    void add(Map<String, Object?> to, int word, String key) {
      words[key] = word;
      to[key] = record(_change(word, {}));
    }

    /// Removes, changes or adds a few records.
    void study(Map<String, Object?> document) {
      for (var n = 1 + random.nextInt(3); n > 0; n--) {
        final there = document.keys.toList();
        final kind = random.nextInt(3);
        if (kind == 0 || there.isEmpty) {
          final word = pool[random.nextInt(12)];
          final keys = keysOf(word);
          final key = keys[random.nextInt(keys.length)];
          if (!document.containsKey(key)) add(document, word, key);
          continue;
        }
        final key = there[random.nextInt(there.length)];
        final old = _tokens((document[key] as Map)['n'] as String);
        if (kind == 1) {
          document.remove(key);
          _change(words[key]!, old, removal: true);
          before.addAll(old);
        } else {
          final token = _change(words[key]!, old);
          before.addAll(old);
          document[key] = {...record(token), 'u': 1000 + count};
        }
      }
    }

    String write(int savedAt, Map<String, Object?> records, [Map<String, Object?>? more]) =>
        jsonEncode({
          'app': 'mufradat', 'schema': 1, 'savedAt': savedAt, ...?more, 'words': records,
        });

    final records = <String, Object?>{};
    for (final word in pool.take(6)) {
      final keys = keysOf(word)..shuffle(random);
      for (final key in keys.take(random.nextInt(keys.length + 1))) {
        add(records, word, key);
      }
    }
    for (final word in pool.skip(6)) {
      if (random.nextInt(3) == 0) add(records, word, repo.lemmas[word].key);
    }

    var save = records;
    // How many changes had been made when the backup was written: all of
    // them, but where a case says less.
    int? backupMade;
    final kind = random.nextInt(5);
    switch (kind) {
      // The backup is one save behind.
      case 1:
        save = {...records};
        backupMade = count;
        study(save);
        disk
          ..data = write(time, save)
          ..backup = write(time - 1000, records);
      // The last changes reached the backup only.
      case 2:
        final ahead = {...records};
        study(ahead);
        disk
          ..data = write(time, records)
          ..backup = write(time + 1000, ahead, {'after': time});
      // Saved at a start that had not seen the backup, which has the words as
      // they were then, or more.
      case 3 || 4:
        final backup = {...records};
        if (kind == 4) study(backup);
        backupMade = count;
        save = {...records};
        study(save);
        disk
          ..data = write(time, save, {
            'unseen': [
              {
                'savedAt': time - 2000,
                'missed': true,
                'words': {
                  for (final key in {...records.keys, ...save.keys})
                    if (jsonEncode(records[key]) != jsonEncode(save[key])) key: records[key],
                },
                'rootNotes': <String, Object?>{},
                'familyNotes': <String, Object?>{},
              },
            ],
          })
          ..backup = write(kind == 4 ? time - 1000 : time - 2000, backup);
      default:
        disk
          ..data = write(time, save)
          ..backup = write(time, records);
    }
    strict = kind != 4 && (quiet || kind != 2);
    Set<String> wordsOf(String document) => {
          for (final key in (jsonDecode(document)['words'] as Map).keys)
            repo.currentKey(key as String),
        };
    removedWords = wordsOf(disk.backup!).difference(wordsOf(disk.data!)).isNotEmpty;
    made[disk.data!] = count;
    made[disk.backup!] = backupMade ?? count;
    saved.addAll(_tokensIn(disk.data));
    // Words he has taken away are no news, wherever they still are.
    saved.addAll(before);
    for (final change in changes) {
      change.reached = true;
    }
    final found = [
      for (final key in (jsonDecode(disk.data!)['words'] as Map).keys) repo.currentKey(key as String),
    ];
    if (found.length != found.toSet().length) twice = disk.data;
    log.add('from an older build, kind $kind${twice == null ? '' : ', words twice'}');
    _show(null);
  }

  void _start(FakeAsync async, DateTime Function() clock, {required bool last}) {
    final app = _Process(this,
        folder: last ? _Folder.fine : _Folder.values[random.nextInt(_Folder.values.length)],
        failing: last ? 0 : const [0.0, 0.0, 0.5, 1.0][random.nextInt(4)]);
    reviews.add([]);
    log.add('START folder ${app.folder.name}, saves fail ${app.failing}');
    UserStore? opened;
    UserStore.open(repo: repo, storage: app, clock: clock).then((store) => opened = store);
    async.elapse(const Duration(seconds: 26));
    if (opened == null) {
      wrong.add('the start waits for ever');
      return;
    }
    final store = opened!;
    void listen() => _onNotice(store.notice.value);
    store.notice.addListener(listen);
    listen();
    if (last) {
      // On disk already, before this run reads it.
      final wasRead = _readOnDisk;
      async.elapse(const Duration(minutes: 3));
      store.flush();
      async.elapse(const Duration(seconds: 20));
      _check(store);
      _checkReviews(store, clock());
      if (twins) _checkTwins(store, wasRead: wasRead);
    } else {
      for (var n = random.nextInt(7); n > 0; n--) {
        _act(async, store, clock);
        async.elapse(Duration(milliseconds: random.nextInt(random.nextBool() ? 3000 : 45000)));
        _show(store.notice.value);
      }
      if (random.nextBool()) {
        store.flush();
        async.elapse(Duration(milliseconds: random.nextInt(8000)));
      }
    }
    app.killed = true;
    store.dispose();
    async.elapse(const Duration(seconds: 90));
    if (app.most > 1) wrong.add('two writes at once');
    log.add('KILLED');
    _show(null);
    if (damage && random.nextInt(4) == 0) _damage();
  }

  bool get _readOnDisk => switch (disk.settings) {
        final text? => (jsonDecode(text) as Map)['merged']?['read'] == true,
        null => false,
      };

  void _checkTwins(UserStore store, {required bool wasRead}) {
    final notes = {for (final e in store.entries) ..._tokens(e.note)};
    if (!damage && strict && notes.intersection(before).isNotEmpty) {
      wrong.add('removed before the update, and back');
      log.add('BACK ${notes.intersection(before)}');
    }
    if (quiet) {
      // A backup with words that he has removed since may be kept, as it is by
      // every build. One that only names words differently may not.
      if (!removedWords &&
          disk.kept.keys.any((name) => !name.startsWith('mufradat-before-merging'))) {
        wrong.add('a file set aside for nothing');
      }
      if (store.notice.value case final notice? when notice.merged == 0) {
        wrong.add('something said of the backup');
      }
    }
    if (twice == null || damage) return;
    if (!disk.kept.values.contains(twice)) wrong.add('no copy of the save as it was');
    // What was wrong at a start is shown first.
    if (store.notice.value?.merged == 0) store.dismissNotice();
    final told = store.notice.value?.merged ?? 0;
    if (!read && told == 0) wrong.add('the telling is gone unread');
    if (wasRead && told > 0) wrong.add('told again after OK');
  }

  void _act(FakeAsync async, UserStore store, DateTime Function() clock) {
    final word = pool[random.nextInt(12)];
    final lemma = repo.lemmas[word];
    final seen = _tokens(store.entryOf(lemma)?.note);
    if (twins && random.nextInt(8) == 0) {
      read = read || (store.notice.value?.merged ?? 0) > 0;
      store.dismissNotice();
      log.add('  taps OK');
      return;
    }
    switch (random.nextInt(imports ? 8 : 6)) {
      case 0 when store.entryOf(lemma) != null:
        _change(word, seen, removal: true);
        store.remove(lemma);
        log.add('  removes $word $seen');
      case 1:
        var done = false;
        store.flush().then((_) => done = true);
        final wait = random.nextInt(9000);
        async.elapse(Duration(milliseconds: wait));
        if (wait > 7000 && !done) wrong.add('a flush waits for ever');
        log.add('  leaves the app');
      case 6 || 7:
        final merge = random.nextInt(3) > 0;
        if (!merge) {
          for (final e in store.entries) {
            _change(e.lemma.id, _tokens(e.note), removal: true);
          }
        }
        // A word of its own each time: a file has no say in what is here. With
        // [twins] it may be one that was two, saved under either or both.
        final others = [for (final id in several) if (!pool.contains(id)) id];
        final old = twins && _old < others.length && random.nextBool();
        final word = old ? others[_old++] : 100 + count;
        final keys = old ? (keysOf(word)..shuffle(random)) : [repo.lemmas[word].key];
        final tokens = {
          for (final key in keys.take(old ? 1 + random.nextInt(2) : 1)) key: _change(word, {}),
        };
        final file = jsonEncode({
          'app': 'mufradat', 'schema': 1, 'savedAt': clock().millisecondsSinceEpoch - 5000,
          'words': {
            for (final MapEntry(:key, :value) in tokens.entries)
              key: {'s': 'l', 'n': value, 'src': <int>[], 'a': 1, 'u': 1},
          },
        });
        var done = false;
        applyBackup(store, PickedBackup(file, 1), merge: merge).then((_) => done = true);
        log.add('  ${merge ? 'imports' : 'replaces everything with'} $word $tokens');
        async.elapse(const Duration(seconds: 9));
        if (!done) wrong.add('an import waits for ever');
      default:
        final token = _change(word, seen);
        // Revised as well, now and then, with another random source: the rest
        // of the history is as it would be without.
        if (_grades.nextBool()) _grade(store, lemma, clock());
        store.setNote(lemma, token);
        log.add('  writes $word $token over $seen');
    }
  }

  void _grade(UserStore store, Lemma lemma, DateTime at) {
    final mask = _grades.nextInt(8);
    final last = store.entryOf(lemma)?.sched.last ?? 0;
    store.grade(lemma, root: mask % 2 >= 1, family: mask % 4 >= 2, meaning: mask >= 4);
    final mark = store.markOf(lemma);
    reviews.last.add((
      word: lemma.id,
      at: at,
      mask: (mark.root ? 1 : 0) + (mark.family ? 2 : 0) + (mark.meaning ? 4 : 0),
      later: last > 0 &&
          studyDayOf(DateTime.fromMillisecondsSinceEpoch(last)).isBefore(studyDayOf(at)),
      known: mark.allKnown,
    ));
    log.add('  revises ${lemma.id}, $mask');
  }

  static Map<String, List<int>> _rows(Map<String, dynamic> document) => {
        for (final MapEntry(key: day, value: rows)
            in ((document['reviewLog']?['days'] ?? const {}) as Map).entries)
          for (final row in (rows as Map).entries) '$day ${row.key}': (row.value as List).cast<int>(),
      };

  static Map<String, Set<int>> _answers(Map<String, dynamic> document) => {
        for (final MapEntry(:key, :value)
            in ((document['reviewLog']?['answers'] ?? const {}) as Map).entries)
          key as String: {...(value as List).cast<int>()},
      };

  /// Every review that was in a file once is counted, and none twice: each run
  /// has one row a day at most, which says what it did up to some moment.
  void _checkReviews(UserStore store, DateTime now) {
    final document = jsonDecode(store.exportJson()) as Map<String, dynamic>;
    final rows = _rows(document);
    void missing(Map<String, List<int>> must, String what) {
      for (final MapEntry(key: name, value: row) in must.entries) {
        bool has(Map<String, List<int>> rows) {
          final here = rows[name] ?? const [0, 0, 0];
          return [for (var i = 0; i < 3; i++) here[i] >= row[i]].every((there) => there);
        }

        // A file that is set aside keeps its reviews like its words.
        if (!has(rows) &&
            !disk.kept.values.any((text) =>
                text.endsWith('}') && has(_rows(jsonDecode(text) as Map<String, dynamic>)))) {
          wrong.add(what);
          log.add('MISSING $name $row');
        }
      }
    }

    missing(mustRows, 'reviews lost');
    missing(anyRows, 'reviews lost that were in the backup');
    final seen = <String>{};
    for (final MapEntry(key: name, value: row) in rows.entries) {
      final [day, run] = name.split(' ');
      final own = [
        for (final r in reviews[runOf[run]!])
          if (dayStamp(studyDayOf(r.at)) == day) r,
      ];
      var (all, later, known) = (0, 0, 0);
      final states = {'[0, 0, 0]'};
      for (final r in own) {
        all++;
        if (r.later) later++;
        if (r.later && r.known) known++;
        states.add('${[all, later, known]}');
      }
      if (!states.contains('$row')) wrong.add('a count that never was');
      if (!seen.add('$day ${runOf[run]}')) wrong.add('a run with two rows');
    }
    final sum = rows.values.fold(0, (sum, row) => sum + row[0]);
    final shown = store.reviewDays(last: 400).fold(0, (sum, day) => sum + day.reviews);
    if (sum != shown) wrong.add('the page says $shown, the file $sum');

    for (final e in store.entries) {
      final here = [
        for (final a in store.lastAnswers(e.lemma))
          a.at.millisecondsSinceEpoch ~/ 1000 * 8 +
              (a.root ? 1 : 0) + (a.family ? 2 : 0) + (a.meaning ? 4 : 0),
      ];
      final given = {
        for (final run in reviews)
          for (final r in run)
            if (r.word == e.lemma.id) r.at.millisecondsSinceEpoch ~/ 1000 * 8 + r.mask,
      };
      if (!given.containsAll(here)) wrong.add('an answer he never gave');
      if (here.toSet().length != here.length) wrong.add('an answer twice');
      if (wereAway.contains(e.lemma.id)) continue;
      // Nor those to a word that was left with a file set aside, and collected anew.
      bool aside(int answer) => disk.kept.values.any((text) =>
          text.endsWith('}') &&
          (_answers(jsonDecode(text) as Map<String, dynamic>)[e.lemma.key]?.contains(answer) ??
              false));
      final all = {
        ...here,
        ...?mustAnswers[e.lemma.key]?.where((answer) => !aside(answer)),
      }.toList()
        ..sort();
      if ('${all.sublist(max(0, all.length - 5))}' != '$here') {
        wrong.add('an answer lost');
        log.add('ANSWER ${e.lemma.id} $here of $all');
      }
    }
  }

  /// [document], which a run that began after [first] changes made after
  /// [count], is in a file now.
  void onFile(String document, int first, int count, {required bool save}) {
    final written = jsonDecode(document) as Map<String, dynamic>;
    final keys = [
      for (final part in [written, ...?written['unseen'] as List?])
        ...((part as Map)['words'] as Map).keys,
    ];
    if (keys.any(repo.movedKeys.containsKey)) wrong.add('a key that went is written');
    made[document] = count;
    final rows = _rows(written);
    for (final MapEntry(key: name, value: row) in rows.entries) {
      runOf.putIfAbsent(name.split(' ').last, () => reviews.length - 1);
      void raise(Map<String, List<int>> to) =>
          to[name] = [for (var i = 0; i < 3; i++) max(row[i], to[name]?[i] ?? 0)];
      raise(anyRows);
      if (save) raise(mustRows);
    }
    if (save) {
      _answers(written).forEach((key, value) => (mustAnswers[key] ??= {}).addAll(value));
    }
    for (final change in changes) {
      if (change.number >= first && change.number < count) change.reached = true;
    }
    if (save) saved.addAll(_tokensIn(document));
  }

  void _onNotice(RecoveryNotice? notice) {
    if (notice?.backupAt case final path?) {
      told.add(path);
      if (notice!.from == DataCopy.primary && !notice.backupUnread && notice.records == 0) {
        // What was in a save once is here, or he took it away himself.
        if (saved.containsAll(_tokens(disk.kept[path]))) wrong.add('told of changes, and none');
        log.add('  TOLD of $path');
      }
    }
  }

  /// The save is cut short. The app goes on from the newer of the other two
  /// copies: what only the save had is lost.
  void _damage() {
    final text = disk.data;
    if (text == null) return;
    disk.data = text.substring(0, 20);
    log.add('DAMAGED');
    final (previous, backup) = (disk.previous, disk.backup);
    final (newer, older) =
        previous != null && (backup == null || savedAtOf(previous)! >= savedAtOf(backup)!)
            ? (previous, backup)
            : (backup, previous);
    final left = newer == null ? <String, dynamic>{} : jsonDecode(newer) as Map<String, dynamic>;
    mustRows = _rows(left);
    mustAnswers = _answers(left);
    anyRows = {...mustRows};
    changes
      ..retainWhere((change) => _tokensIn(newer).contains(change.token))
      // The older one was written later, by another run, and he had taken it away.
      ..removeWhere((change) =>
          change.number < (made[older] ?? 0) && !_tokensIn(older).contains(change.token));
    for (final change in changes) {
      change.gone.clear();
    }
    saved
      ..clear()
      ..addAll(_tokensIn(previous));
  }

  void _check(UserStore store) {
    Set<String> now(int word) => _tokens(store.entryOf(repo.lemmas[word])?.note);

    /// Whether he was told of a file that was set aside and [has] it.
    bool kept(bool Function(String text) has) =>
        disk.kept.entries.any((e) => told.contains(e.key) && has(e.value));
    final reached = changes.where((change) => change.reached);
    final gone = {for (final change in reached) ...change.gone};
    for (final change in reached) {
      if (change.token case final token? when !gone.contains(token)) {
        if (!now(change.word).contains(token) && !kept((text) => text.contains(token))) {
          wrong.add('lost, or kept without a word');
          log.add('LOST ${change.word} $token');
        }
      }
      // Notes changed on two sides are joined, and may bring an old text along.
      final notes = now(change.word);
      final back = notes.intersection(change.gone);
      if (back.isNotEmpty &&
          notes.length == 1 &&
          !kept((text) =>
              change.number < (made[text] ?? 0) && _tokens(text).intersection(back).isEmpty)) {
        wrong.add('back again');
        log.add('BACK ${change.word} $back');
      }
    }
  }

  void _show(RecoveryNotice? notice) {
    if (!_verbose) return;
    String short(String? text) {
      if (text == null) return '-';
      if (!text.endsWith('}')) return 'damaged';
      final document = jsonDecode(text) as Map<String, dynamic>;
      final words = [
        for (final e in (document['words'] as Map).entries)
          '${repo.lemmaByKey(repo.currentKey(e.key as String))!.id}:${(e.value as Map)['n']}'
              .replaceAll('\n', '+'),
      ];
      return '${document['savedAt'] % 100000000}'
          '${document['after'] == null ? '' : ' after ${document['after'] % 100000000}'}'
          '${document['unseen'] == null ? '' : ' unseen ${jsonEncode(document['unseen'])}'} $words';
    }

    log
      ..add('    save   ${short(disk.data)}')
      ..add('    backup ${short(disk.backup)}')
      ..add('    kept   ${disk.kept.map((name, text) => MapEntry(name, short(text)))} '
          'notice ${notice?.toJson()} settings ${disk.settings}');
  }
}

/// What is wrong with the shared folder. In [lies] a call may have done its
/// work and fail all the same.
enum _Folder { fine, slow, silent, broken, all, lies }

/// The storage as one run of the app has it.
class _Process extends MemoryStorage {
  _Process(this.history, {required this.folder, required this.failing})
      : first = history.count;

  final _History history;
  final _Folder folder;

  /// How often a save fails.
  final double failing;

  /// The changes before this run.
  final int first;
  bool killed = false;

  int _own = 0;
  int _shared = 0;

  /// The most writes that were under way at once in one place.
  int most = 0;

  MemoryStorage get _disk => history.disk;
  Random get _random => history.random;

  static Future<T> _never<T>() => Future.delayed(const Duration(days: 9999), () => throw 'never');

  Future<T> _private<T>(Future<T> Function() call, {bool write = false}) async {
    if (write) most = max(most, ++_own);
    await Future<void>.delayed(Duration(milliseconds: _random.nextInt(60)));
    if (write) _own--;
    return killed ? _never() : call();
  }

  Future<T> _folder<T>(Future<T> Function() call, {bool write = false}) async {
    if (write) most = max(most, ++_shared);
    final chance = _random.nextDouble();
    final all = folder == _Folder.all;
    final slow = (all || folder == _Folder.slow) && chance < 0.5;
    if ((all || folder == _Folder.silent) && chance > 0.8) return _never();
    final fails = (all || folder == _Folder.broken) && chance > 0.5 && chance < 0.8;
    final lies = folder == _Folder.lies && chance < 0.3;
    // The work is done at once, or only when the call returns.
    final early = _random.nextBool();
    final T? result = early && !fails && !killed ? await call() : null;
    await Future<void>.delayed(Duration(milliseconds: _random.nextInt(slow ? 25000 : 50)));
    if (write) _shared--;
    if (killed) return _never();
    if (fails) throw Exception('no answer');
    final value = early ? result as T : await call();
    return lies ? throw Exception('done, but') : value;
  }

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) => copy == DataCopy.backup
      ? _folder(() => _disk.read(copy))
      : _private(() => _disk.read(copy));

  /// The copy of the save comes before anything is written.
  void _writes() {
    final twice = history.twice;
    if (twice != null && !history.damage && !_disk.kept.values.contains(twice)) {
      history.wrong.add('written before the copy');
    }
  }

  @override
  Future<String?> keepCopy(DataCopy copy, String name) =>
      _private(() => _disk.keepCopy(copy, name));

  @override
  Future<String> copyReachable(String path) => _folder(() => _disk.copyReachable(path));

  @override
  Future<void> write(String data) {
    final count = history.count;
    final fails = _random.nextDouble() < failing;
    _writes();
    return _private(() async {
      if (fails) throw Exception('no space');
      await _disk.write(data);
      history.onFile(data, first, count, save: true);
    }, write: true);
  }

  @override
  Future<String?> readSettings() => _private(_disk.readSettings);

  @override
  Future<void> writeSettings(String data) {
    _writes();
    return _private(() => _disk.writeSettings(data));
  }

  @override
  Future<String?> setAside(DataCopy copy, String name) => copy == DataCopy.backup
      ? _folder(() => _disk.setAside(copy, name), write: true)
      : _private(() => _disk.setAside(copy, name));

  @override
  Future<String?> placeAside(DataCopy copy, String name) =>
      _folder(() => _disk.placeAside(copy, name));

  @override
  Future<bool> isThere(String path) => _folder(() => _disk.isThere(path));

  @override
  Future<BackupResult?> writeBackup(String data) {
    final count = history.count;
    _writes();
    return _folder(() async {
      history.onFile(data, first, count, save: false);
      return _disk.writeBackup(data);
    }, write: true);
  }

  @override
  Future<String?> backupLocation() => _folder(_disk.backupLocation);

  @override
  Future<String?> earlierBackup() => _folder(_disk.earlierBackup);
}
