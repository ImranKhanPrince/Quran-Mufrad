import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/settings/licences_page.dart';
import 'package:mufradat/features/settings/settings_screen.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import '../support/bangla.dart';
import '../support/shots.dart';

/// Settings and the shell in Bangla: the worked example for a screen in
/// Bangla (docs/design/l10n.md). Look at the pictures in `test/shots/out`.
void main() {
  for (final (name, size, theme) in [
    ('bn-settings-phone', ShotSize.phone, AppTheme.light),
    ('bn-settings-phone-dark', ShotSize.phone, AppTheme.dark),
    ('bn-settings-tablet', ShotSize.tablet, AppTheme.light),
    ('bn-settings-tablet-dark', ShotSize.tablet, AppTheme.dark),
  ]) {
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester);
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn, theme: theme));
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), size);
      await tester.tap(find.text('সেটিংস').last);
      await settle(tester);
      expectNothingCut(tester, within: find.byType(SettingsScreen));
      await snap(tester, name);
      if (size == ShotSize.phone) {
        await tester.drag(find.byType(SettingsScreen), const Offset(0, -700));
        await settle(tester);
        await snap(tester, '$name-end');
      }
    });
  }

  for (final (name, width, scale) in [
    ('bn-settings-narrow', 320.0, 1.0),
    ('bn-settings-large-narrow', 320.0, 1.3),
  ]) {
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester);
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
      tester.view.physicalSize = Size(width, 1500) * tester.view.devicePixelRatio;
      await settle(tester);
      await tester.tap(find.text('সেটিংস').last);
      await settle(tester);
      expectNothingCut(tester, within: find.byType(MufradatApp));
      await snap(tester, name);
    });
  }

  shotTest('bn-licences', (tester) async {
    final env = await ShotEnv.load(tester);
    rootBundle.clear();
    env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
    await pumpShot(
      tester,
      AppFrame(repo: env.repo, store: env.store, child: const LicencesPage()),
      ShotSize.phone,
    );
    expectNothingCut(tester, within: find.byType(LicencesPage));
    await snap(tester, 'bn-licences');
  });

  shotTest('every text style with the tallest and the lowest signs', (tester) async {
    const sample = 'চাঁদ ঐক্য র্কী দ্রুত ক্ষুদ্র স্ত্রী হৃদয় স্ফূর্তি';
    final styles = {
      'title': () => AppType.title,
      'headline': () => AppType.headline,
      'answer': () => AppType.answer,
      'meaning': () => AppType.meaning,
      'rootNoteCompact': () => AppType.rootNoteCompact,
      'rowTitle': () => AppType.rowTitle,
      'translation': () => AppType.translation,
      'note': () => AppType.note,
      'label': () => AppType.label,
      'bar': () => AppType.bar,
      'barAction': () => AppType.barAction,
      'button': () => AppType.button,
      'body': () => AppType.body,
      'action': () => AppType.action,
      'sys': () => AppType.sys,
      'meta': () => AppType.meta,
      'gloss': () => AppType.gloss,
      'nav': () => AppType.nav,
    };
    final env = await ShotEnv.load(tester);
    env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        child: Builder(
          builder: (context) => ListView(
            padding: const EdgeInsets.all(8),
            children: [
              for (final MapEntry(key: name, value: style) in styles.entries) ...[
                // Cut by an ellipsis, so that Flutter clips it to its box.
                Text(
                  '$name $sample $sample',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style(),
                ),
                const SizedBox(height: 6),
              ],
              // Height 1 in a control, as in Settings.
              SegmentedControl<int>(
                segments: const {0: 'ঐক্য র্কী', 1: 'ক্ষুদ্র স্ত্রী'},
                value: 0,
                onChanged: (_) {},
              ),
              const SizedBox(height: 6),
              const SearchField(hint: 'চাঁদ ঐক্য র্কী ক্ষুদ্র স্ফূর্তি'),
            ],
          ),
        ),
      ),
      ShotSize.phone,
    );
    await snap(tester, 'bn-styles');
    for (final MapEntry(key: name, value: style) in styles.entries) {
      expect(style().fontStyle, isNot(FontStyle.italic), reason: name);
      expect(style().letterSpacing, 0, reason: name);
      // A line with both scripts is exactly as high as the style says.
      final painter = TextPainter(
        text: TextSpan(text: 'Iqra $sample', style: style()),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(painter.height, closeTo(style().fontSize! * style().height!, 1), reason: name);
      painter.dispose();
    }
  });
}
