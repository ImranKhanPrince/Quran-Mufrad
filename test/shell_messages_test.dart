import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/settings/backup_section.dart' show recoveryText;
import 'package:mufradat/features/settings/licences_page.dart';
import 'package:mufradat/l10n/l10n.dart' show setAppLanguage;
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

const _restored = 'Your words were restored from a backup copy.';
const _notSaved = 'Your last changes could not be saved.';

class _Storage extends MemoryStorage {
  bool full = false;

  @override
  Future<void> write(String data) async =>
      full ? throw Exception('no space') : await super.write(data);
}

/// The messages of the shell about the user's words, in the real app.
void main() {
  late UserStore store;
  late _Storage storage;
  var saves = 0;

  /// Starts the app; with [damaged], from the copy before the last save.
  Future<void> start(
    WidgetTester tester, {
    bool damaged = false,
    ShotSize size = ShotSize.phone,
  }) async {
    final env = await ShotEnv.load(tester);
    final good = env.store.exportJson();
    storage = _Storage()
      ..data = damaged ? good.substring(0, 60) : good
      ..previous = good;
    await tester.runAsync(() async {
      store = await UserStore.open(
        repo: env.repo,
        storage: storage,
        clock: () => shotNow,
        autosave: false,
      );
    });
    await pumpShot(tester, MufradatApp(repo: env.repo, store: store), size);
  }

  Future<void> save(WidgetTester tester, {required bool full}) async {
    storage.full = full;
    store.collect(store.repo.lemmas[40 + saves++]);
    await tester.runAsync(store.flush);
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).hitTestable().last);
    await settle(tester);
  }

  /// The box of the bar with [text] in it.
  Rect bar(WidgetTester tester, String text) => tester.getRect(
    find.ancestor(of: find.text(text), matching: find.byType(Container)).first,
  );

  testWidgets('restored words are told until it is read in Settings', (tester) async {
    await start(tester, damaged: true);
    final text = tester.getRect(find.byType(ReaderScreen));
    expect(find.text(_restored), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text(_restored), findsOneWidget, reason: 'it does not run out');
    await tap(tester, 'Library');
    expect(find.text(_restored), findsOneWidget);

    await tap(tester, 'Details');
    expect(find.text('Your words were restored'), findsOneWidget);
    expect(find.text(_restored), findsNothing, reason: 'Settings says it itself');
    await tap(tester, 'Read');
    expect(find.text(_restored), findsOneWidget, reason: 'not read yet');
    await tap(tester, 'Details');
    await tap(tester, 'OK');
    await tap(tester, 'Read');
    expect(find.text(_restored), findsNothing);
    expect(tester.getRect(find.byType(ReaderScreen)), text);
  });

  testWidgets('a failed save is told until one succeeds', (tester) async {
    await start(tester);
    expect(find.text('Details'), findsNothing);
    final text = tester.getRect(find.byType(ReaderScreen));
    await save(tester, full: true);
    expect(find.text(_notSaved), findsOneWidget);
    expect(tester.getRect(find.byType(ReaderScreen)), text);
    await save(tester, full: false);
    expect(find.text(_notSaved), findsNothing);
    await save(tester, full: true);
    expect(find.text(_notSaved), findsOneWidget, reason: 'it failed again');
  });

  testWidgets('Details closes a page left open in Settings and goes to its top', (tester) async {
    await start(tester);
    await tap(tester, 'Settings');
    await tester.ensureVisible(find.text('Text, fonts and licences'));
    await settle(tester);
    await tap(tester, 'Text, fonts and licences');
    expect(find.byType(LicencesPage), findsOneWidget);
    await tap(tester, 'Read');
    await save(tester, full: true);
    await tap(tester, 'Details');
    expect(find.byType(LicencesPage), findsNothing);
    expect(find.text('Your last changes could not be saved').hitTestable(), findsOneWidget);
  });

  testWidgets('undo wins, and the message waits', (tester) async {
    await start(tester);
    var undone = 0;
    void undo() => UndoBar.show(
      tester.element(find.byType(ReaderScreen)),
      'Collected',
      onUndo: () => undone++,
    );
    undo();
    await settle(tester);
    await save(tester, full: true);
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text(_notSaved), findsNothing);
    await tap(tester, 'Undo');
    expect(undone, 1);
    expect(find.text(_notSaved), findsOneWidget);

    undo(); // over the message
    await settle(tester);
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text(_notSaved), findsNothing);
    await tester.pump(const Duration(seconds: 7));
    await settle(tester);
    expect(find.text(_notSaved), findsOneWidget);

    // What takes an undo bar away does not take the message.
    UndoBar.hide(tester.element(find.byType(ReaderScreen)));
    await settle(tester);
    expect(find.text(_notSaved), findsOneWidget);
  });

  testWidgets('it is announced once', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester, damaged: true);
    bool live() => find.text(_restored).evaluate().any((element) {
      final bar = find.ancestor(
        of: find.byWidget(element.widget),
        matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion != null),
      );
      return tester.getSemantics(bar.first).flagsCollection.isLiveRegion;
    });
    expect(find.text(_restored), findsOneWidget);
    expect(live(), isTrue);
    await tap(tester, 'Settings');
    await tap(tester, 'Read');
    expect(find.text(_restored), findsOneWidget);
    expect(live(), isFalse);
    UndoBar.show(tester.element(find.byType(ReaderScreen)), 'Collected', onUndo: () {});
    await tester.pump(const Duration(seconds: 7));
    await settle(tester);
    expect(find.text(_restored), findsOneWidget);
    expect(live(), isFalse);
    semantics.dispose();
  });

  testWidgets('it stands where the undo bar stands, whole, and is easy to touch', (tester) async {
    await start(tester, damaged: true);
    for (final (size, scale) in [
      (const Size(320, 640), 1.3),
      (const Size(360, 800), 1.0),
      (const Size(448, 998), 1.0),
      (const Size(834, 1194), 1.0),
      (const Size(1440, 900), 1.0),
    ]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = size * tester.view.devicePixelRatio;
      await settle(tester);
      expect(tester.takeException(), isNull, reason: '$size');
      final message = bar(tester, _restored);
      expect(message.height, greaterThanOrEqualTo(48));
      expect(message.right, lessThanOrEqualTo(size.width - 20));
      final details = tester.getRect(find.text('Details'));
      final target = Rect.fromCenter(center: details.center, width: 43, height: 43);
      expect(message.expandToInclude(target), message, reason: 'the target fits in the bar');

      UndoBar.show(tester.element(find.byType(ReaderScreen)), 'Collected', onUndo: () {});
      await settle(tester);
      final undo = bar(tester, 'Collected');
      expect(message.bottomLeft, undo.bottomLeft, reason: '$size');
      expect(message.width, undo.width);
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
    }
  });

  testWidgets('on a phone the end of a list and a button at the foot come clear', (tester) async {
    await start(tester, damaged: true);
    await tap(tester, 'Library');
    final list = tester.state<ScrollableState>(
      find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).hitTestable().first,
    );
    list.position.jumpTo(list.position.maxScrollExtent);
    await settle(tester);
    final last = store.entries.last.lemma.gloss.trim();
    expect(
      tester.getRect(find.text(last).hitTestable().last).bottom,
      lessThan(bar(tester, _restored).top),
    );
    await tap(tester, 'Revise');
    expect(
      tester.getRect(find.byType(AppButton).hitTestable()).bottom,
      lessThanOrEqualTo(bar(tester, _restored).top),
    );
  });

  testWidgets('it waits for a session and for the keyboard', (tester) async {
    await start(tester, damaged: true);
    await tap(tester, 'Dictionary');
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = FakeViewPadding(bottom: 300 * tester.view.devicePixelRatio);
    await settle(tester);
    expect(find.text(_restored), findsNothing);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.view.viewInsets = FakeViewPadding.zero;
    await settle(tester);
    expect(find.text(_restored), findsOneWidget);

    await tap(tester, 'Revise');
    await tap(tester, 'Start');
    expect(find.text(_restored), findsNothing);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text(_restored), findsOneWidget);
  });

  test('changes at risk come first, and a notice that was read stays away', () {
    final notice = ValueNotifier<RecoveryNotice?>(const RecoveryNotice(from: DataCopy.previous));
    final failed = ValueNotifier(false);
    final messages = ShellMessages(notice: notice, saveFailed: failed, onDetails: () {});
    final recovery = messages.current!;
    expect(recovery.text, _restored);
    failed.value = true;
    expect(messages.current!.text, _notSaved);
    failed.value = false;
    expect(messages.current, same(recovery), reason: 'the same message is announced once');
    notice.value = null;
    expect(messages.current, isNull);
    // Another window had not heard yet that it was read.
    notice.value = RecoveryNotice.fromJson({'from': 'previous'});
    expect(messages.current, isNull);

    // Where the backup went is no new message.
    notice.value = const RecoveryNotice(from: DataCopy.primary, records: 1);
    final damaged = messages.current!;
    notice.value = notice.value!.withBackupAt('kept.json');
    expect(messages.current, same(damaged));

    // That words are one now is news to someone who has read that the backup
    // has changes: the two differ in nothing else.
    notice.value = const RecoveryNotice(from: DataCopy.primary);
    notice.value = null;
    notice.value = const RecoveryNotice(from: DataCopy.primary, merged: 2);
    expect(messages.current!.text, 'Words listed more than once are now one.');
    final merged = messages.current!;
    notice.value = notice.value!.withBackupAt('kept.json');
    expect(messages.current, same(merged));

    // That the backup could not be read is news to someone who has read that
    // it has more.
    notice.value = const RecoveryNotice(from: DataCopy.primary);
    notice.value = null;
    notice.value = const RecoveryNotice(from: DataCopy.primary, backupUnread: true);
    expect(messages.current!.text, 'The backup could not be read.');
    messages.dispose();
  });

  test('it speaks of restored words only if there are any', () {
    String line(DataCopy? from, [int records = 0]) =>
        recoveryLine(RecoveryNotice(from: from, records: records));
    expect(line(DataCopy.previous), _restored);
    expect(line(DataCopy.backup), _restored);
    expect(line(DataCopy.primary, 1), 'Some of your words or notes are damaged.');
    expect(line(DataCopy.primary), 'The backup has changes that are not here.');
    expect(line(null), 'Your saved words could not be read.');
    expect(
      recoveryLine(const RecoveryNotice(from: DataCopy.primary, merged: 1)),
      'A word listed more than once is now one.',
    );
    expect(
      recoveryLine(const RecoveryNotice(from: DataCopy.primary, merged: 13)),
      'Words listed more than once are now one.',
    );
    for (final from in [DataCopy.primary, null]) {
      expect(
        recoveryLine(RecoveryNotice(from: from, backupUnread: true)),
        'The backup could not be read.',
      );
    }
  });

  test('in Bangla it says what the backup section says, as a sentence', () {
    setAppLanguage(AppLanguage.bn);
    addTearDown(() => setAppLanguage(AppLanguage.en));
    for (final notice in const [
      RecoveryNotice(from: DataCopy.backup),
      RecoveryNotice(from: DataCopy.primary, records: 3),
      RecoveryNotice(from: DataCopy.primary),
      RecoveryNotice(from: DataCopy.primary, backupUnread: true),
      RecoveryNotice(from: null, backupUnread: true),
      RecoveryNotice(from: DataCopy.primary, merged: 1),
      RecoveryNotice(from: DataCopy.primary, merged: 13),
      RecoveryNotice(from: null),
    ]) {
      final title = recoveryText(notice).title;
      expect(title, isNot(endsWith('।')));
      expect(recoveryLine(notice), '$title।');
    }
  });
}
