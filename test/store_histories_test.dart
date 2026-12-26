import 'dart:convert';
import 'dart:math';

// Comes with flutter_test, which itself is built on it.
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/core/storage.dart';

/// Random histories of a few starts each: words are collected, noted, removed
/// and imported while saves fail, the shared folder is slow, silent or broken,
/// the clock is set back, and the app is killed at any moment. The seeds are
/// fixed, so a run always does the same. More of them:
///
///     flutter test --dart-define=HISTORIES=40000 test/store_histories_test.dart
///
/// About one history with imports in 60000 brings a removed word back, and
/// cannot do better: no save works in that run, he removes the word and then
/// replaces everything, and the app is killed before a backup of that is
/// written. All the words from before are back then.
const _histories = int.fromEnvironment('HISTORIES', defaultValue: 700);
const _from = int.fromEnvironment('FROM');

/// Prints every step, to follow one history.
const _verbose = bool.fromEnvironment('VERBOSE');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  setUpAll(() async => repo = await QuranRepo.load());

  for (final (what, imports, damage) in [
    ('and kills', false, false),
    ('and imports', true, false),
    ('and damaged saves', false, true),
  ]) {
    test('starts, failures $what: nothing is lost, comes back or is said wrongly', () {
      final print = debugPrint;
      debugPrint = (_, {wrapWidth}) {};
      addTearDown(() => debugPrint = print);
      final wrong = <String, List<int>>{};
      for (var seed = _from; seed < _from + _histories; seed++) {
        final history = _History(repo, seed, imports: imports, damage: damage)..run();
        if (_verbose) history.log.forEach(print);
        for (final kind in history.wrong) {
          (wrong[kind] ??= []).add(seed);
        }
      }
      expect({for (final e in wrong.entries) e.key: '${e.value.length}: ${e.value.take(9)}'}, isEmpty);
    }, timeout: Timeout.none);
  }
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

class _History {
  _History(this.repo, int seed, {required this.imports, required this.damage})
      : random = Random(seed);

  final QuranRepo repo;
  final Random random;
  final bool imports;
  final bool damage;

  /// What survives the app.
  final MemoryStorage disk = MemoryStorage();
  final List<_Change> changes = [];
  int count = 0;

  /// How many changes had been made when a document was written.
  final Map<String, int> made = {};

  String _change(int word, Set<String> gone, {bool removal = false}) {
    final token = 't${count}t';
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
      _begin(start);
      final starts = 2 + random.nextInt(4);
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

  void _start(FakeAsync async, DateTime Function() clock, {required bool last}) {
    final app = _Process(this,
        folder: last ? _Folder.fine : _Folder.values[random.nextInt(_Folder.values.length)],
        failing: last ? 0 : const [0.0, 0.0, 0.5, 1.0][random.nextInt(4)]);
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
      async.elapse(const Duration(minutes: 3));
      store.flush();
      async.elapse(const Duration(seconds: 20));
      _check(store);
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

  void _act(FakeAsync async, UserStore store, DateTime Function() clock) {
    final word = random.nextInt(12);
    final lemma = repo.lemmas[word];
    final seen = _tokens(store.entryOf(lemma)?.note);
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
        // A word of its own each time: a file has no say in what is here.
        final word = 100 + count;
        final token = _change(word, {});
        final file = jsonEncode({
          'app': 'mufradat', 'schema': 1, 'savedAt': clock().millisecondsSinceEpoch - 5000,
          'words': {
            repo.lemmas[word].key: {'s': 'l', 'n': token, 'src': <int>[], 'a': 1, 'u': 1},
          },
        });
        var done = false;
        applyBackup(store, PickedBackup(file, 1), merge: merge).then((_) => done = true);
        log.add('  ${merge ? 'imports' : 'replaces everything with'} $word $token');
        async.elapse(const Duration(seconds: 9));
        if (!done) wrong.add('an import waits for ever');
      default:
        final token = _change(word, seen);
        store.setNote(lemma, token);
        log.add('  writes $word $token over $seen');
    }
  }

  /// [document], which a run that began after [first] changes made after
  /// [count], is in a file now.
  void onFile(String document, int first, int count, {required bool save}) {
    made[document] = count;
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
          '${repo.lemmaByKey(e.key as String)!.id}:${(e.value as Map)['n']}'.replaceAll('\n', '+'),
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

  @override
  Future<void> write(String data) {
    final count = history.count;
    final fails = _random.nextDouble() < failing;
    return _private(() async {
      if (fails) throw Exception('no space');
      await _disk.write(data);
      history.onFile(data, first, count, save: true);
    }, write: true);
  }

  @override
  Future<String?> readSettings() => _private(_disk.readSettings);

  @override
  Future<void> writeSettings(String data) => _private(() => _disk.writeSettings(data));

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
