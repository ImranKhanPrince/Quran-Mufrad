import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

import '../app_driver.dart';
import '../support/shots.dart';

/// The screens on which the colours of the logo are judged, in both themes:
/// `test/shots/out/brand/`. The three marks have to stand apart from the green
/// of the buttons and from the gold of the lines on every one of them.
void main() {
  const amana = WordLoc(2, 3, 2); // يُؤْمِنُونَ: root and family known
  const yuqim = WordLoc(2, 3, 4); // وَيُقِيمُونَ: all three known

  for (final (suffix, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
    void prepare(ShotEnv env) => env.store.updateSettings((s) => s.copyWith(theme: theme));

    void shot(String name, ShotSize size, Future<void> Function(AppDriver app) act) {
      shotTest('$name $suffix', (tester) async {
        final app = await AppDriver.start(tester, size, prepare: prepare);
        await act(app);
        await snap(tester, 'brand/$name-$suffix');
        await app.finish();
      });
    }

    shot('reader-phone', ShotSize.phone, (_) async {});
    // All three marks, known.
    shot('panel-phone', ShotSize.phone, (app) async {
      await app.tapWord(yuqim);
      await app.tapText('Reveal all');
    });
    // Two known and one not yet, the toggle with its outline.
    shot('panel-mixed-phone', ShotSize.phone, (app) async {
      await app.tapWord(amana);
      await app.tapText('Reveal all');
    });
    // The primary button right under the meaning row.
    shot('panel-uncollected-phone', ShotSize.phone, (app) async {
      app.env.store.updateSettings((s) => s.copyWith(collectOnTap: false));
      await app.tapWord(const WordLoc(2, 2, 6));
      await app.tapText('Reveal all');
    });
    // The accent ("Next word") beside the meaning mark.
    shot('revise-phone', ShotSize.phone, (app) async {
      await app.tapText('Revise');
      await app.tapText('Start');
      await app.tapText('Reveal');
      for (final flag in ['Root', 'Family', 'Meaning']) {
        final toggle = find.bySemanticsLabel(RegExp('^$flag, '));
        if (toggle.evaluate().isNotEmpty) await app.tap(toggle.last);
      }
    });
    shot('revise-front-phone', ShotSize.phone, (app) async {
      await app.tapText('Revise');
      await app.tapText('Start');
    });
    shot('revise-start-phone', ShotSize.phone, (app) => app.tapText('Revise'));
    // Two cards in, so that the progress line has some length.
    shot('revise-progress-phone', ShotSize.phone, (app) async {
      await app.tapText('Revise');
      await app.tapText('Start');
      for (var i = 0; i < 2; i++) {
        await app.tapText('Reveal');
        await app.tapText('Next word');
      }
    });
    shot('library-phone', ShotSize.phone, (app) => app.tapText('Library'));
    shot('dictionary-phone', ShotSize.phone, (app) => app.tapText('Dictionary'));
    shot('settings-phone', ShotSize.phone, (app) => app.tapText('Settings'));
    shot('reader-tablet', ShotSize.tablet, (app) => app.tapWord(yuqim));
    shot('reader-desktop', ShotSize.desktop, (app) async {
      await app.tapWord(amana);
      await app.tapText('Reveal all');
    });
    // The focus ring, as a keyboard leaves it.
    shot('focus-desktop', ShotSize.desktop, (app) async {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic,
      );
      await app.tapText('Library');
      for (var i = 0; i < 7; i++) {
        FocusManager.instance.primaryFocus?.nextFocus();
        await settle(app.tester, frames: 2);
      }
    });
    // The undo bar is in the accent.
    shot('undo-phone', ShotSize.phone, (app) async {
      await app.tapWord(const WordLoc(2, 2, 6));
    });
  }
}
