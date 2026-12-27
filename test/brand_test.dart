import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/core/saved_data.dart';
import 'package:mufradat/ui/theme/theme.dart';

import 'app_driver.dart';
import 'support/shots.dart';

/// The app has the name and the colours of its logo (design spec, sections 2
/// and 10). The names under which the words are saved are as they were.
void main() {
  group('the name', () {
    test('on the phone and on the web', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:label="اقرأ"'));

      final page = File('web/index.html').readAsStringSync();
      expect(page, contains('<title>اقرأ · Iqra</title>'));
      expect(page, contains('name="apple-mobile-web-app-title" content="Iqra"'));
      expect(page, isNot(contains('Mufradat')));

      final web = jsonDecode(File('web/manifest.json').readAsStringSync()) as Map<String, dynamic>;
      expect((web['name'], web['short_name']), ('Iqra', 'Iqra'));
    });

    test('a file that is not ours is turned down under the new name', () {
      for (final text in ['nonsense', '{"app":"iqra","words":{}}']) {
        expect(
          () => decodeDocument(text),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'This file is not an Iqra backup.',
            ),
          ),
        );
      }
    });

    testWidgets('of the running app', (tester) async {
      await AppDriver.start(tester, ShotSize.phone);
      expect(tester.widget<Title>(find.byType(Title)).title, 'Iqra');
    });

    test('an installed copy is still updated in place', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('applicationId = "app.mufradat.mufradat"'));
    });
  });

  testWidgets('a file that an older build exported is still imported, complete', (tester) async {
    await tester.runAsync(() async {
      final repo = await QuranRepo.load();
      final saves = Directory('test/support/saves')
          .listSync()
          .whereType<File>()
          .where((f) => RegExp(r'build-\d+\.json$').hasMatch(f.path))
          .toList();
      expect(saves, isNotEmpty);
      for (final save in saves) {
        final document = jsonDecode(save.readAsStringSync()) as Map<String, dynamic>;
        // As Export wrote it: the whole document, indented.
        final exported = const JsonEncoder.withIndent(' ').convert(document);
        // Two records of a word that the dictionary had twice are one word.
        final words = {
          for (final key in (document['words'] as Map<String, dynamic>).keys) repo.currentKey(key),
        };
        expect(words, isNotEmpty, reason: save.path);

        // Import is offered by a running app, so the store is open first.
        final store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
        expect(UserStore.inspectBackup(exported), words.length, reason: save.path);
        expect(store.importJson(exported), words.length, reason: save.path);
        final again = jsonDecode(store.exportJson()) as Map<String, dynamic>;
        expect(again['app'], 'mufradat');
        expect((again['words'] as Map<String, dynamic>).keys.toSet(), words, reason: save.path);
        store.dispose();
      }
    });
  });

  group('the colours', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
    }

    bool isGreen(Color c) {
      final hsl = HSLColor.fromColor(c);
      return hsl.hue > 130 && hsl.hue < 170 && hsl.saturation > 0.2;
    }

    test('are those of the logo', () {
      const light = AppColors.light;
      const dark = AppColors.dark;
      // The deep green with cream on it; in the dark, cream on a ground of the
      // green of the tile.
      expect(isGreen(light.accent), isTrue);
      expect(HSLColor.fromColor(light.accent).lightness, lessThan(0.2));
      expect(light.onAccent, dark.accent);
      for (final ground in [dark.bg, dark.surface, dark.sunken, dark.sunken2]) {
        expect(isGreen(ground), isTrue, reason: '$ground');
      }
      for (final c in [light, dark]) {
        final hue = HSLColor.fromColor(c.gold).hue;
        expect(hue, inInclusiveRange(38, 50), reason: '${c.brightness}');
      }
    });

    for (final c in [AppColors.light, AppColors.dark]) {
      final name = c.brightness.name;
      final grounds = {
        'bg': c.bg,
        'surface': c.surface,
        'sunken': c.sunken,
        'sunken2': c.sunken2,
      };

      test('can be read in the $name theme', () {
        for (final MapEntry(key: ground, value: g) in grounds.entries) {
          expect(contrast(c.t1, g), greaterThanOrEqualTo(4.5), reason: 't1 on $ground');
          expect(contrast(c.t2, g), greaterThanOrEqualTo(4.5), reason: 't2 on $ground');
          // Never set on sunken2.
          if (ground != 'sunken2') {
            expect(contrast(c.t3, g), greaterThanOrEqualTo(4.5), reason: 't3 on $ground');
          }
        }
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
        final pressed = Color.alphaBlend(c.accentActive, c.bg);
        expect(contrast(c.onAccent, pressed), greaterThanOrEqualTo(4.5));
        for (final flag in Flag.values) {
          expect(
            contrast(c.flagText(flag), c.flagTint(flag)),
            greaterThanOrEqualTo(4.5),
            reason: '${flag.name} on its tint',
          );
        }
      });

      test('keep marks, lines and controls visible in the $name theme', () {
        for (final MapEntry(key: ground, value: g) in grounds.entries) {
          for (final flag in Flag.values) {
            expect(contrast(c.flag(flag), g), greaterThanOrEqualTo(3), reason: '$flag, $ground');
          }
          expect(contrast(c.mark, g), greaterThanOrEqualTo(3), reason: 'mark on $ground');
          expect(contrast(c.gold, g), greaterThanOrEqualTo(3), reason: 'gold on $ground');
          expect(contrast(c.accent, g), greaterThanOrEqualTo(3), reason: 'accent on $ground');
          // No control with an outline stands on sunken2.
          if (ground != 'sunken2') {
            expect(contrast(c.outline, g), greaterThanOrEqualTo(3), reason: 'outline, $ground');
          }
        }
        for (final flag in Flag.values) {
          expect(
            contrast(c.flag(flag), c.flagTint(flag)),
            greaterThanOrEqualTo(3),
            reason: '${flag.name} bar on its tint',
          );
          // A mark is never taken for a control, also without its colour.
          expect(contrast(c.flag(flag), c.accent), greaterThanOrEqualTo(1.5), reason: '$flag');
          expect(c.flag(flag), isNot(c.gold));
        }
      });
    }

    test('are on the web page and its manifest', () {
      String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      final page = File('web/index.html').readAsStringSync().toLowerCase();
      for (final (scheme, c) in [('light', AppColors.light), ('dark', AppColors.dark)]) {
        expect(
          page,
          contains(
            'name="theme-color" content="${hex(c.bg)}" media="(prefers-color-scheme: $scheme)"',
          ),
        );
      }
      final web = jsonDecode(File('web/manifest.json').readAsStringSync()) as Map<String, dynamic>;
      expect((web['background_color'] as String).toLowerCase(), hex(AppColors.light.bg));
      expect((web['theme_color'] as String).toLowerCase(), hex(AppColors.light.bg));
    });
  });
}
